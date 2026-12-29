import Foundation

/// Recognizes a single-finger loop or arc drawn on the trackpad.
///
/// With one finger the trackpad normally just moves the pointer, so this recognizer records the
/// path and fits a circle to it (algebraic least-squares fit, which stays accurate for partial
/// arcs as well as full loops). On finger lift it fires only if all of these hold:
/// - the fitted radius sits inside `[minRadius, maxRadius]` (normalized trackpad units),
/// - the path stays close to that circle: RMS radial error / radius <= `maxRadiusVariation`,
/// - the path sweeps at least `minSweepDegrees` around the fitted centre, so half a circle is
///   enough — the loop does not have to close; the direction of travel is reported in the event
///   (raw trackpad coordinates have y pointing up, so a clockwise loop has a negative sweep),
/// - most of the angular travel goes the same way (`minDirectionConsistency`), which rejects
///   back-and-forth scrubbing,
/// - the last sample is no farther than `maxEndpointGapRatio * radius` from the first one,
/// - the whole trace took between `minDuration` and `maxDuration` seconds.
///
/// A second finger, a pressed mouse button, a changed finger id, or an over-long trace cancels
/// the attempt until every finger lifts, so scrolling, click-drags and two-finger gestures can
/// never trigger it.
public struct CircleRecognizer {
    /// Travel direction as seen by the user on the trackpad.
    public enum Direction: Equatable {
        case clockwise
        case counterClockwise
    }

    public enum Event: Equatable {
        case none
        /// A loop/arc was completed. The direction lets callers bind clockwise and
        /// counter-clockwise loops to different actions.
        case fired(Direction)
    }

    private struct Sample {
        var x: Float
        var y: Float
    }

    /// Smallest accepted fitted radius, as a fraction of the trackpad.
    public var minRadius: Float = 0.04
    /// Largest accepted fitted radius.
    public var maxRadius: Float = 0.25
    /// Minimum total angular travel around the fitted centre. Half a circle (180°) is the target;
    /// the default leaves some room for a hand-drawn, slightly sloppy half loop and for the
    /// fitted centre drifting a little on partial arcs.
    public var minSweepDegrees: Double = 155
    public var minDuration: Double = 0.15
    public var maxDuration: Double = 1.2
    /// Largest allowed RMS radial error relative to the fitted radius. Generous enough for a
    /// wobbly, hand-drawn oval rather than a perfect circle.
    public var maxRadiusVariation: Float = 0.42
    /// Largest allowed distance between the last and first sample, relative to the fitted radius.
    /// Two radii correspond to an exact half circle whose ends are a full diameter apart.
    public var maxEndpointGapRatio: Float = 2.2
    /// Minimum fraction of the total angular travel that must go in one direction.
    public var minDirectionConsistency: Double = 0.70
    public var minSamples: Int = 8

    private var samples: [Sample] = []
    private var fingerID: Int32 = -1
    private var startTime: Double = 0
    private var tracking = false
    private var blocked = false

    /// Signed angular travel of the last evaluated trace (negative = clockwise, y-up coordinates).
    public private(set) var lastSweepDegrees: Double = 0

    public init() {}

    /// Feeds one frame. `mouseDown` should be true while any mouse/trackpad button is pressed.
    /// The event fires on the frame where the finger lifts.
    public mutating func feed(_ points: [TouchPoint], time: Double, mouseDown: Bool = false) -> Event {
        if points.isEmpty {
            guard tracking else {
                blocked = false
                return .none
            }
            let direction = evaluate(endTime: time)
            reset()
            return direction.map { .fired($0) } ?? .none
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

    /// Fits `x² + y² + D·x + E·y + F = 0` to the samples with a Kåsa algebraic least-squares fit,
    /// working on mean-centred coordinates for better conditioning. Returns `(centre, radius)`.
    private func fitCircle() -> (cx: Double, cy: Double, radius: Double)? {
        let n = Double(samples.count)
        var meanX = 0.0
        var meanY = 0.0
        for sample in samples {
            meanX += Double(sample.x)
            meanY += Double(sample.y)
        }
        meanX /= n
        meanY /= n

        var suu = 0.0
        var svv = 0.0
        var suv = 0.0
        var suw = 0.0
        var svw = 0.0
        var sw = 0.0
        for sample in samples {
            let u = Double(sample.x) - meanX
            let v = Double(sample.y) - meanY
            let w = u * u + v * v
            suu += u * u
            svv += v * v
            suv += u * v
            suw += u * w
            svw += v * w
            sw += w
        }

        // Normal equations for the centred system:
        // [suu suv 0; suv svv 0; 0 0 n] · [D E F]ᵀ = -[suw svw sw]ᵀ
        let det = suu * svv - suv * suv
        guard abs(det) > 1e-9 else { return nil }

        let d = (-suw * svv + svw * suv) / det
        let e = (-svw * suu + suw * suv) / det
        let f = -sw / n

        let centerU = -d / 2
        let centerV = -e / 2
        let radiusSquared = centerU * centerU + centerV * centerV - f
        guard radiusSquared > 0 else { return nil }
        let radius = radiusSquared.squareRoot()
        guard radius.isFinite else { return nil }
        return (meanX + centerU, meanY + centerV, radius)
    }

    private mutating func evaluate(endTime: Double) -> Direction? {
        guard samples.count >= minSamples else { return nil }
        let duration = endTime - startTime
        guard duration >= minDuration, duration <= maxDuration else { return nil }

        guard let circle = fitCircle() else { return nil }
        let radius = Float(circle.radius)
        guard radius >= minRadius, radius <= maxRadius else { return nil }

        // Radial error against the fitted circle, relative to its radius.
        var squaredError: Double = 0
        for sample in samples {
            let dx = Double(sample.x) - circle.cx
            let dy = Double(sample.y) - circle.cy
            let r = (dx * dx + dy * dy).squareRoot()
            let delta = r - circle.radius
            squaredError += delta * delta
        }
        let variation = (squaredError / Double(samples.count)).squareRoot() / circle.radius
        guard variation <= Double(maxRadiusVariation) else { return nil }

        // Signed angular travel around the fitted centre (unwrapped frame to frame).
        var sweep = 0.0
        var totalAbs = 0.0
        var previous = atan2(Double(samples[0].y) - circle.cy, Double(samples[0].x) - circle.cx)
        for sample in samples.dropFirst() {
            let angle = atan2(Double(sample.y) - circle.cy, Double(sample.x) - circle.cx)
            var delta = angle - previous
            while delta > .pi { delta -= 2 * .pi }
            while delta < -.pi { delta += 2 * .pi }
            sweep += delta
            totalAbs += abs(delta)
            previous = angle
        }
        lastSweepDegrees = sweep * 180 / .pi
        let requiredSweep = minSweepDegrees * .pi / 180
        guard abs(sweep) >= requiredSweep else { return nil }
        guard totalAbs > 0, abs(sweep) >= minDirectionConsistency * totalAbs else { return nil }

        guard let first = samples.first, let last = samples.last else { return nil }
        let gap = hypot(Double(last.x - first.x), Double(last.y - first.y))
        guard gap <= Double(maxEndpointGapRatio) * circle.radius else { return nil }
        // Trackpad y grows upward, so decreasing angle is clockwise for the user.
        return sweep < 0 ? .clockwise : .counterClockwise
    }
}
