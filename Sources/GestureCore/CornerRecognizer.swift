import Foundation

/// Recognizes a single-finger L-shaped stroke: one clear straight leg followed by a sharp turn
/// into a perpendicular leg, the trackpad equivalent of a browser mouse gesture.
///
/// Coordinates are normalized trackpad units with `y` pointing up, so "down" is `-y` and
/// "right" is `+x`. The recognizer records the one-finger path and evaluates it when the finger
/// lifts. It fits a two-segment polyline with a corner point and fires only if:
/// - both legs are at least `minLegLength` long and stay within `maxLegDeviationDegrees` of
///   their requested axes (down then right, or right then down),
/// - the turn between the legs is near a right angle (`minTurnDegrees`...`maxTurnDegrees`),
/// - every sample stays close to that polyline (`maxPathDeviationRatio` of the shorter leg) and
///   the path is efficient, i.e. not a loop or a back-and-forth scribble
///   (`maxPathLengthRatio`),
/// - the whole trace took between `minDuration` and `maxDuration` seconds.
///
/// Because the two legs are close to perpendicular axes, a straight diagonal, a single swipe, a
/// full circle or a zigzag never fires. A second finger, a pressed mouse button, a changed
/// finger id or an over-long trace cancels the attempt until every finger lifts, so scrolling,
/// click-drags and multi-finger gestures can never trigger it.
public struct CornerRecognizer {
    /// The order of the two legs as seen by the user on the trackpad.
    public enum Corner: Equatable {
        /// Downward leg first, then a rightward leg: bound to close (⌘W).
        case downRight
        /// Rightward leg first, then a downward leg: bound to reload (⌘R).
        case rightDown
    }

    public enum Event: Equatable {
        case none
        /// An L-shaped stroke was completed; `Corner` lets callers bind the two orders to
        /// different actions.
        case fired(Corner)
    }

    private struct Sample {
        var x: Float
        var y: Float
    }

    /// Smallest accepted length of each leg, in normalized trackpad units.
    public var minLegLength: Float = 0.09
    /// How far each leg may lean away from its target axis.
    public var maxLegDeviationDegrees: Double = 40
    /// Allowed range of the angle between the two legs (90° is a crisp corner).
    public var minTurnDegrees: Double = 55
    public var maxTurnDegrees: Double = 135
    /// Largest allowed distance from any sample to the fitted two-segment polyline, relative to
    /// the shorter leg. Tolerates a rounded hand-drawn corner but rejects loops.
    public var maxPathDeviationRatio: Float = 0.40
    /// Largest allowed total path length relative to the sum of the two legs. An ideal L is 1.0;
    /// loops and scribbles are well above this bound.
    public var maxPathLengthRatio: Float = 1.8
    public var minDuration: Double = 0.15
    public var maxDuration: Double = 1.5
    public var minSamples: Int = 10

    private var samples: [Sample] = []
    private var fingerID: Int32 = -1
    private var startTime: Double = 0
    private var tracking = false
    private var blocked = false

    /// Turn angle of the last accepted stroke, in degrees (90 = a right angle).
    public private(set) var lastTurnDegrees: Double = 0

    public init() {}

    /// Feeds one frame. `mouseDown` should be true while any mouse/trackpad button is pressed.
    /// The event fires on the frame where the finger lifts.
    public mutating func feed(_ points: [TouchPoint], time: Double, mouseDown: Bool = false) -> Event {
        if points.isEmpty {
            guard tracking else {
                blocked = false
                return .none
            }
            let corner = evaluate(endTime: time)
            reset()
            return corner.map { .fired($0) } ?? .none
        }
        if blocked { return .none }
        if mouseDown {
            cancelUntilLift()
            return .none
        }
        guard points.count == 1 else {
            cancelUntilLift()
            return .none
        }
        let point = points[0]
        if !tracking {
            tracking = true
            fingerID = point.id
            startTime = time
            samples = [Sample(x: point.x, y: point.y)]
            return .none
        }
        guard point.id == fingerID else {
            cancelUntilLift()
            return .none
        }
        if time - startTime > maxDuration {
            cancelUntilLift()
            return .none
        }
        samples.append(Sample(x: point.x, y: point.y))
        return .none
    }

    private mutating func cancelUntilLift() {
        samples.removeAll()
        tracking = false
        blocked = true
        fingerID = -1
    }

