import Foundation

/// Recognizes a single-finger L-shaped stroke: a rightward leg followed by a sharp turn into a
/// downward leg.
///
/// Coordinates are normalized trackpad units with `y` pointing up, so "down" is `-y` and
/// "right" is `+x`. The recognizer records the one-finger path and evaluates it when the finger
/// lifts. It fits a two-segment polyline with a corner point and fires only if:
/// - both legs are at least `minLegLength` long and stay within `maxLegDeviationDegrees` of
///   their target axes (right, then down), with their combined deviation within
///   `maxCombinedAxisDeviationDegrees`,
/// - the turn between the legs is within `minTurnDegrees`...`maxTurnDegrees`,
/// - every sample stays close to that polyline (`maxPathDeviationRatio` of the shorter leg) and
///   the path is efficient, i.e. not a loop or a back-and-forth scribble
///   (`maxPathLengthRatio`),
/// - the trace is not a smooth arc (a circle or half loop rotates uniformly instead of having
///   two straight legs),
/// - the whole trace took between `minDuration` and `maxDuration` seconds.
///
/// Only the right-then-down order is recognized; every other L orientation (down-then-right,
/// mirrors, reversals) is rejected. A brief accidental extra contact (a palm edge or a
/// neighbouring fingertip) is tolerated for `extraFingerGrace` seconds; a sustained second
/// finger, three or more fingers, a pressed mouse button, a changed finger id or an over-long
/// trace cancels the attempt until every finger lifts.
public struct CornerRecognizer {
    public enum Event: Equatable {
        case none
        /// A right-then-down L-shaped stroke was completed on finger lift.
        case fired
    }

    private struct Sample {
        var x: Float
        var y: Float
    }

    /// Smallest accepted length of each leg, in normalized trackpad units.
    public var minLegLength: Float = 0.06
    /// How far each leg may lean away from its target axis (hand-drawn Ls are rarely square).
    public var maxLegDeviationDegrees: Double = 42
    /// Allowed range of the angle between the two legs.
    public var minTurnDegrees: Double = 70
    public var maxTurnDegrees: Double = 140
    /// Combined deviation of both legs from their target axes. Prevents a single diagonal
    /// stroke from being split into two moderately slanted legs.
    public var maxCombinedAxisDeviationDegrees: Double = 70
    /// Largest allowed distance from any sample to the fitted two-segment polyline, relative to
    /// the shorter leg. Tolerates a rounded hand-drawn corner but rejects loops.
    public var maxPathDeviationRatio: Float = 0.45
    /// Largest allowed total path length relative to the sum of the two legs.
    public var maxPathLengthRatio: Float = 2.0
    public var minDuration: Double = 0.10
    public var maxDuration: Double = 2.0
    public var minSamples: Int = 6
    /// How long a single stray extra finger may stay down without cancelling the stroke.
    public var extraFingerGrace: Double = 0.12
    /// Minimum movement before another sample is recorded. Filters touch-frame jitter so a
    /// shaky stroke does not inflate the measured path length.
    public var minSampleStep: Float = 0.010

    private var samples: [Sample] = []
    private var latestRaw: Sample?
    private var fingerID: Int32 = -1
    private var startTime: Double = 0
    private var tracking = false
    private var blocked = false
    private var extraFingerStart: Double?

    /// Turn angle of the last accepted stroke, in degrees (90 = a right angle).
    public private(set) var lastTurnDegrees: Double = 0
    /// Human-readable reason the last completed single-finger trace was rejected (debug only).
    public private(set) var lastRejection: String = "no stroke"
    /// Compact geometry summary of the last completed trace (debug only).
    public private(set) var lastTraceSummary: String = ""

    public init() {}

