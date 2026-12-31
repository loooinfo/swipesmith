import Foundation
import GestureCore

/// Single source of truth for reading settings from UserDefaults. Shared by the app and by
/// `--diagnose`, so diagnostics always show the values the app will actually use.
///
/// 0.3.0 replaced the one-finger circle gestures with L-shaped corner gestures. The old
/// `refreshCircle` / `closeCircle` keys are still read as fallbacks, so a previous choice carries
/// over without migration.
enum Preferences {
    static let enabledKey = "enabled"
    static let minimize3Key = "minimize3"
    static let quit4Key = "quit4"
    static let reloadCornerKey = "reloadCorner"
    static let closeCornerKey = "closeCorner"
    static let sensitivityKey = "sensitivity"
    static let debugKey = "debug"
    static let legacyRefreshCircleKey = "refreshCircle"
    static let legacyCloseCircleKey = "closeCircle"

    static func settings(from defaults: UserDefaults = .standard) -> GestureSettings {
        GestureSettings(
            enabled: defaults.object(forKey: enabledKey) as? Bool ?? true,
            minimize3: defaults.object(forKey: minimize3Key) as? Bool ?? true,
            quit4: defaults.object(forKey: quit4Key) as? Bool ?? true,
            reloadCorner: defaults.object(forKey: reloadCornerKey) as? Bool
                ?? defaults.object(forKey: legacyRefreshCircleKey) as? Bool ?? true,
            closeCorner: defaults.object(forKey: closeCornerKey) as? Bool
                ?? defaults.object(forKey: legacyCloseCircleKey) as? Bool ?? true,
            sensitivity: SwipeSensitivity(rawValue: defaults.string(forKey: sensitivityKey) ?? "") ?? .medium
        )
    }
}
