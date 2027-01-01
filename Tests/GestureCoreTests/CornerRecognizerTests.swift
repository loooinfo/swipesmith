import Foundation
import Testing
@testable import GestureCore

@Suite struct CornerRecognizerTests {
    /// Shape used to build synthetic strokes. Only `rightDown` is recognized; the other shapes
    /// are negative cases proving the removed orientations never fire.
    private enum LShape {
        /// First leg to the right, then a leg downward (the reload gesture).
        case rightDown
        /// First leg downward, then a leg to the right (retired ⌘W gesture).
        case downRight
    }

    /// Builds a single-finger L-shaped stroke with straight legs and an optional rounded corner.
    private func lPath(
        _ shape: LShape,
        originX: Float = 0.35,
        originY: Float = 0.75,
        leg1: Float = 0.16,
        leg2: Float = 0.16,
        fillet: Float = 0,
        stepsPerLeg: Int = 14,
        jitter: Float = 0
    ) -> [TouchPoint] {
        var raw: [(Float, Float)] = []
        let f = min(fillet, min(leg1, leg2) * 0.45)

        func appendLine(from a: (Float, Float), to b: (Float, Float)) {
            let n = max(stepsPerLeg, 1)
            for i in 0...n {
                let t = Float(i) / Float(n)
                raw.append((a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t))
            }
        }

        func endPoint(_ shape: LShape, _ ox: Float, _ oy: Float, _ l1: Float, _ l2: Float) -> (Float, Float) {
            switch shape {
            case .rightDown: return (ox + l1, oy - l2)
            case .downRight: return (ox + l2, oy - l1)
            }
        }

        let start = (originX, originY)
        let end = endPoint(shape, originX, originY, leg1, leg2)

        switch shape {
        case .rightDown:
            if f <= 0 {
                appendLine(from: start, to: (originX + leg1, originY))
                appendLine(from: (originX + leg1, originY), to: end)
            } else {
                appendLine(from: start, to: (originX + leg1 - f, originY))
                let a = (originX + leg1 - f, originY)
                let control = (originX + leg1, originY)
                let b = (originX + leg1, originY - f)
                for i in 1...8 {
                    let t = Float(i) / 8
                    let mt = 1 - t
                    raw.append((
                        mt * mt * a.0 + 2 * mt * t * control.0 + t * t * b.0,
                        mt * mt * a.1 + 2 * mt * t * control.1 + t * t * b.1
                    ))
                }
                appendLine(from: b, to: end)
            }
        case .downRight:
            if f <= 0 {
                appendLine(from: start, to: (originX, originY - leg1))
                appendLine(from: (originX, originY - leg1), to: end)
            } else {
                appendLine(from: start, to: (originX, originY - leg1 + f))
                let a = (originX, originY - leg1 + f)
                let control = (originX, originY - leg1)
                let b = (originX + f, originY - leg1)
                for i in 1...8 {
                    let t = Float(i) / 8
                    let mt = 1 - t
                    raw.append((
                        mt * mt * a.0 + 2 * mt * t * control.0 + t * t * b.0,
                        mt * mt * a.1 + 2 * mt * t * control.1 + t * t * b.1
                    ))
                }
                appendLine(from: b, to: end)
            }
        }

        return raw.enumerated().map { index, p in
            let wobbleX = jitter == 0 ? 0 : jitter * cos(Float(index) * 1.9)
            let wobbleY = jitter == 0 ? 0 : jitter * sin(Float(index) * 1.3)
            return TouchPoint(id: 1, x: p.0 + wobbleX, y: p.1 + wobbleY)
        }
    }

