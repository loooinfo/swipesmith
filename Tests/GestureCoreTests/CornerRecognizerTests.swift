import Foundation
import Testing
@testable import GestureCore

@Suite struct CornerRecognizerTests {
    /// Builds a single-finger L-shaped stroke with straight legs and an optional rounded corner.
    private func cornerPath(
        corner: CornerRecognizer.Corner,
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

        switch corner {
        case .downRight:
            let start = (originX, originY)
            let end = (originX + leg2, originY - leg1)
            if f <= 0 {
                appendLine(from: start, to: (originX, originY - leg1))
                appendLine(from: (originX, originY - leg1), to: end)
            } else {
                let a = (originX, originY - leg1 + f)
                let control = (originX, originY - leg1)
                let b = (originX + f, originY - leg1)
                appendLine(from: start, to: a)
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
        case .rightDown:
            let start = (originX, originY)
            let end = (originX + leg1, originY - leg2)
            if f <= 0 {
                appendLine(from: start, to: (originX + leg1, originY))
                appendLine(from: (originX + leg1, originY), to: end)
            } else {
                let a = (originX + leg1 - f, originY)
                let control = (originX + leg1, originY)
                let b = (originX + leg1, originY - f)
                appendLine(from: start, to: a)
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

    private func run(
        _ recognizer: inout CornerRecognizer,
        path: [TouchPoint],
        duration: Double = 0.45,
        mouseDown: Bool = false
    ) -> [CornerRecognizer.Corner] {
        var fired: [CornerRecognizer.Corner] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let time = duration * Double(index) / Double(n)
            if case .fired(let corner) = recognizer.feed([point], time: time, mouseDown: mouseDown) {
                fired.append(corner)
            }
        }
        if case .fired(let corner) = recognizer.feed([], time: duration + 0.02) {
            fired.append(corner)
        }
        return fired
    }

    @Test func downThenRightFiresOnLift() {
        var r = CornerRecognizer()
        let fired = run(&r, path: cornerPath(corner: .downRight))
        #expect(fired == [.downRight])
        #expect(abs(r.lastTurnDegrees - 90) < 3, "a crisp corner is ~90°")
    }

    @Test func rightThenDownFiresOnLift() {
        var r = CornerRecognizer()
        let fired = run(&r, path: cornerPath(corner: .rightDown))
        #expect(fired == [.rightDown])
        #expect(abs(r.lastTurnDegrees - 90) < 3)
    }

    @Test func roundedCornerStillFires() {
        var r = CornerRecognizer()
        let downRight = run(&r, path: cornerPath(corner: .downRight, fillet: 0.05))
        let rightDown = run(&r, path: cornerPath(corner: .rightDown, fillet: 0.05))
        #expect(downRight == [.downRight], "a hand-drawn corner has some rounding")
        #expect(rightDown == [.rightDown])
    }

    @Test func straightLinesAndDiagonalDoNotFire() {
        var r = CornerRecognizer()
        func runPath(_ points: [(Float, Float)]) -> [CornerRecognizer.Corner] {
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
        // Down then left (mirror of the close gesture).
        let downLeft = cornerPath(corner: .downRight).map { TouchPoint(id: 1, x: 1 - $0.x, y: $0.y) }
        #expect(run(&r, path: downLeft) == [])
        // Right then up.
        let rightUp = cornerPath(corner: .rightDown).map { TouchPoint(id: 1, x: $0.x, y: 1 - $0.y) }
        #expect(run(&r, path: rightUp) == [])
        // Up then right.
        let upRight = cornerPath(corner: .downRight).map { TouchPoint(id: 1, x: $0.x, y: 1 - $0.y) }
        #expect(run(&r, path: upRight) == [])
        // Left then down.
        let leftDown = cornerPath(corner: .rightDown).map { TouchPoint(id: 1, x: 1 - $0.x, y: $0.y) }
        #expect(run(&r, path: leftDown) == [])
    }

    @Test func shortLegDoesNotFire() {
        var r = CornerRecognizer()
        #expect(run(&r, path: cornerPath(corner: .downRight, leg1: 0.04, leg2: 0.16)) == [], "first leg too short")
        #expect(run(&r, path: cornerPath(corner: .downRight, leg1: 0.16, leg2: 0.04)) == [], "second leg too short")
        #expect(run(&r, path: cornerPath(corner: .rightDown, leg1: 0.06, leg2: 0.06)) == [], "both too short")
        #expect(run(&r, path: cornerPath(corner: .downRight, leg1: 0.10, leg2: 0.10)) == [.downRight], "small but usable")
    }

    @Test func fullCircleAndZigzagDoNotFire() {
        var r = CornerRecognizer()
        func draw(_ points: [(Float, Float)]) -> [CornerRecognizer.Corner] {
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
        let path = cornerPath(corner: .downRight)
        #expect(run(&r, path: path, duration: 0.08) == [], "too fast")
        #expect(run(&r, path: path, duration: 2.2) == [], "too slow")
        #expect(run(&r, path: path, duration: 0.5) == [.downRight])
    }

    @Test func mouseDownBlocksGesture() {
        var r = CornerRecognizer()
        let path = cornerPath(corner: .downRight)
        #expect(run(&r, path: path, mouseDown: true) == [], "click-drag is not a gesture")
        #expect(run(&r, path: path, mouseDown: false) == [.downRight])
    }

    @Test func secondFingerMidwayBlocksUntilLift() {
        var r = CornerRecognizer()
        let path = cornerPath(corner: .downRight)
        var fired: [CornerRecognizer.Corner] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let time = 0.45 * Double(index) / Double(n)
            var frame = [point]
            if index == path.count / 2 {
                frame.append(TouchPoint(id: 2, x: 0.2, y: 0.2))
            }
            if case .fired(let corner) = r.feed(frame, time: time) { fired.append(corner) }
        }
        if case .fired(let corner) = r.feed([], time: 0.5) { fired.append(corner) }
        #expect(fired == [])
        #expect(run(&r, path: cornerPath(corner: .downRight)) == [.downRight], "next stroke works again")
    }

    @Test func fingerIDChangeCancels() {
        var r = CornerRecognizer()
        let path = cornerPath(corner: .rightDown)
        var fired: [CornerRecognizer.Corner] = []
        let n = max(path.count - 1, 1)
        for (index, point) in path.enumerated() {
            let switched = TouchPoint(id: index < path.count / 2 ? 1 : 2, x: point.x, y: point.y)
            if case .fired(let corner) = r.feed([switched], time: 0.45 * Double(index) / Double(n)) {
                fired.append(corner)
            }
        }
        if case .fired(let corner) = r.feed([], time: 0.5) { fired.append(corner) }
        #expect(fired == [])
        #expect(run(&r, path: cornerPath(corner: .rightDown)) == [.rightDown])
    }

    @Test func jitteryHandDrawnCornerStillFires() {
        var r = CornerRecognizer()
        let downRight = run(&r, path: cornerPath(corner: .downRight, fillet: 0.04, jitter: 0.006))
        let rightDown = run(&r, path: cornerPath(corner: .rightDown, fillet: 0.04, jitter: 0.006))
        #expect(downRight == [.downRight], "a slightly shaky corner is still a corner")
        #expect(rightDown == [.rightDown])
    }
}
