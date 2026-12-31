// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
import AppKit
import ApplicationServices
import GestureCore

let arguments = CommandLine.arguments

if arguments.contains("--help") {
    print("""
    SwipeSmith — trackpad gestures for macOS

    Usage:
      SwipeSmith            run as a menu-bar app
      SwipeSmith --diagnose print permissions, trackpad, Dock overlay and system gesture state
      SwipeSmith --debug    same as the app, with debug logging to ~/Library/Logs/SwipeSmith.log
    """)
    exit(0)
}

if arguments.contains("--diagnose") {
    DockOverlay.refreshScreens()
    print("SwipeSmith diagnostics")
    print("version: \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
    print("accessibility trusted: \(AXIsProcessTrusted())")
    print("trackpads found: \(TouchMonitor.start())")
    print("dock overlay open: \(DockOverlay.isActive()) [\(DockOverlay.describe())]")
    for line in SystemGestures.summary() { print(line) }
    let config = Preferences.settings()
    print("""
    config: enabled=\(config.enabled) minimize3=\(config.minimize3) quit4=\(config.quit4) \
    reloadCorner=\(config.reloadCorner) closeCorner=\(config.closeCorner) \
    sensitivity=\(config.sensitivity.rawValue)
    """)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
