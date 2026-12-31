// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
import AppKit
import CMultitouch
import CoreGraphics
import Foundation
import GestureCore
import os

/// Settings read from the multitouch thread and written from the main thread.
struct MonitorConfig: Equatable {
    var enabled = true
    var minimize3 = true
    var quit4 = true
    var refreshCircle = true
    var closeCircle = true
    var sensitivity: SwipeSensitivity = .medium
}

let monitorConfig = OSAllocatedUnfairLock(initialState: MonitorConfig())

enum GestureAction {
    case minimizeWindow
    case quitApplication
    case reload
    case close
}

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
        var three = SwipeRecognizer(fingerCount: 3)
        var four = SwipeRecognizer(fingerCount: 4)
        var circle = CircleRecognizer()
    }

    /// Starts listening on every trackpad. Returns the device count, or -1 if unavailable.
    @discardableResult
    static func start() -> Int {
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
            let ys = points.map { String(format: "%d:%.2f", $0.id, $0.y) }.joined(separator: ",")
            Log.write("fingers=\(points.count) y=[\(ys)] raw states=\(states)")
            lastCount = points.count
            lastRawCount = contacts
        }

        let config = monitorConfig.withLock { $0 }
        var state = recognizers[key] ?? Recognizers()
        state.three.threshold = config.sensitivity.threshold
        state.four.threshold = config.sensitivity.threshold

        // Single-finger circle: fires on lift. Clockwise reloads (⌘R), counter-clockwise
        // closes the current tab/window (⌘W).
        if case .fired(let direction) = state.circle.feed(points, time: time, mouseDown: mouseDown) {
            let sweep = state.circle.lastSweepDegrees
            switch direction {
            case .clockwise:
                if config.enabled && config.refreshCircle {
                    Log.write(String(format: "circle detected clockwise (sweep %+.0f°): refresh", sweep))
                    fire(.reload, device: key, respectStartSnapshot: false)
                }
            case .counterClockwise:
                if config.enabled && config.closeCircle {
                    Log.write(String(format: "circle detected counter-clockwise (sweep %+.0f°): close", sweep))
                    fire(.close, device: key, respectStartSnapshot: false)
                }
            }
        }

        // Downward swipes: 3 fingers and 4 fingers each have their own recognizer.
        let threeEvent = state.three.feed(points, contacts: contacts, time: time)
        let fourEvent = state.four.feed(points, contacts: contacts, time: time)
        handleSwipe(threeEvent, fingerCount: 3, config: config, device: key)
        handleSwipe(fourEvent, fingerCount: 4, config: config, device: key)

        recognizers[key] = state
    }

    private static func handleSwipe(
        _ event: SwipeRecognizer.Event,
        fingerCount: Int,
        config: MonitorConfig,
        device key: Int
    ) {
        switch event {
        case .armed(let delay):
            // Checked when the fingers land: a swipe that closes Mission Control starts while
            // the overlay is still fully on screen.
            overlayQueue.async {
                let overlay = config.enabled && GestureHooks.overlayActive()
                overlayAtStart[key] = overlay
                if Log.enabled {
                    Log.write(String(
                        format: "%d-finger swipe armed %.0f ms after first touch, dock=[%@] overlay=%@",
                        fingerCount, delay * 1000, DockOverlay.describe(), String(overlay)
                    ))
                }
            }
        case .late(let delay):
            Log.write(String(format: "%d-finger swipe ignored: fingers landed %.0f ms apart", fingerCount, delay * 1000))
        case .fired:
            let action: GestureAction
            switch fingerCount {
            case 3:
                guard config.enabled && config.minimize3 else { return }
                action = .minimizeWindow
            case 4:
                guard config.enabled && config.quit4 else { return }
                action = .quitApplication
            default:
                return
            }
            Log.write("\(fingerCount)-finger swipe down detected")
            fire(action, device: key)
        case .ended(let travel):
            Log.write(String(format: "%d-finger gesture ended, travel down=%.3f", fingerCount, travel))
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
