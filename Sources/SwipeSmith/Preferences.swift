import Foundation
import GestureCore

/// Single source of truth for reading settings from UserDefaults. Shared by the app and by
/// `--diagnose`, so diagnostics always show the values the app will actually use.
///
/// 0.4.0 moved ⌘W from the one-finger down-then-right corner to a three-finger upward swipe.
/// The `reloadCorner` key still falls back to the 0.2.0 `refreshCircle` key; the retired
/// `closeCorner` / `closeCircle` keys are ignored.
enum Preferences {
    static let enabledKey = "enabled"
    static let minimize3Key = "minimize3"
    static let closeUp3Key = "closeUp3"
    static let quit4Key = "quit4"
    static let reloadCornerKey = "reloadCorner"
    static let sensitivityKey = "sensitivity"
    static let debugKey = "debug"
    static let legacyRefreshCircleKey = "refreshCircle"

    static func settings(from defaults: UserDefaults = .standard) -> GestureSettings {
        GestureSettings(
            enabled: defaults.object(forKey: enabledKey) as? Bool ?? true,
            minimize3: defaults.object(forKey: minimize3Key) as? Bool ?? true,
            closeUp3: defaults.object(forKey: closeUp3Key) as? Bool ?? true,
            quit4: defaults.object(forKey: quit4Key) as? Bool ?? true,
            reloadCorner: defaults.object(forKey: reloadCornerKey) as? Bool
                ?? defaults.object(forKey: legacyRefreshCircleKey) as? Bool ?? true,
            sensitivity: SwipeSensitivity(rawValue: defaults.string(forKey: sensitivityKey) ?? "") ?? .medium
        )
    }
}
