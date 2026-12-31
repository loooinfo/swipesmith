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
    public var quit4: Bool
    /// One-finger right-then-down corner: reload (⌘R).
    public var reloadCorner: Bool
    /// One-finger down-then-right corner: close the current tab/window (⌘W).
    public var closeCorner: Bool
    public var sensitivity: SwipeSensitivity

    public init(
        enabled: Bool = true,
        minimize3: Bool = true,
        quit4: Bool = true,
        reloadCorner: Bool = true,
        closeCorner: Bool = true,
        sensitivity: SwipeSensitivity = .medium
    ) {
        self.enabled = enabled
        self.minimize3 = minimize3
        self.quit4 = quit4
        self.reloadCorner = reloadCorner
        self.closeCorner = closeCorner
        self.sensitivity = sensitivity
    }
}

/// Maps recognized gestures to actions, honouring the master switch and each per-gesture toggle.
public enum GestureRouter {
    /// Down-then-right closes (⌘W); right-then-down reloads (⌘R).
    public static func action(for corner: CornerRecognizer.Corner, settings: GestureSettings) -> GestureAction? {
        guard settings.enabled else { return nil }
        switch corner {
        case .downRight:
            return settings.closeCorner ? .close : nil
        case .rightDown:
            return settings.reloadCorner ? .reload : nil
        }
    }

    /// Three fingers minimize, four fingers quit; any other count has no action.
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
}
