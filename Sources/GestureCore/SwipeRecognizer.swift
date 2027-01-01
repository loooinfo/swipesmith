// Portions adapted from ThreeFingerMinimize by vivogf (MIT License) -- see NOTICE.md and LICENSE.
/// Recognizes a vertical swipe (downward or upward) that starts with exactly `fingerCount` fingers.
///
/// The state machine follows each finger by its identifier: the trackpad often fails to report
/// one finger for a frame during a fast swipe, so travel is averaged over the armed fingers
/// that are still present (at least `fingerCount - 1`). If more fingers than expected appear at
/// any point the whole gesture is ignored, so lifting fingers one by one after a wider gesture
/// can never trigger a narrower one. Each gesture fires at most once.
///
/// The core arming/travel/lift-grace rules are adapted from `SwipeDetector` in
/// ThreeFingerMinimize by vivogf (MIT License), generalized here to any finger count:
/// https://github.com/vivogf/ThreeFingerMinimize
public struct SwipeRecognizer {
    public enum Direction: Equatable {
        case down
        case up
    }

    public enum Event: Equatable {
        case none
        /// Exactly `fingerCount` fingers are down and tracking started. `delay` is the time
        /// since the first touch of this gesture.
        case armed(delay: Double)
        /// The expected number of fingers appeared, but too long after the first touch.
        case late(delay: Double)
        /// The swipe met the distance and direction requirements.
        case fired
        /// All fingers lifted; `travel` is the last measured travel along `direction`.
        case ended(travel: Float)
    }

    public let fingerCount: Int
    /// Which vertical direction counts as a swipe.
    public let direction: Direction
    /// Minimum average travel along `direction`, as a fraction of trackpad height.
    public var threshold: Float
    /// Vertical travel must exceed horizontal travel by this factor.
    public var directionRatio: Float
    /// The extra fingers must land within this many seconds of the first touch, so a palm or
    /// thumb brushing the trackpad during a two-finger scroll does not arm the gesture.
    public var armWindow: Double
    /// Every tracked finger must cover this share of the threshold, so a resting finger next
    /// to moving ones does not count as a swipe.
    public var fingerShare: Float
    /// A frame carrying contacts but no touching fingers only ends the gesture after this
    /// grace period; a single such frame mid-swipe is a dropout.
    public var liftGrace: Double

    private var maxFingers = 0
    private var armed = false
    private var fired = false
    private var late = false
    private var start: [Int32: TouchPoint] = [:]
    private var lastTravel: Float = 0
    private var firstTouch: Double = 0
    private var emptySince: Double?
    private var blocked = false

    public init(
        fingerCount: Int,
        direction: Direction = .down,
        threshold: Float = 0.12,
        directionRatio: Float = 1.5,
        armWindow: Double = 0.3,
        fingerShare: Float = 0.4,
        liftGrace: Double = 0.05
    ) {
        precondition(fingerCount >= 2, "a swipe needs at least two fingers")
        self.fingerCount = fingerCount
        self.direction = direction
        self.threshold = threshold
        self.directionRatio = directionRatio
        self.armWindow = armWindow
        self.fingerShare = fingerShare
        self.liftGrace = liftGrace
    }

    /// Feeds one frame of touching fingers. `contacts` is the number of raw contacts in the
    /// frame including non-touching ones; `time` is the frame timestamp in seconds.
    public mutating func feed(_ points: [TouchPoint], contacts: Int? = nil, time: Double = 0) -> Event {
        if blocked {
            if points.isEmpty && (contacts ?? 0) == 0 { blocked = false; return end() }
            return .none
        }
        if points.isEmpty {
            guard maxFingers > 0 else { return .none }
            if (contacts ?? 0) == 0 { return end() }
            guard let since = emptySince else {
                emptySince = time
                return .none
            }
            return time - since >= liftGrace ? end() : .none
        }
        if let since = emptySince {
            emptySince = nil
            if time - since >= liftGrace { _ = end() }
        }

        let count = points.count
        if maxFingers == 0 { firstTouch = time }
        maxFingers = max(maxFingers, count)
        if maxFingers > fingerCount {
            armed = false
            return .none
        }

        if !armed {
            guard !fired, !late, count == fingerCount else { return .none }
            let delay = time - firstTouch
            guard delay <= armWindow else {
                late = true
                return .late(delay: delay)
            }
            armed = true
            start = Dictionary(points.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            lastTravel = 0
            return .armed(delay: delay)
        }

        let moves = points.compactMap { point in
            start[point.id].map { (travel: direction == .down ? $0.y - point.y : point.y - $0.y,
                                  side: point.x - $0.x) }
        }
        // One lost finger is tolerated (a fast swipe can briefly drop a contact), two are not.
        guard moves.count >= fingerCount - 1 else { return .none }
        let n = Float(moves.count)
        let travel = moves.reduce(0) { $0 + $1.travel } / n
        let side = abs(moves.reduce(0) { $0 + $1.side } / n)
        let slowest = moves.map(\.travel).min() ?? 0
        lastTravel = travel
        if travel >= threshold, slowest >= threshold * fingerShare, travel > side * directionRatio {
            armed = false
            fired = true
            return .fired
        }
        return .none
    }

    /// Cancels any in-progress gesture without emitting an event.
    public mutating func cancel() {
        _ = end()
        blocked = true
    }

    private mutating func end() -> Event {
        let travel = lastTravel
        maxFingers = 0
        armed = false
        fired = false
        late = false
        start.removeAll()
        lastTravel = 0
        emptySince = nil
        return .ended(travel: travel)
    }
}
