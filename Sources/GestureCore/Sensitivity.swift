// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
/// How far fingers must travel before a downward swipe is recognized.
public enum SwipeSensitivity: String, CaseIterable {
    case low
    case medium
    case high

    /// Required downward travel as a fraction of the trackpad height.
    public var threshold: Float {
        switch self {
        case .low: return 0.18
        case .medium: return 0.12
        case .high: return 0.08
        }
    }
}
