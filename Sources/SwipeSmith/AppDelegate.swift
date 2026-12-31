// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
import AppKit
import ApplicationServices
import GestureCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private let defaults = UserDefaults.standard
    private var shownTrusted: Bool?
    private var explainedAccess = false

    // MARK: - Preferences

    private var enabled: Bool {
        get { defaults.object(forKey: Preferences.enabledKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Preferences.enabledKey); syncConfig() }
    }

    private var minimize3: Bool {
        get { defaults.object(forKey: Preferences.minimize3Key) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Preferences.minimize3Key); syncConfig() }
    }

    private var quit4: Bool {
        get { defaults.object(forKey: Preferences.quit4Key) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Preferences.quit4Key); syncConfig() }
    }

    /// Right-then-down corner → reload (⌘R). Falls back to the 0.2.0 `refreshCircle` key.
    private var reloadCorner: Bool {
        get {
            defaults.object(forKey: Preferences.reloadCornerKey) as? Bool
                ?? defaults.object(forKey: Preferences.legacyRefreshCircleKey) as? Bool ?? true
        }
        set { defaults.set(newValue, forKey: Preferences.reloadCornerKey); syncConfig() }
    }

    /// Down-then-right corner → close current tab/window (⌘W). Falls back to the 0.2.0 `closeCircle` key.
    private var closeCorner: Bool {
        get {
            defaults.object(forKey: Preferences.closeCornerKey) as? Bool
                ?? defaults.object(forKey: Preferences.legacyCloseCircleKey) as? Bool ?? true
        }
        set { defaults.set(newValue, forKey: Preferences.closeCornerKey); syncConfig() }
    }

    private var sensitivity: SwipeSensitivity {
        get { SwipeSensitivity(rawValue: defaults.string(forKey: Preferences.sensitivityKey) ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: Preferences.sensitivityKey); syncConfig() }
    }

    private func syncConfig() {
        monitorConfig.withLock { $0 = Preferences.settings(from: defaults) }
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Two running copies would both react to the same gesture.
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
            NSApp.terminate(nil)
            return
        }

        syncConfig()
        DockOverlay.refreshScreens()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()
        // Access can be granted or revoked in System Settings at any time, with no notification.
        // The same timer also re-reads the defaults so `defaults write` from a terminal takes
        // effect within a few seconds without restarting the app.
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.syncConfig()
            self?.updateIcon()
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(accessDenied), name: Actions.accessDenied, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)

        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options) {
            Log.write("accessibility permission missing, prompted")
        }

        TouchMonitor.start()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    @objc private func screensChanged() {
        DockOverlay.refreshScreens()
    }

    @objc private func accessDenied() {
        updateIcon()
        guard !explainedAccess else { return }
        explainedAccess = true
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "SwipeSmith 需要辅助功能权限"
        alert.informativeText = """
        SwipeSmith 要用辅助功能权限来最小化窗口、发送 ⌘Q / ⌘R / ⌘W。\
        请到「系统设置 → 隐私与安全性 → 辅助功能」里打开 SwipeSmith 的开关。
        """
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "稍后")
        if alert.runModal() == .alertFirstButtonReturn { openAccessibility() }
    }

    /// Shows a warning icon while the app lacks Accessibility access, so a swipe that does
    /// nothing has a visible reason.
    private func updateIcon() {
        let trusted = AXIsProcessTrusted()
        guard trusted != shownTrusted else { return }
        shownTrusted = trusted
        let symbol = trusted ? "hand.draw" : "exclamationmark.triangle"
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "SwipeSmith") {
            image.isTemplate = true
            statusItem.button?.image = image
            statusItem.button?.title = ""
        } else {
            statusItem.button?.title = trusted ? "≡" : "⚠︎"
        }
        statusItem.button?.toolTip = trusted ? nil : "SwipeSmith 需要辅助功能权限"
    }

    @objc private func didWake() {
        // Trackpad callbacks can stop arriving after sleep, so register them again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            DockOverlay.refreshScreens()
            TouchMonitor.start()
        }
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        // Opening the menu is a good moment to pick up external `defaults write` changes.
        syncConfig()
        updateIcon()
        menu.removeAllItems()

        let header = NSMenuItem(title: "SwipeSmith · 触控板手势", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        for warning in SystemGestures.conflicts(minimize3: minimize3, quit4: quit4) {
            let item = self.item("⚠︎ " + warning, #selector(showSystemGestures))
            menu.addItem(item)
        }
        if !AXIsProcessTrusted() {
            menu.addItem(item("授予辅助功能权限…", #selector(openAccessibility)))
        }
        menu.addItem(.separator())

        let toggle = item("启用 SwipeSmith", #selector(toggleEnabled))
        toggle.state = enabled ? .on : .off
        menu.addItem(toggle)
        menu.addItem(.separator())

        let m3 = item("三指下滑：最小化当前窗口", #selector(toggleMinimize3))
        m3.state = minimize3 ? .on : .off
        menu.addItem(m3)

        let q4 = item("四指下滑：退出当前应用（⌘Q）", #selector(toggleQuit4))
        q4.state = quit4 ? .on : .off
        menu.addItem(q4)

        let reload = item("单指右滑后下滑：刷新（⌘R）", #selector(toggleReloadCorner))
        reload.state = reloadCorner ? .on : .off
        menu.addItem(reload)

        let close = item("单指下滑后右拐：关闭标签页/窗口（⌘W）", #selector(toggleCloseCorner))
        close.state = closeCorner ? .on : .off
        menu.addItem(close)

        let sensitivityItem = NSMenuItem(title: "滑动灵敏度", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for (level, title) in [
            (SwipeSensitivity.low, "低（需滑更长）"),
            (.medium, "中"),
            (.high, "高（较短距离即触发）"),
        ] {
            let entry = item(title, #selector(chooseSensitivity(_:)))
            entry.representedObject = level.rawValue
            entry.state = level == sensitivity ? .on : .off
            sub.addItem(entry)
        }
        sensitivityItem.submenu = sub
        menu.addItem(sensitivityItem)

        menu.addItem(.separator())
        menu.addItem(item("系统手势冲突检查…", #selector(showSystemGestures)))

        let login = item("登录时启动", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let versionItem = NSMenuItem(title: "版本 \(version)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(NSMenuItem(title: "退出 SwipeSmith", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    // MARK: - Actions

    @objc private func toggleEnabled() { enabled.toggle() }
    @objc private func toggleMinimize3() { minimize3.toggle() }
    @objc private func toggleQuit4() { quit4.toggle() }
    @objc private func toggleReloadCorner() { reloadCorner.toggle() }
    @objc private func toggleCloseCorner() { closeCorner.toggle() }

    @objc private func chooseSensitivity(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let level = SwipeSensitivity(rawValue: raw) {
            sensitivity = level
        }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            Log.write("login item error: \(error)")
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    @objc private func showSystemGestures() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "系统手势冲突检查"
        let report = SystemGestures.report()
        var lines: [String] = []
        if report.threeFingerVertical {
            lines.append("• 系统「三指垂直滑动」已开启：三指下滑可能被调度中心 / App Exposé 抢占。")
        }
        if report.fourFingerVertical {
            lines.append("• 系统「四指垂直滑动」已开启：四指下滑可能被 App Exposé 抢占。")
        }
        if lines.isEmpty {
            lines.append("没有检测到会抢占本应用手势的系统垂直滑动。")
        }
        lines.append("")
        lines.append("如果手势偶尔不生效或系统界面同时弹出，请到「系统设置 → 触控板 → 更多手势」：")
        lines.append("把 App Exposé 改为「关闭」；Mission Control 如需保留，可设为「四指向上轻扫」（本应用只用向下滑）。")
        lines.append("")
        lines.append("横向轻扫切换全屏应用不受影响。")
        alert.informativeText = lines.joined(separator: "\n")
        alert.addButton(withTitle: "打开触控板设置")
        alert.addButton(withTitle: "好")
        if alert.runModal() == .alertFirstButtonReturn {
            open("x-apple.systempreferences:com.apple.Trackpad-Settings.extension")
        }
    }

    @objc private func openAccessibility() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }
}
