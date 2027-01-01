import Foundation

/// What macOS is currently using vertical trackpad swipes for. Values of 2 mean enabled in
/// `com.apple.AppleMultitouchTrackpad` (0 disables). The Dock keys only exist once the user
/// has toggled the gesture, and are absent on a fresh macOS 27 account.
struct SystemGestureReport: Equatable {
    var threeFingerVertical = false
    var fourFingerVertical = false
    var threeFingerHorizontal = false
    var fourFingerHorizontal = false
    var appExposeSwitch: Bool?
    var missionControlSwitch: Bool?
}

enum SystemGestures {
    private static let trackpadDomains = [
        "com.apple.AppleMultitouchTrackpad",
        "com.apple.driver.AppleBluetoothMultitouch.trackpad",
    ]

    static func report() -> SystemGestureReport {
        func anyEnabled(_ key: String) -> Bool {
            trackpadDomains.contains { domain in
                (UserDefaults(suiteName: domain)?.integer(forKey: key) ?? 0) == 2
            }
        }
        var report = SystemGestureReport()
        report.threeFingerVertical = anyEnabled("TrackpadThreeFingerVertSwipeGesture")
        report.fourFingerVertical = anyEnabled("TrackpadFourFingerVertSwipeGesture")
        report.threeFingerHorizontal = anyEnabled("TrackpadThreeFingerHorizSwipeGesture")
        report.fourFingerHorizontal = anyEnabled("TrackpadFourFingerHorizSwipeGesture")
        let dock = UserDefaults(suiteName: "com.apple.dock")
        report.appExposeSwitch = dock?.object(forKey: "showAppExposeGestureEnabled") as? Bool
        report.missionControlSwitch = dock?.object(forKey: "showMissionControlGestureEnabled") as? Bool
        return report
    }

    /// Warnings for system gestures that could swallow the app's downward swipes.
    static func conflicts(minimize3: Bool, closeUp3: Bool, quit4: Bool) -> [String] {
        let report = report()
        var warnings: [String] = []
        if (minimize3 || closeUp3) && report.threeFingerVertical {
            warnings.append("系统「三指垂直滑动」已开启，可能抢占三指上/下滑（关闭 / 最小化）。")
        }
        if quit4 && report.fourFingerVertical {
            warnings.append("系统「四指垂直滑动」已开启，可能抢占四指下滑（退出应用）。")
        }
        return warnings
    }

    static func summary() -> [String] {
        let report = report()
        func state(_ on: Bool) -> String { on ? "开启" : "关闭" }
        return [
            "system 3-finger vertical swipe: \(state(report.threeFingerVertical))",
            "system 4-finger vertical swipe: \(state(report.fourFingerVertical))",
            "system 3-finger horizontal swipe: \(state(report.threeFingerHorizontal))",
            "system 4-finger horizontal swipe: \(state(report.fourFingerHorizontal))",
            "Dock App Exposé switch: \(report.appExposeSwitch.map(String.init) ?? "未设置")",
            "Dock Mission Control switch: \(report.missionControlSwitch.map(String.init) ?? "未设置")",
        ]
    }
}
