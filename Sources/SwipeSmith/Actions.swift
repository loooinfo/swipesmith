// Portions adapted from ThreeFingerMinimize by vivogf (MIT License) -- see NOTICE.md and LICENSE.
import AppKit
import ApplicationServices
import CoreGraphics

/// Window and keyboard actions triggered by gestures. All of them run on the main thread.
enum Actions {
    /// Posted on the main thread when an action could not run for lack of Accessibility access.
    static let accessDenied = Notification.Name("SwipeSmith.accessDenied")

    /// Minimizes the focused window of the frontmost app and returns a log line.
    /// Adapted from `Minimizer` in ThreeFingerMinimize by vivogf (MIT License).
    static func minimizeFocusedWindow() -> String {
        guard AXIsProcessTrusted() else {
            NotificationCenter.default.post(name: accessDenied, object: nil)
            return "minimize: no accessibility permission"
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return "minimize: no frontmost app" }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        let name = app.localizedName ?? "?"

        guard let window = element(axApp, kAXFocusedWindowAttribute)
            ?? element(axApp, kAXMainWindowAttribute) else {
            return "\(name): no window"
        }

        var fullScreen: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &fullScreen) == .success,
           (fullScreen as? Bool) == true {
            return "\(name): full screen, skipped"
        }

        var settable = DarwinBoolean(false)
        AXUIElementIsAttributeSettable(window, kAXMinimizedAttribute as CFString, &settable)
        guard settable.boolValue else { return "\(name): window cannot be minimized" }

        let result = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        return "\(name): minimize \(result == .success ? "ok" : "failed (\(result.rawValue))")"
    }

    /// Sends ⌘Q to the frontmost app, quitting it completely (not just closing a window).
    static func quitFrontmostApp() -> String {
        sendShortcut(keyCode: 12, label: "⌘Q") // 12 = kVK_ANSI_Q
    }

    /// Sends ⌘R to the frontmost app, the conventional reload/refresh shortcut.
    static func reloadFrontmostWindow() -> String {
        sendShortcut(keyCode: 15, label: "⌘R") // 15 = kVK_ANSI_R
    }

    /// Sends ⌘W to the frontmost app: closes the current tab or window without quitting the app.
    static func closeFocusedWindow() -> String {
        sendShortcut(keyCode: 13, label: "⌘W") // 13 = kVK_ANSI_W
    }

    private static func sendShortcut(keyCode: CGKeyCode, label: String) -> String {
        guard AXIsProcessTrusted() else {
            NotificationCenter.default.post(name: accessDenied, object: nil)
            return "\(label): no accessibility permission"
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return "\(label): no frontmost app" }
        let name = app.localizedName ?? "?"
        guard let source = CGEventSource(stateID: .combinedSessionState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return "\(name): cannot create key event for \(label)"
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        return "\(name): \(label) sent"
    }

    private static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }
}
