// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
import AppKit
import CMultitouch
import CoreGraphics
import Foundation
import GestureCore
import os

/// Settings read from the multitouch thread and written from the main thread.
let monitorConfig = OSAllocatedUnfairLock(initialState: GestureSettings())

/// Indirection points so tests or future preferences can replace the real side effects.
enum GestureHooks {
    static var overlayActive: () -> Bool = DockOverlay.isActive
    static var perform: (GestureAction) -> String = { action in
        switch action {
        case .minimizeWindow: return Actions.minimizeFocusedWindow()
        case .quitApplication: return Actions.quitFrontmostApp()
        case .reload: return Actions.reloadFrontmostWindow()
        case .close: return Actions.closeFocusedWindow()
        }
    }
}

// Touch callbacks arrive on MultitouchSupport threads; this state is only touched under `lock`.
private let lock = NSLock()
private var recognizers: [Int: TouchMonitor.Recognizers] = [:]
private var lastCount = -1
private var lastRawCount = -1

// Overlay checks run on their own serial queue so touch frames are never delayed. The queue
// keeps order: the check made when fingers land completes before the resulting gesture runs.
private let overlayQueue = DispatchQueue(label: "com.cuizhe.swipesmith.overlay")
private var overlayAtStart: [Int: Bool] = [:]  // only used on overlayQueue

// MTTouch.state 3 (make touch) and 4 (touching) mean a finger is on the surface.
private func touchCallback(
    _ device: MTDeviceRef?,
    _ touches: UnsafePointer<MTTouch>?,
    _ count: Int32,
    _ timestamp: Double,
    _ frame: Int32
) -> Int32 {
    guard let device else { return 0 }
    var points: [TouchPoint] = []
    var states: [Int32] = []
    if let touches, count > 0 {
        points.reserveCapacity(Int(count))
        for i in 0..<Int(count) {
            let touch = touches[i]
            if Log.enabled { states.append(touch.state) }
            if touch.state == 3 || touch.state == 4 {
                points.append(TouchPoint(
                    id: touch.pathIndex,
                    x: touch.normalized.position.x,
                    y: touch.normalized.position.y
                ))
            }
        }
    }
    let mouseDown = CGEventSource.buttonState(.combinedSessionState, button: .left)
        || CGEventSource.buttonState(.combinedSessionState, button: .right)
    TouchMonitor.handle(
        device: Int(bitPattern: device),
        points: points,
        contacts: Int(max(count, 0)),
        time: timestamp,
        mouseDown: mouseDown,
        states: states
    )
    return 0
}

enum TouchMonitor {
    struct Recognizers {
        var three = SwipeRecognizer(fingerCount: 3, direction: .down)
        var threeUp = SwipeRecognizer(fingerCount: 3, direction: .up)
        var four = SwipeRecognizer(fingerCount: 4, direction: .down)
        var corner = CornerRecognizer()
    }

    /// Starts listening on every trackpad. Returns the device count, or -1 if unavailable.
    @discardableResult
    static func start() -> Int {
        if Thread.isMainThread { DockOverlay.refreshScreens() }
        lock.lock()
        recognizers.removeAll()
        lock.unlock()
        overlayQueue.async { overlayAtStart.removeAll() }
        let count = Int(mt_start(touchCallback))
        Log.write("multitouch devices started: \(count)")
        return count
    }

