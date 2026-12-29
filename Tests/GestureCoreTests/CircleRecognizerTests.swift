import Foundation
import Testing
@testable import GestureCore

extension CircleRecognizer.Event {
    var isFired: Bool {
        if case .fired = self { return true }
        return false
    }
}

@Suite struct CircleRecognizerTests {
    /// Draws a circular (or slightly oval) arc around the trackpad centre and lifts the finger.
    @discardableResult
    private func drawCircle(
        _ recognizer: inout CircleRecognizer,
        radius: Float = 0.10,
        xScale: Float = 1,
        yScale: Float = 1,
        sweepDegrees: Double = 360,
        duration: Double = 0.45,
        steps: Int = 36,
        clockwise: Bool = true,
        mouseDown: Bool = false,
        jitter: Float = 0
    ) -> Int {
        var fired = 0
        let sign = clockwise ? -1.0 : 1.0
        let startAngle = 0.4
        let total = sweepDegrees * .pi / 180
        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let angle = startAngle + sign * total * t
            let wobble: Float = jitter == 0 ? 1 : 1 + jitter * Float(sin(Double(step) * 2.3))
            let r = radius * wobble
            let point = TouchPoint(
                id: 1,
                x: 0.5 + Float(cos(angle)) * r * xScale,
                y: 0.5 + Float(sin(angle)) * r * yScale
            )
            if recognizer.feed([point], time: duration * t, mouseDown: mouseDown).isFired { fired += 1 }
        }
        if recognizer.feed([], time: duration + 0.02).isFired { fired += 1 }
        return fired
    }

    @Test func fullCircleFiresOnceOnLift() {
        var r = CircleRecognizer()
        let clockwise = drawCircle(&r, clockwise: true)
        let counterClockwise = drawCircle(&r, clockwise: false)
        #expect(clockwise == 1)
        #expect(counterClockwise == 1, "either direction counts")
    }

    @Test func halfCircleFiresAndShorterArcDoesNot() {
        var r = CircleRecognizer()
        let half = drawCircle(&r, sweepDegrees: 180)
        let justOver = drawCircle(&r, sweepDegrees: 170)
        let threeQuarter = drawCircle(&r, sweepDegrees: 270)
        let short = drawCircle(&r, sweepDegrees: 140)
        let quarter = drawCircle(&r, sweepDegrees: 90)
        #expect(half == 1, "half a circle is enough")
        #expect(justOver == 1, "slightly more than half, with room for error")
        #expect(threeQuarter == 1)
        #expect(short == 0, "clearly less than half a circle (140°) does not fire")
        #expect(quarter == 0)
    }

    @Test func messyHalfCircleStillFires() {
        var r = CircleRecognizer()
        // Hand-drawn half loop: 1.4:1 oval, 20% radius wobble, 190° of travel.
        let roughHalf = drawCircle(&r, xScale: 1.15, yScale: 0.82, sweepDegrees: 190, jitter: 0.20)
        let roughCounter = drawCircle(&r, xScale: 0.9, yScale: 1.12, sweepDegrees: 210, clockwise: false, jitter: 0.20)
        #expect(roughHalf == 1, "an imperfect half loop should count")
        #expect(roughCounter == 1, "counter-clockwise too")
    }

    @Test func radiusBounds() {
        var r = CircleRecognizer()
        let tiny = drawCircle(&r, radius: 0.02)
        let huge = drawCircle(&r, radius: 0.32)
        let small = drawCircle(&r, radius: 0.05)
        let large = drawCircle(&r, radius: 0.22)
        #expect(tiny == 0, "too small")
        #expect(huge == 0, "too large")
        #expect(small == 1, "smallest accepted radius")
        #expect(large == 1, "largest accepted radius")
    }

    @Test func durationBounds() {
        var r = CircleRecognizer()
        let slow = drawCircle(&r, duration: 1.6)
        let fast = drawCircle(&r, duration: 0.08)
        let normal = drawCircle(&r, duration: 0.3)
        #expect(slow == 0, "too slow")
        #expect(fast == 0, "too fast")
        #expect(normal == 1)
    }

    @Test func slightlyWobblyCircleStillFires() {
        var r = CircleRecognizer()
        let wobble = drawCircle(&r, jitter: 0.12)
        let rough = drawCircle(&r, jitter: 0.35)
        let messy = drawCircle(&r, jitter: 0.75)
        #expect(wobble == 1)
        #expect(rough == 1, "a noticeably wobbly circle is still fine")
        #expect(messy == 0, "too irregular to be a circle")
    }

    @Test func straightLineAndZigzagDoNotFire() {
        var r = CircleRecognizer()
        var fired = 0
        for step in 0...30 {
            let t = Float(step) / 30
            let point = TouchPoint(id: 1, x: 0.1 + 0.8 * t, y: 0.5)
            if r.feed([point], time: Double(step) * 0.015).isFired { fired += 1 }
        }
        if r.feed([], time: 0.5).isFired { fired += 1 }
        #expect(fired == 0)

        // Back-and-forth sweep along an arc: moves a lot of angle but never in one direction.
        for step in 0...60 {
            let phase = Double(step) / 60
            let angle = 0.4 + 1.2 * sin(phase * 4 * .pi)
            let point = TouchPoint(id: 1, x: 0.5 + Float(cos(angle)) * 0.1, y: 0.5 + Float(sin(angle)) * 0.1)
            if r.feed([point], time: 0.45 * phase).isFired { fired += 1 }
        }
        if r.feed([], time: 0.5).isFired { fired += 1 }
        #expect(fired == 0)
    }

    @Test func twoFingerRotationNeverFires() {
        var r = CircleRecognizer()
        var fired = 0
        for step in 0...36 {
            let angle = Double(step) / 36 * 2 * .pi
            let a = TouchPoint(id: 1, x: 0.5 + Float(cos(angle)) * 0.1, y: 0.5 + Float(sin(angle)) * 0.1)
            let b = TouchPoint(id: 2, x: 0.5 + Float(cos(angle + .pi)) * 0.1, y: 0.5 + Float(sin(angle + .pi)) * 0.1)
            if r.feed([a, b], time: 0.45 * Double(step) / 36).isFired { fired += 1 }
        }
        if r.feed([], time: 0.5).isFired { fired += 1 }
        #expect(fired == 0)

        let single = drawCircle(&r)
        #expect(single == 1, "a one-finger circle straight afterwards works again")
    }

    @Test func mouseDownBlocksCircle() {
        var r = CircleRecognizer()
        let blocked = drawCircle(&r, mouseDown: true)
        let unblocked = drawCircle(&r, mouseDown: false)
        #expect(blocked == 0)
        #expect(unblocked == 1, "next unblocked circle fires")
    }

    @Test func secondFingerMidwayBlocksUntilLift() {
        var r = CircleRecognizer()
        var fired = 0
        let steps = 36
        for step in 0...steps {
            let angle = 0.4 + Double(step) / Double(steps) * 2 * .pi
            let a = TouchPoint(id: 1, x: 0.5 + Float(cos(angle)) * 0.1, y: 0.5 + Float(sin(angle)) * 0.1)
            var frame = [a]
            if step == 10 { frame.append(TouchPoint(id: 2, x: 0.2, y: 0.2)) }
            if r.feed(frame, time: 0.45 * Double(step) / Double(steps)).isFired { fired += 1 }
        }
        if r.feed([], time: 0.5).isFired { fired += 1 }
        #expect(fired == 0)
        let next = drawCircle(&r)
        #expect(next == 1)
    }

    @Test func fingerIDChangeCancels() {
        var r = CircleRecognizer()
        var fired = 0
        let steps = 36
        for step in 0...steps {
            let angle = 0.4 + Double(step) / Double(steps) * 2 * .pi
            let id: Int32 = step < 18 ? 1 : 2
            let point = TouchPoint(id: id, x: 0.5 + Float(cos(angle)) * 0.1, y: 0.5 + Float(sin(angle)) * 0.1)
            if r.feed([point], time: 0.45 * Double(step) / Double(steps)).isFired { fired += 1 }
        }
        if r.feed([], time: 0.5).isFired { fired += 1 }
        #expect(fired == 0)
        let next = drawCircle(&r)
        #expect(next == 1)
    }

    /// Collects the travel direction reported for one circular arc.
    private func drawDirection(_ recognizer: inout CircleRecognizer, clockwise: Bool, sweepDegrees: Double = 190) -> [CircleRecognizer.Direction] {
        var directions: [CircleRecognizer.Direction] = []
        let sign = clockwise ? -1.0 : 1.0
        let total = sweepDegrees * .pi / 180
        for step in 0...24 {
            let t = Double(step) / 24
            let angle = 0.4 + sign * total * t
            let point = TouchPoint(id: 1, x: 0.5 + Float(cos(angle)) * 0.12, y: 0.5 + Float(sin(angle)) * 0.12)
            if case .fired(let direction) = recognizer.feed([point], time: 0.4 * t) {
                directions.append(direction)
            }
        }
        if case .fired(let direction) = recognizer.feed([], time: 0.42) {
            directions.append(direction)
        }
        return directions
    }

    @Test func eventCarriesClockwiseAndCounterClockwiseDirection() {
        var r = CircleRecognizer()
        let ccw = drawDirection(&r, clockwise: false)
        #expect(ccw == [.counterClockwise])
        #expect(r.lastSweepDegrees > 160, "y-up coordinates make counter-clockwise sweeps positive")
        let cw = drawDirection(&r, clockwise: true)
        #expect(cw == [.clockwise])
        #expect(r.lastSweepDegrees < -160)
    }
}