    /// Feeds one frame. `mouseDown` should be true while any mouse/trackpad button is pressed.
    /// The event fires on the frame where the finger lifts.
    public mutating func feed(_ points: [TouchPoint], time: Double, mouseDown: Bool = false) -> Event {
        if points.isEmpty {
            guard tracking else {
                // Keep the rejection reason for the one frame where a cancelled trace lifts,
                // then clear it on the next idle frame so debug logs are not spammed.
                if blocked {
                    blocked = false
                } else {
                    lastRejection = "no stroke"
                    lastTraceSummary = ""
                }
                extraFingerStart = nil
                return .none
            }
            if let latest = latestRaw, let last = samples.last,
               hypot(latest.x - last.x, latest.y - last.y) > 0.002 {
                samples.append(latest)
            }
            let fired = evaluate(endTime: time)
            reset()
            return fired ? .fired : .none
        }
        if blocked { return .none }
        // Any non-single-finger contact aborts a stroke in progress. When nothing was being
        // tracked there is no stroke to explain, so just stay blocked until every finger
        // lifts: ordinary two-finger scrolling and three-finger swipes never show up as
        // failed single-finger gestures in the debug log.
        if mouseDown {
            cancel(reason: "button held down")
            return .none
        }
        if points.count >= 3 {
            cancel(reason: "\(points.count) fingers down")
            return .none
        }
        if points.count == 2 {
            // A palm edge or neighbouring fingertip often touches for one or two frames during
            // a one-finger stroke. Ignore it briefly; cancel if it persists or replaces the finger.
            if !tracking || !points.contains(where: { $0.id == fingerID }) {
                cancel(reason: "two fingers down")
                return .none
            }
            if time - startTime > maxDuration {
                cancel(reason: "too slow")
                return .none
            }
            if let started = extraFingerStart {
                if time - started > extraFingerGrace {
                    cancel(reason: "extra finger stayed down")
                    return .none
                }
            } else {
                extraFingerStart = time
            }
            return .none
        }

        extraFingerStart = nil
        let point = points[0]
        if !tracking {
            tracking = true
            fingerID = point.id
            startTime = time
            let s = Sample(x: point.x, y: point.y)
            samples = [s]
            latestRaw = s
            lastRejection = "no stroke"
            return .none
        }
        guard point.id == fingerID else {
            cancel(reason: "finger id changed")
            return .none
        }
        if time - startTime > maxDuration {
            cancel(reason: "too slow")
            return .none
        }
        let s = Sample(x: point.x, y: point.y)
        latestRaw = s
        if let last = samples.last,
           hypot(s.x - last.x, s.y - last.y) < minSampleStep {
            return .none
        }
        samples.append(s)
        return .none
    }

    /// Aborts an in-progress stroke with `reason`. With no stroke in progress it only blocks
    /// the rest of this touch and leaves no rejection behind.
    private mutating func cancel(reason: String) {
        guard tracking else {
            blocked = true
            lastRejection = "no stroke"
            lastTraceSummary = ""
            return
        }
        samples.removeAll()
        latestRaw = nil
        tracking = false
        blocked = true
        fingerID = -1
        extraFingerStart = nil
        lastRejection = reason
    }

    private mutating func reset() {
        samples.removeAll()
        latestRaw = nil
        tracking = false
        blocked = false
        fingerID = -1
        extraFingerStart = nil
    }

    private struct Fit {
        let turn: Double
        let score: Double
    }

    private struct Candidate {
        var len1: Double = 0
        var len2: Double = 0
        var dev1: Double = 180
        var dev2: Double = 180
        var turn: Double = 180
        var lengthRatio: Double = 0
        var deviation: Double = 0
        var violation: Double = 0
    }

    private mutating func evaluate(endTime: Double) -> Bool {
        let count = samples.count
        let duration = endTime - startTime
        let minX = samples.map(\.x).min() ?? 0
        let maxX = samples.map(\.x).max() ?? 0
        let minY = samples.map(\.y).min() ?? 0
        let maxY = samples.map(\.y).max() ?? 0
        lastTraceSummary = String(
            format: "start=(%.2f,%.2f) end=(%.2f,%.2f) span=(%.2f,%.2f) samples=%d dur=%.2fs",
            samples[0].x, samples[0].y, samples[count - 1].x, samples[count - 1].y,
            maxX - minX, maxY - minY, count, duration
        )
        // The corner search below needs a sample strictly inside both ends (index 2..count-3).
        guard count >= max(minSamples, 5) else {
            lastRejection = "only \(count) samples"
            return false
        }
        guard duration >= minDuration else {
            lastRejection = String(format: "too fast (%.2fs)", duration)
            return false
        }
        guard duration <= maxDuration else {
            lastRejection = String(format: "too slow (%.2fs)", duration)
            return false
        }

        let first = samples[0]
        let last = samples[count - 1]
        let pathLength = smoothedPathLength()

        // A uniformly turning arc (a circle or half loop) is not an L even if a single corner
        // index happens to fit the loose geometric bounds: split the trace into eight arc-length
        // chunks and check that the turn is not spread evenly across all of them.
        if isSmoothArc() {
            lastRejection = "smooth arc, not a corner"
            return false
        }

        var best: Fit?
        var closest = Candidate(violation: .infinity)
        for k in 2..<(count - 2) {
            let cornerPoint = samples[k]
            let leg1x = Double(cornerPoint.x - first.x)
            let leg1y = Double(cornerPoint.y - first.y)
            let leg2x = Double(last.x - cornerPoint.x)
            let leg2y = Double(last.y - cornerPoint.y)
            let len1 = hypot(leg1x, leg1y)
            let len2 = hypot(leg2x, leg2y)

            let turn = angleBetween(leg1x, leg1y, leg2x, leg2y)
            let lengthRatio = pathLength / max(0.000001, len1 + len2)
            let deviation = polylineDeviation(cornerIndex: k) / max(0.000001, min(len1, len2))

            // Target axes: first leg to the right (+x), second leg down (-y).
            let dev1 = angleBetween(leg1x, leg1y, 1, 0)
            let dev2 = angleBetween(leg2x, leg2y, 0, -1)

            let violation =
                max(0, Double(minLegLength) - len1) / Double(minLegLength) +
                max(0, Double(minLegLength) - len2) / Double(minLegLength) +
                max(0, dev1 - maxLegDeviationDegrees) / 90 +
                max(0, dev2 - maxLegDeviationDegrees) / 90 +
                max(0, dev1 + dev2 - maxCombinedAxisDeviationDegrees) / 180 +
                max(0, minTurnDegrees - turn) / 90 +
                max(0, turn - maxTurnDegrees) / 90 +
                max(0, lengthRatio - Double(maxPathLengthRatio)) +
                max(0, deviation - Double(maxPathDeviationRatio))
            if violation < closest.violation {
                closest = Candidate(
                    len1: len1, len2: len2, dev1: dev1, dev2: dev2,
                    turn: turn, lengthRatio: lengthRatio, deviation: deviation,
                    violation: violation
                )
            }

            guard len1 >= Double(minLegLength), len2 >= Double(minLegLength),
                  turn >= minTurnDegrees, turn <= maxTurnDegrees,
                  lengthRatio <= Double(maxPathLengthRatio),
                  deviation <= Double(maxPathDeviationRatio),
                  dev1 <= maxLegDeviationDegrees, dev2 <= maxLegDeviationDegrees,
                  dev1 + dev2 <= maxCombinedAxisDeviationDegrees else { continue }

            let axisPenalty = (dev1 + dev2) / (2 * max(1, maxLegDeviationDegrees)) * 0.5
            let score = deviation / Double(maxPathDeviationRatio)
                + abs(turn - 90) / 90
                + axisPenalty
            if best == nil || score < best!.score {
                best = Fit(turn: turn, score: score)
            }
        }

        guard let best else {
            lastRejection = String(
                format: "legs %.3f/%.3f, axis %.0f°/%.0f°, turn %.0f°, path %.2f, dev %.2f (%d samples, %.2fs)",
                closest.len1, closest.len2, closest.dev1, closest.dev2,
                closest.turn, closest.lengthRatio, closest.deviation, count, duration
            )
            return false
        }
        lastTurnDegrees = best.turn
        lastRejection = "accepted"
        return true
    }