    /// Handles one frame from one device.
    static func handle(
        device key: Int,
        points: [TouchPoint],
        contacts: Int,
        time: Double,
        mouseDown: Bool = false,
        states: [Int32] = []
    ) {
        lock.lock()
        defer { lock.unlock() }

        if Log.enabled, points.count != lastCount || contacts != lastRawCount {
            let coords = points.map {
                String(format: "%d:(%.2f,%.2f)", $0.id, $0.x, $0.y)
            }.joined(separator: ",")
            Log.write("fingers=\(points.count) xy=[\(coords)] raw states=\(states)")
            lastCount = points.count
            lastRawCount = contacts
        }

        let config = monitorConfig.withLock { $0 }
        var state = recognizers[key] ?? Recognizers()
        state.three.threshold = config.sensitivity.threshold
        state.threeUp.threshold = config.sensitivity.threshold
        state.four.threshold = config.sensitivity.threshold

        // Single-finger L-shaped strokes: down then right closes (⌘W), right then down reloads
        // (⌘R). Fires on lift.
        let cornerEvent = state.corner.feed(points, time: time, mouseDown: mouseDown)
        if case .fired(let corner) = cornerEvent {
            if let action = GestureRouter.action(for: corner, settings: config) {
                let stroke = corner == .downRight ? "down-then-right" : "right-then-down"
                let name: String
                switch action {
                case .close: name = "close"
                case .reload: name = "reload"
                default: name = "?"
                }
                Log.write(String(
                    format: "single-finger corner %@ (turn %.0f°): %@ | %@",
                    stroke, state.corner.lastTurnDegrees, name, state.corner.lastTraceSummary
                ))
                fire(action, device: key, respectStartSnapshot: false)
            }
        } else if Log.enabled, points.isEmpty,
                  state.corner.lastRejection != "no stroke",
                  state.corner.lastRejection != "accepted" {
            Log.write("single-finger corner rejected: \(state.corner.lastRejection) | \(state.corner.lastTraceSummary)")
        }

        // Vertical swipes: 3 down (minimize), 3 up (close), 4 down (quit).
        // Once one fires, ignore the rest of this touch until all fingers lift so a single
        // motion can never trigger two actions.
        var consumed = false
        let threeEvent = state.three.feed(points, contacts: contacts, time: time)
        let threeUpEvent = state.threeUp.feed(points, contacts: contacts, time: time)
        let fourEvent = state.four.feed(points, contacts: contacts, time: time)
        handleSwipe(threeEvent, fingerCount: 3, direction: .down, config: config, device: key, consumed: &consumed)
        handleSwipe(threeUpEvent, fingerCount: 3, direction: .up, config: config, device: key, consumed: &consumed)
        handleSwipe(fourEvent, fingerCount: 4, direction: .down, config: config, device: key, consumed: &consumed)
        if consumed {
            state.three.cancel()
            state.threeUp.cancel()
            state.four.cancel()
        }

        recognizers[key] = state
    }

    private static func handleSwipe(
        _ event: SwipeRecognizer.Event,
        fingerCount: Int,
        direction: SwipeRecognizer.Direction,
        config: GestureSettings,
        device key: Int,
        consumed: inout Bool
    ) {
        let dir = direction == .down ? "down" : "up"
        switch event {
        case .armed(let delay):
            // Checked when the fingers land: a swipe that closes Mission Control starts while
            // the overlay is still fully on screen.
            overlayQueue.async {
                let overlay = config.enabled && GestureHooks.overlayActive()
                overlayAtStart[key] = overlay
                if Log.enabled {
                    Log.write(String(
                        format: "%d-finger %@ swipe armed %.0f ms after first touch, dock=[%@] overlay=%@",
                        fingerCount, dir, delay * 1000, DockOverlay.describe(), String(overlay)
                    ))
                }
            }
        case .late(let delay):
            Log.write(String(format: "%d-finger %@ swipe ignored: fingers landed %.0f ms apart", fingerCount, dir, delay * 1000))
        case .fired:
            guard !consumed else { return }
            let action: GestureAction?
            switch direction {
            case .down: action = GestureRouter.action(forSwipeDownFingers: fingerCount, settings: config)
            case .up: action = GestureRouter.action(forSwipeUpFingers: fingerCount, settings: config)
            }
            guard let action else { return }
            consumed = true
            Log.write("\(fingerCount)-finger swipe \(dir) detected")
            fire(action, device: key)
        case .ended(let travel):
            Log.write(String(format: "%d-finger gesture ended, travel %@=%.3f", fingerCount, dir, travel))
        case .none:
            break
        }
    }

    private static func fire(_ action: GestureAction, device key: Int, respectStartSnapshot: Bool = true) {
        overlayQueue.async {
            if (respectStartSnapshot && overlayAtStart[key] == true) || GestureHooks.overlayActive() {
                Log.write("gesture ignored: Mission Control or another Dock overlay is open")
                return
            }
            DispatchQueue.main.async {
                let result = GestureHooks.perform(action)
                Log.write(result)
            }
        }
    }

    /// Waits until queued overlay work (except the final hop to the main queue) is done.
    static func drain() {
        overlayQueue.sync {}
    }

    /// Test hook: resets per-device state between scenarios.
    static func resetForTesting() {
        lock.lock()
        recognizers.removeAll()
        lastCount = -1
        lastRawCount = -1
        lock.unlock()
        overlayQueue.sync { overlayAtStart.removeAll() }
    }
}
