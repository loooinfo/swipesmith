// Portions adapted from ThreeFingerMinimize by vivogf (MIT License).
import AppKit

/// Detects when the Dock is showing a full-screen overlay: Mission Control, App Exposé or
/// Launchpad. Those overlays are drawn by the Dock and, while open, would make a downward
/// swipe close the overlay instead of acting on the window behind it.
///
/// The "Dock owns a full-screen window" idea comes from `DockOverlay` in ThreeFingerMinimize
/// by vivogf (MIT License); this version adds the macOS 27 fix described below.
///
/// On macOS 27 the Dock keeps one permanently on-screen, full-screen window at layer 20
/// (window name "Dock", a couple of KB of backing store) that is not an overlay at all. A pure
/// size check therefore reports "overlay open" forever and blocks every gesture. We instead
/// only count a full-screen Dock window that actually backs content (>= 64 KB), or the Dock
/// owning more than one full-screen window at the same time.
///
/// Note: this 64 KB heuristic is calibrated against the idle macOS 27 Dock window and has not
/// been verified against a real open Mission Control overlay yet; see docs/feasibility.md.
enum DockOverlay {
    private static let lock = NSLock()
    private static var dockPID: pid_t = 0
    private static var cachedScreens: [CGSize] = []

    /// The idle container uses ~2.5 KB; real overlays draw thumbnails and wallpapers.
    private static let contentMemoryThreshold = 64 * 1024

    private struct DockWindow {
        let rect: CGRect
        let memory: Int
    }

    /// Caches the sizes of all screens on the main thread, so `isActive()` can run on the overlay
    /// queue without touching AppKit off the main thread.
    static func refreshScreens() {
        let sizes = NSScreen.screens.map { $0.frame.size }
        lock.lock()
        cachedScreens = sizes
        lock.unlock()
    }

    private static func screenSizes() -> [CGSize] {
        if Thread.isMainThread { refreshScreens() }
        lock.lock()
        defer { lock.unlock() }
        return cachedScreens
    }

    private static func currentDockPID() -> pid_t {
        lock.lock()
        let cached = dockPID
        lock.unlock()
        if cached != 0 && kill(cached, 0) == 0 { return cached }
        let fresh = NSRunningApplication
            .runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier ?? 0
        lock.lock()
        dockPID = fresh
        lock.unlock()
        return fresh
    }

    private static func windows() -> [DockWindow] {
        let pid = currentDockPID()
        guard pid != 0,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
            let memory = (info[kCGWindowMemoryUsage as String] as? Int) ?? 0
            return DockWindow(rect: rect, memory: memory)
        }
    }

    private static func coversScreen(_ rect: CGRect, screens: [CGSize]) -> Bool {
        screens.contains { rect.width >= $0.width * 0.9 && rect.height >= $0.height * 0.9 }
    }

    static func isActive() -> Bool {
        let screens = screenSizes()
        let fullScreen = windows().filter { coversScreen($0.rect, screens: screens) }
        if fullScreen.count > 1 { return true }
        return fullScreen.contains { $0.memory >= contentMemoryThreshold }
    }

    static func describe() -> String {
        windows()
            .map { "\(Int($0.rect.width))x\(Int($0.rect.height))@\(Int($0.rect.minX)),\(Int($0.rect.minY))/mem\($0.memory)" }
            .joined(separator: ",")
    }
}