    /// Returns true when the trace turns steadily through its whole length (a circle or arc)
    /// rather than having two comparatively straight legs. Uses eight equal arc-length chunks,
    /// so the check does not depend on where the arc starts.
    private func isSmoothArc() -> Bool {
        let count = samples.count
        guard count >= 8 else { return false }
        var cumulative: [Double] = [0]
        for i in 1..<count {
            cumulative.append(cumulative[i - 1] + hypot(
                Double(samples[i].x - samples[i - 1].x),
                Double(samples[i].y - samples[i - 1].y)
            ))
        }
        let total = cumulative[count - 1]
        guard total > 0 else { return false }

        func point(at distance: Double) -> Sample {
            var i = 1
            while i < count - 1 && cumulative[i] < distance { i += 1 }
            let span = cumulative[i] - cumulative[i - 1]
            let t = span > 0 ? Float((distance - cumulative[i - 1]) / span) : 0
            return Sample(
                x: samples[i - 1].x + (samples[i].x - samples[i - 1].x) * t,
                y: samples[i - 1].y + (samples[i].y - samples[i - 1].y) * t
            )
        }

        let points = (0...8).map { point(at: total * Double($0) / 8) }
        let directions = (0..<8).map { i in
            atan2(Double(points[i + 1].y - points[i].y), Double(points[i + 1].x - points[i].x))
        }
        let turns = (1..<8).map { i in normalizeAngle(directions[i] - directions[i - 1]) }
        let totalSignedTurn = abs(turns.reduce(0, +)) * 180 / .pi
        let smallestTurn = turns.map { abs($0) }.min()! * 180 / .pi
        // A half or larger circle turns continuously (>= 110° total, >= 16° in every chunk),
        // while an L has long straight stretches with near-zero turn.
        return totalSignedTurn > 110 && smallestTurn > 16
    }

    private func normalizeAngle(_ radians: Double) -> Double {
        var a = radians
        while a > .pi { a -= 2 * .pi }
        while a < -.pi { a += 2 * .pi }
        return a
    }

    /// Path length after a light 3-tap smoothing, so frame-to-frame jitter does not make a
    /// genuinely straight leg look like a long scribble.
    private func smoothedPathLength() -> Double {
        let count = samples.count
        guard count >= 3 else { return 0 }
        var length = 0.0
        var previous = samples[0]
        for i in 1..<(count - 1) {
            let smooth = Sample(
                x: (samples[i - 1].x + 2 * samples[i].x + samples[i + 1].x) / 4,
                y: (samples[i - 1].y + 2 * samples[i].y + samples[i + 1].y) / 4
            )
            length += hypot(Double(smooth.x - previous.x), Double(smooth.y - previous.y))
            previous = smooth
        }
        length += hypot(Double(samples[count - 1].x - previous.x), Double(samples[count - 1].y - previous.y))
        return length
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
