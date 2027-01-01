import Foundation

/// Actions a recognized gesture can perform.
public enum GestureAction: Equatable {
    case minimizeWindow
    case quitApplication
    case reload
    case close
}

/// User-configurable gesture settings, kept free of UserDefaults so routing stays unit-testable.
public struct GestureSettings: Equatable {
    public var enabled: Bool
    public var minimize3: Bool
    /// Three-finger swipe up closes the current tab / window (⌘W).
    public var closeUp3: Bool
    public var quit4: Bool
    /// One-finger right-then-down corner: reload (⌘R).
    public var reloadCorner: Bool
    public var sensitivity: SwipeSensitivity

    public init(
        enabled: Bool = true,
        minimize3: Bool = true,
        closeUp3: Bool = true,
        quit4: Bool = true,
        reloadCorner: Bool = true,
        sensitivity: SwipeSensitivity = .medium
    ) {
        self.enabled = enabled
        self.minimize3 = minimize3
        self.closeUp3 = closeUp3
        self.quit4 = quit4
        self.reloadCorner = reloadCorner
        self.sensitivity = sensitivity
    }
}

/// Maps recognized gestures to actions, honouring the master switch and each per-gesture toggle.
public enum GestureRouter {
    /// Only right-then-down fires reload (⌘R). Down-then-right is intentionally unbound:
    /// a single-finger stroke is also pointer movement, so binding ⌘W to it caused false closes.
    public static func action(for corner: CornerRecognizer.Corner, settings: GestureSettings) -> GestureAction? {
        guard settings.enabled else { return nil }
        switch corner {
        case .downRight:
            return nil
        case .rightDown:
            return settings.reloadCorner ? .reload : nil
        }
    }

    /// Downward swipes: three fingers minimize, four fingers quit; any other count has no action.
    public static func action(forSwipeDownFingers fingerCount: Int, settings: GestureSettings) -> GestureAction? {
        guard settings.enabled else { return nil }
        switch fingerCount {
        case 3:
            return settings.minimize3 ? .minimizeWindow : nil
        case 4:
            return settings.quit4 ? .quitApplication : nil
        default:
            return nil
        }
    }

    /// Upward swipes: three fingers close the current tab / window (⌘W).
    public static func action(forSwipeUpFingers fingerCount: Int, settings: GestureSettings) -> GestureAction? {
        guard settings.enabled, settings.closeUp3 else { return nil }
        return fingerCount == 3 ? .close : nil
    }
}