    private mutating func reset() {
        samples.removeAll()
        tracking = false
        blocked = false
        fingerID = -1
    }

    private struct Fit {
        let corner: Corner
        let turn: Double
        let score: Double
    }

    private mutating func evaluate(endTime: Double) -> Corner? {
        let count = samples.count
        guard count >= max(minSamples, 5) else { return nil }
        let duration = endTime - startTime
        guard duration >= minDuration, duration <= maxDuration else { return nil }

        let first = samples[0]
        let last = samples[count - 1]
        var pathLength = 0.0
        for i in 1..<count {
            pathLength += hypot(
                Double(samples[i].x - samples[i - 1].x),
                Double(samples[i].y - samples[i - 1].y)
            )
        }

        var best: Fit?
        for k in 2..<(count - 2) {
            let cornerPoint = samples[k]
            let leg1x = Double(cornerPoint.x - first.x)
            let leg1y = Double(cornerPoint.y - first.y)
            let leg2x = Double(last.x - cornerPoint.x)
            let leg2y = Double(last.y - cornerPoint.y)
            let len1 = hypot(leg1x, leg1y)
            let len2 = hypot(leg2x, leg2y)
            guard len1 >= Double(minLegLength), len2 >= Double(minLegLength) else { continue }

            let turn = angleBetween(leg1x, leg1y, leg2x, leg2y)
            guard turn >= minTurnDegrees, turn <= maxTurnDegrees else { continue }

            let shorter = min(len1, len2)
            let lengthRatio = pathLength / (len1 + len2)
            guard lengthRatio <= Double(maxPathLengthRatio) else { continue }

            let deviation = polylineDeviation(cornerIndex: k) / shorter
            guard deviation <= Double(maxPathDeviationRatio) else { continue }

            for corner in [Corner.downRight, Corner.rightDown] {
                let targets: (x1: Double, y1: Double, x2: Double, y2: Double)
                switch corner {
                case .downRight: targets = (0, -1, 1, 0)
                case .rightDown: targets = (1, 0, 0, -1)
                }
                let dev1 = angleBetween(leg1x, leg1y, targets.x1, targets.y1)
                let dev2 = angleBetween(leg2x, leg2y, targets.x2, targets.y2)
                guard dev1 <= maxLegDeviationDegrees, dev2 <= maxLegDeviationDegrees else { continue }

                let axisPenalty = (dev1 + dev2) / (2 * max(1, maxLegDeviationDegrees)) * 0.5
                let score = deviation / Double(maxPathDeviationRatio)
                    + abs(turn - 90) / 90
                    + axisPenalty
                if best == nil || score < best!.score {
                    best = Fit(corner: corner, turn: turn, score: score)
                }
            }
        }

        guard let best else { return nil }
        lastTurnDegrees = best.turn
        return best.corner
    }

    /// Largest distance from any sample to the two-segment polyline `first -> samples[k] -> last`.
    private func polylineDeviation(cornerIndex k: Int) -> Double {
        let first = samples[0]
        let cornerPoint = samples[k]
        let last = samples[samples.count - 1]
        var worst = 0.0
        for sample in samples {
            let d1 = segmentDistance(sample, first, cornerPoint)
            let d2 = segmentDistance(sample, cornerPoint, last)
            worst = max(worst, min(d1, d2))
        }
        return worst
    }

    private func segmentDistance(_ p: Sample, _ a: Sample, _ b: Sample) -> Double {
        let px = Double(p.x), py = Double(p.y)
        let ax = Double(a.x), ay = Double(a.y)
        let bx = Double(b.x), by = Double(b.y)
        let vx = bx - ax, vy = by - ay
        let wx = px - ax, wy = py - ay
        let lengthSquared = vx * vx + vy * vy
        guard lengthSquared > 0 else { return hypot(wx, wy) }
        let t = max(0, min(1, (wx * vx + wy * vy) / lengthSquared))
        return hypot(px - (ax + t * vx), py - (ay + t * vy))
    }

    /// Angle between two vectors in degrees, 0...180.
    private func angleBetween(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        let m1 = hypot(x1, y1)
        let m2 = hypot(x2, y2)
        guard m1 > 0, m2 > 0 else { return 180 }
        let cosine = max(-1, min(1, (x1 * x2 + y1 * y2) / (m1 * m2)))
        return acos(cosine) * 180 / .pi
    }
}