    @discardableResult
    private func run(
        _ recognizer: inout CornerRecognizer,
        path: [TouchPoint],
        duration: Double = 0.45,
        mouseDown: Bool = false
    ) -> [CornerRecognizer.Event] {
        var fired: [CornerRecognizer.Event] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let time = duration * Double(index) / Double(n)
            let event = recognizer.feed([point], time: time, mouseDown: mouseDown)
            if event == .fired { fired.append(event) }
        }
        if recognizer.feed([], time: duration + 0.02) == .fired {
            fired.append(.fired)
        }
        return fired
    }

    @Test func rightThenDownFiresOnLift() {
        var r = CornerRecognizer()
        let fired = run(&r, path: lPath(.rightDown))
        #expect(fired == [.fired])
        #expect(abs(r.lastTurnDegrees - 90) < 3, "a crisp corner is ~90°")
    }

    @Test func downThenRightNoLongerFires() {
        var r = CornerRecognizer()
        // The retired ⌘W gesture must never be recognized again, not even as reload.
        #expect(run(&r, path: lPath(.downRight)) == [])
        #expect(r.lastRejection.contains("legs"), "rejected as wrong orientation: \(r.lastRejection)")
    }

    @Test func roundedCornerStillFires() {
        var r = CornerRecognizer()
        #expect(run(&r, path: lPath(.rightDown, fillet: 0.05)) == [.fired], "a hand-drawn corner has some rounding")
    }

    @Test func straightLinesAndDiagonalDoNotFire() {
        var r = CornerRecognizer()
        func runPath(_ points: [(Float, Float)]) -> [CornerRecognizer.Event] {
            let path = points.enumerated().map { index, p in
                TouchPoint(id: 1, x: p.0, y: p.1)
            }
            return run(&r, path: path)
        }
        func line(from a: (Float, Float), to b: (Float, Float), steps: Int = 30) -> [(Float, Float)] {
            (0...steps).map { i in
                let t = Float(i) / Float(steps)
                return (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t)
            }
        }
        #expect(runPath(line(from: (0.35, 0.75), to: (0.35, 0.40))) == [], "straight down")
        #expect(runPath(line(from: (0.30, 0.60), to: (0.65, 0.60))) == [], "straight right")
        #expect(runPath(line(from: (0.30, 0.75), to: (0.65, 0.40))) == [], "diagonal")
        #expect(runPath(line(from: (0.30, 0.75), to: (0.55, 0.35))) == [], "steep diagonal")
        #expect(runPath(line(from: (0.35, 0.40), to: (0.35, 0.75))) == [], "straight up")
        #expect(runPath(line(from: (0.65, 0.60), to: (0.30, 0.60))) == [], "straight left")
    }

    @Test func mirroredOrWrongOrderDoesNotFire() {
        var r = CornerRecognizer()
        // Down then left.
        let downLeft = lPath(.downRight).map { TouchPoint(id: 1, x: 1 - $0.x, y: $0.y) }
        #expect(run(&r, path: downLeft) == [])
        // Right then up.
        let rightUp = lPath(.rightDown).map { TouchPoint(id: 1, x: $0.x, y: 1 - $0.y) }
        #expect(run(&r, path: rightUp) == [])
        // Up then right.
        let upRight = lPath(.downRight).map { TouchPoint(id: 1, x: $0.x, y: 1 - $0.y) }
        #expect(run(&r, path: upRight) == [])
        // Left then down (mirror of the reload gesture).
        let leftDown = lPath(.rightDown).map { TouchPoint(id: 1, x: 1 - $0.x, y: $0.y) }
        #expect(run(&r, path: leftDown) == [])
    }

    @Test func shortLegDoesNotFire() {
        var r = CornerRecognizer()
        #expect(run(&r, path: lPath(.rightDown, leg1: 0.03, leg2: 0.16)) == [], "first leg too short")
        #expect(run(&r, path: lPath(.rightDown, leg1: 0.16, leg2: 0.03)) == [], "second leg too short")
        #expect(run(&r, path: lPath(.rightDown, leg1: 0.035, leg2: 0.035)) == [], "both too short")
        #expect(run(&r, path: lPath(.rightDown, leg1: 0.07, leg2: 0.07)) == [.fired], "small but usable")
    }

    @Test func fullCircleAndZigzagDoNotFire() {
        var r = CornerRecognizer()
        func draw(_ points: [(Float, Float)]) -> [CornerRecognizer.Event] {
            let path = points.enumerated().map { index, p in TouchPoint(id: 1, x: p.0, y: p.1) }
            return run(&r, path: path)
        }
        let circle = (0...60).map { step -> (Float, Float) in
            let angle = 0.4 + Double(step) / 60 * 2 * .pi
            return (0.5 + Float(cos(angle)) * 0.10, 0.5 + Float(sin(angle)) * 0.10)
        }
        #expect(draw(circle) == [], "a full loop is not an L")
        let reverseCircle = (0...60).map { step -> (Float, Float) in
            let angle = 0.4 - Double(step) / 60 * 2 * .pi
            return (0.5 + Float(cos(angle)) * 0.10, 0.5 + Float(sin(angle)) * 0.10)
        }
        #expect(draw(reverseCircle) == [])
        let zigzag = (0...40).map { step -> (Float, Float) in
            let t = Float(step) / 40
            return (0.3 + 0.4 * t, 0.7 - 0.3 * t + 0.06 * sin(t * 14 * .pi))
        }
        #expect(draw(zigzag) == [], "back-and-forth scribble is not an L")
    }

    @Test func durationBounds() {
        var r = CornerRecognizer()
        let path = lPath(.rightDown)
        #expect(run(&r, path: path, duration: 0.04) == [], "too fast")
        #expect(run(&r, path: path, duration: 2.3) == [], "too slow")
        #expect(run(&r, path: path, duration: 0.5) == [.fired])
    }

    @Test func mouseDownBlocksGesture() {
        var r = CornerRecognizer()
        let path = lPath(.rightDown)
        #expect(run(&r, path: path, mouseDown: true) == [], "click-drag is not a gesture")
        #expect(run(&r, path: path, mouseDown: false) == [.fired])
    }

    @Test func briefSecondFingerIsTolerated() {
        var r = CornerRecognizer()
        let path = lPath(.rightDown)
        var fired: [CornerRecognizer.Event] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let time = 0.45 * Double(index) / Double(n)
            var frame = [point]
            if index == path.count / 2 {
                frame.append(TouchPoint(id: 2, x: 0.2, y: 0.2))
            }
            let event = r.feed(frame, time: time)
            if event == .fired { fired.append(event) }
        }
        if r.feed([], time: 0.5) == .fired { fired.append(.fired) }
        #expect(fired == [.fired], "a one-frame palm-edge touch must not kill the stroke")
    }

    @Test func sustainedSecondFingerBlocksUntilLift() {
        var r = CornerRecognizer()
        let path = lPath(.rightDown)
        var fired: [CornerRecognizer.Event] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let time = 1.0 * Double(index) / Double(n)
            var frame = [point]
            if index >= path.count / 2 - 2 && index <= path.count / 2 + 2 {
                frame.append(TouchPoint(id: 2, x: 0.2, y: 0.2))
            }
            let event = r.feed(frame, time: time)
            if event == .fired { fired.append(event) }
        }
        if r.feed([], time: 1.05) == .fired { fired.append(.fired) }
        #expect(fired == [])
        #expect(r.lastRejection == "extra finger stayed down")
        #expect(run(&r, path: lPath(.rightDown)) == [.fired], "next stroke works again")
        _ = r.feed([], time: 1.6)
        #expect(r.lastRejection == "no stroke", "idle frames must not repeat the old rejection reason")
    }

    @Test func multiFingerGesturesDoNotLeaveRejectionNoise() {
        var r = CornerRecognizer()
        // A completed (rejected) stroke leaves a reason behind...
        let straight = (0...20).map { i in TouchPoint(id: 1, x: 0.3 + 0.01 * Float(i), y: 0.5) }
        #expect(run(&r, path: straight) == [])
        #expect(r.lastRejection.contains("legs"))
        // ...but an ordinary two-finger scroll or three-finger swipe must not report anything.
        _ = r.feed([TouchPoint(id: 1, x: 0.3, y: 0.3), TouchPoint(id: 2, x: 0.5, y: 0.5)], time: 1.0)
        _ = r.feed([], time: 1.1)
        #expect(r.lastRejection == "no stroke")
        #expect(r.lastTraceSummary == "")

        _ = r.feed([
            TouchPoint(id: 1, x: 0.3, y: 0.3),
            TouchPoint(id: 2, x: 0.5, y: 0.5),
            TouchPoint(id: 3, x: 0.7, y: 0.6),
        ], time: 2.0)
        _ = r.feed([], time: 2.1)
        #expect(r.lastRejection == "no stroke")
        #expect(r.lastTraceSummary == "")
    }

    @Test func fingerIDChangeCancels() {
        var r = CornerRecognizer()
        let path = lPath(.rightDown)
        var fired: [CornerRecognizer.Event] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let switched = TouchPoint(id: index < path.count / 2 ? 1 : 2, x: point.x, y: point.y)
            let event = r.feed([switched], time: 0.45 * Double(index) / Double(n))
            if event == .fired { fired.append(event) }
        }
        if r.feed([], time: 0.5) == .fired { fired.append(.fired) }
        #expect(fired == [])
        #expect(run(&r, path: lPath(.rightDown)) == [.fired])
    }

    @Test func jitteryHandDrawnCornerStillFires() {
        var r = CornerRecognizer()
        #expect(run(&r, path: lPath(.rightDown, fillet: 0.04, jitter: 0.006)) == [.fired],
                "a slightly shaky corner is still a corner")
    }

    @Test func sloppySmallRoundedCornerStillFires() {
        var r = CornerRecognizer()
        // A short, rounded, noticeably slanted L — the kind a finger actually draws.
        let path = lPath(.rightDown, leg1: 0.09, leg2: 0.08, fillet: 0.04, jitter: 0.008)
        let fired = run(&r, path: path)
        #expect(fired == [.fired], "rejected: \(r.lastRejection)")

        // Slant both legs 25 degrees off their axes; the turn stays near 90°.
        func slant(_ points: [TouchPoint]) -> [TouchPoint] {
            points.map { p in
                let dx = Double(p.x - 0.35), dy = Double(p.y - 0.75)
                let a = 25 * Double.pi / 180
                return TouchPoint(
                    id: p.id,
                    x: Float(0.35 + dx * cos(a) - dy * sin(a)),
                    y: Float(0.75 + dx * sin(a) + dy * cos(a))
                )
            }
        }
        #expect(run(&r, path: slant(lPath(.rightDown, leg1: 0.13, leg2: 0.13))) == [.fired])
    }

    @Test func semicirclesDoNotFire() {
        var r = CornerRecognizer()
        func arc(from start: Double, sweep: Double) -> [TouchPoint] {
            (0...40).map { step in
                let angle = start + sweep * Double(step) / 40
                return TouchPoint(id: 1, x: Float(0.5 + 0.13 * cos(angle)), y: Float(0.5 + 0.13 * sin(angle)))
            }
        }
        for start in stride(from: 0.0, to: 2 * Double.pi, by: Double.pi / 4) {
            #expect(run(&r, path: arc(from: start, sweep: Double.pi)) == [], "half loop at \(start) is not an L")
            #expect(run(&r, path: arc(from: start, sweep: -Double.pi)) == [], "reverse half loop at \(start) is not an L")
        }
    }

    @Test func gentleCurveAndJitteryStraightSwipeDoNotFire() {
        var r = CornerRecognizer()
        func draw(_ points: [(Float, Float)]) -> [CornerRecognizer.Event] {
            run(&r, path: points.enumerated().map { _, p in TouchPoint(id: 1, x: p.0, y: p.1) })
        }
        // A casual pointer sweep (70° arc) should not be mistaken for an L.
        let gentle = (0...30).map { step -> (Float, Float) in
            let angle = -0.6 + Double(step) / 30 * 70 * Double.pi / 180
            return (0.5 + 0.25 * Float(cos(angle)), 0.5 + 0.25 * Float(sin(angle)))
        }
        #expect(draw(gentle) == [], "a gentle curve is not a corner")

        // A shaky straight swipe is still one straight leg.
        let shaky = (0...30).map { step -> (Float, Float) in
            let t = Float(step) / 30
            return (0.25 + 0.45 * t, 0.6 + 0.012 * sin(t * 18 * Float.pi))
        }
        #expect(draw(shaky) == [], "a jittery straight swipe is not a corner")
    }

    @Test func shallowDiagonalStrokesNeverFire() {
        var r = CornerRecognizer()
        func twoLeg(_ angle1: Double, _ angle2: Double, length: Float = 0.13) -> [TouchPoint] {
            let a1 = angle1 * Double.pi / 180
            let a2 = angle2 * Double.pi / 180
            var raw: [(Float, Float)] = [(0.50, 0.72)]
            for i in 1...16 {
                let t = Float(i) / 16 * length
                raw.append((0.50 + Float(cos(a1)) * t, 0.72 + Float(sin(a1)) * t))
            }
            let corner = raw[raw.count - 1]
            for i in 1...16 {
                let t = Float(i) / 16 * length
                raw.append((corner.0 + Float(cos(a2)) * t, corner.1 + Float(sin(a2)) * t))
            }
            return raw.enumerated().map { _, p in TouchPoint(id: 1, x: p.0, y: p.1) }
        }
        // Shallow bends (44°, 53°, 59°) look like diagonal pointer travel, not an L.
        #expect(run(&r, path: twoLeg(-63, -10)) == [])
        #expect(run(&r, path: twoLeg(-74.5, -15.5)) == [])
        #expect(run(&r, path: twoLeg(-23, -67)) == [])
        // A genuine, slightly slanted right-then-down L still fires.
        #expect(run(&r, path: twoLeg(-6, -84)) == [.fired])
    }

    @Test func rejectionReasonIsRecorded() {
        var r = CornerRecognizer()
        let straight = (0...30).map { i in TouchPoint(id: 1, x: 0.3 + 0.01 * Float(i), y: 0.5) }
        #expect(run(&r, path: straight) == [])
        #expect(r.lastRejection.contains("legs"), "diagnostic should explain why it failed: \(r.lastRejection)")
        #expect(r.lastTraceSummary.contains("samples="))
    }
}
