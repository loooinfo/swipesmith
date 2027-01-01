import Testing
@testable import GestureCore

@Suite struct SwipeRecognizerTests {
    private func fingers(_ n: Int, y: Float, x: Float = 0.5) -> [TouchPoint] {
        (0..<n).map { TouchPoint(id: Int32($0), x: x + Float($0) * 0.08, y: y) }
    }

    @discardableResult
    private func swipe(
        _ recognizer: inout SwipeRecognizer,
        n: Int,
        from y0: Float,
        to y1: Float,
        dx: Float = 0,
        steps: Int = 20
    ) -> Int {
        var fired = 0
        for step in 0...steps {
            let t = Float(step) / Float(steps)
            let frame = fingers(n, y: y0 + (y1 - y0) * t, x: 0.3 + dx * t)
            if recognizer.feed(frame) == .fired { fired += 1 }
        }
        _ = recognizer.feed([])
        return fired
    }

    private func at(_ centiseconds: Int) -> Double { Double(centiseconds) / 100 }

    // MARK: - Three-finger swipes

    @Test func threeFingerDownFiresOnce() {
        var r = SwipeRecognizer(fingerCount: 3)
        let fired = swipe(&r, n: 3, from: 0.7, to: 0.3)
        #expect(fired == 1)
    }

    @Test func wrongDirectionAndShortMovesDoNotFire() {
        var r = SwipeRecognizer(fingerCount: 3)
        let up = swipe(&r, n: 3, from: 0.3, to: 0.7)
        #expect(up == 0, "swipe up")
        let short = swipe(&r, n: 3, from: 0.5, to: 0.42)
        #expect(short == 0, "too short")
        let horizontal = swipe(&r, n: 3, from: 0.6, to: 0.45, dx: 0.4)
        #expect(horizontal == 0, "mostly horizontal")
        let twoFinger = swipe(&r, n: 2, from: 0.7, to: 0.3)
        #expect(twoFinger == 0, "two-finger scroll")
        let fourFinger = swipe(&r, n: 4, from: 0.7, to: 0.3)
        #expect(fourFinger == 0, "four fingers are not a three-finger swipe")
    }

    @Test func widerGestureNeverBecomesNarrowerWhenFingersLift() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        for step in 0...10 {
            if r.feed(fingers(4, y: 0.8 - Float(step) * 0.02)) == .fired { fired += 1 }
        }
        for step in 0...20 {
            if r.feed(fingers(3, y: 0.6 - Float(step) * 0.02)) == .fired { fired += 1 }
        }
        _ = r.feed([])
        #expect(fired == 0)
    }

    @Test func oneFirePerGestureEvenIfFingerReadded() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        for step in 0...40 {
            if r.feed(fingers(3, y: 0.9 - Float(step) * 0.02)) == .fired { fired += 1 }
        }
        _ = r.feed(fingers(2, y: 0.1))
        for step in 0...20 {
            if r.feed(fingers(3, y: 0.7 - Float(step) * 0.02)) == .fired { fired += 1 }
        }
        _ = r.feed([])
        #expect(fired == 1)
        let again = swipe(&r, n: 3, from: 0.7, to: 0.3)
        #expect(again == 1, "next gesture works again")
    }

    @Test func flickeringContactStillFiresOnce() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        for step in 0...20 {
            let y = 0.7 - Float(step) * 0.02
            let frame = step % 4 == 2 ? fingers(2, y: y) : fingers(3, y: y)
            if r.feed(frame) == .fired { fired += 1 }
        }
        _ = r.feed([])
        #expect(fired == 1)
    }

    @Test func lostFingerEarlyStillFiresButSingleRemainingDoesNot() {
        var lost = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        _ = lost.feed(fingers(3, y: 0.7))
        for step in 1...20 {
            let frame = Array(fingers(3, y: 0.7 - Float(step) * 0.02).prefix(2))
            if lost.feed(frame) == .fired { fired += 1 }
        }
        _ = lost.feed([])
        #expect(fired == 1, "one lost finger is tolerated")

        var single = SwipeRecognizer(fingerCount: 3)
        fired = 0
        _ = single.feed(fingers(3, y: 0.7))
        for step in 1...20 {
            let frame = Array(fingers(3, y: 0.7 - Float(step) * 0.02).prefix(1))
            if single.feed(frame) == .fired { fired += 1 }
        }
        _ = single.feed([])
        #expect(fired == 0, "a single remaining finger is pointer movement")
    }

    @Test func sensitivityThresholds() {
        var high = SwipeRecognizer(fingerCount: 3, threshold: SwipeSensitivity.high.threshold)
        var medium = SwipeRecognizer(fingerCount: 3, threshold: SwipeSensitivity.medium.threshold)
        var low = SwipeRecognizer(fingerCount: 3, threshold: SwipeSensitivity.low.threshold)
        let a = swipe(&high, n: 3, from: 0.6, to: 0.5)
        let b = swipe(&medium, n: 3, from: 0.6, to: 0.5)
        let c = swipe(&medium, n: 3, from: 0.6, to: 0.45)
        let d = swipe(&low, n: 3, from: 0.6, to: 0.45)
        let e = swipe(&low, n: 3, from: 0.7, to: 0.45)
        #expect(a == 1)
        #expect(b == 0)
        #expect(c == 1)
        #expect(d == 0)
        #expect(e == 1)
    }

    // MARK: - Timed scenarios

    @Test func staggeredLandingWithinArmWindowFires() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        _ = r.feed(fingers(1, y: 0.7), time: at(0))
        _ = r.feed(fingers(2, y: 0.7), time: at(9))
        for s in 18...50 {
            if r.feed(fingers(3, y: 0.7 - Float(s - 18) * 0.02), time: at(s)) == .fired { fired += 1 }
        }
        _ = r.feed([], time: at(51))
        #expect(fired == 1)
    }

    @Test func lateThirdFingerIsIgnored() {
        var r = SwipeRecognizer(fingerCount: 3)
        _ = r.feed(fingers(1, y: 0.7), time: at(0))
        _ = r.feed(fingers(2, y: 0.7), time: at(10))
        let late = r.feed(fingers(3, y: 0.7), time: at(50))
        #expect(late == .late(delay: 0.5))
        var fired = 0
        for s in 51...80 {
            if r.feed(fingers(3, y: 0.7 - Float(s - 51) * 0.02), time: at(s)) == .fired { fired += 1 }
        }
        _ = r.feed([], time: at(81))
        #expect(fired == 0)
    }

    @Test func scrollWithBriefThirdContactDoesNotFire() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        for s in 0...60 {
            var frame = fingers(2, y: 0.9 - Float(s) * 0.01)
            if (40...42).contains(s) { frame.append(TouchPoint(id: 9, x: 0.8, y: 0.05)) }
            if r.feed(frame, time: at(s)) == .fired { fired += 1 }
        }
        _ = r.feed([], time: at(61))
        #expect(fired == 0)
    }

    @Test func restingThumbAndStillFingerDoNotFire() {
        var resting = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        let thumb = TouchPoint(id: 9, x: 0.8, y: 0.05)
        for s in 0...50 { _ = resting.feed([thumb], time: at(s)) }
        for s in 51...110 {
            let frame = fingers(2, y: 0.9 - Float(s - 51) * 0.01) + [thumb]
            if resting.feed(frame, time: at(s)) == .fired { fired += 1 }
        }
        _ = resting.feed([], time: at(111))
        #expect(fired == 0)

        var still = SwipeRecognizer(fingerCount: 3)
        fired = 0
        for s in 0...40 {
            let frame = fingers(2, y: 0.9 - Float(s) * 0.01) + [thumb]
            if still.feed(frame, time: at(s)) == .fired { fired += 1 }
        }
        _ = still.feed([], time: at(41))
        #expect(fired == 0)
    }

    @Test func dropoutFrameMidSwipeFiresOnlyOnce() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        for s in 0...40 {
            let event = s == 12
                ? r.feed([], contacts: 3, time: at(s))
                : r.feed(fingers(3, y: 0.9 - Float(s) * 0.02), contacts: 3, time: at(s))
            if event == .fired { fired += 1 }
        }
        _ = r.feed([], contacts: 0, time: at(41))
        #expect(fired == 1)
    }

    @Test func contactsLingerWithoutEmptyFrame() {
        var r = SwipeRecognizer(fingerCount: 3)
        var fired = 0
        for s in 0...20 {
            if r.feed(fingers(3, y: 0.9 - Float(s) * 0.02), contacts: 3, time: at(s)) == .fired { fired += 1 }
        }
        for s in 21...30 { _ = r.feed([], contacts: 1, time: at(s)) }
        for s in 100...120 {
            if r.feed(fingers(3, y: 0.9 - Float(s - 100) * 0.02), contacts: 3, time: at(s)) == .fired { fired += 1 }
        }
        _ = r.feed([], contacts: 0, time: at(121))
        #expect(fired == 2)
    }

    // MARK: - Four-finger swipes

    @Test func fourFingerDownFiresOnFourFingerRecognizer() {
        var r = SwipeRecognizer(fingerCount: 4)
        let fired = swipe(&r, n: 4, from: 0.75, to: 0.3)
        #expect(fired == 1)
    }

    @Test func fourFingerRecognizerIgnoresNarrowerGestures() {
        var r = SwipeRecognizer(fingerCount: 4)
        let three = swipe(&r, n: 3, from: 0.75, to: 0.3)
        #expect(three == 0)
        let up = swipe(&r, n: 4, from: 0.3, to: 0.75)
        #expect(up == 0)
        let short = swipe(&r, n: 4, from: 0.6, to: 0.53)
        #expect(short == 0)
        let horizontal = swipe(&r, n: 4, from: 0.6, to: 0.45, dx: 0.4)
        #expect(horizontal == 0, "mostly horizontal")
    }

    @Test func fourFingerFlickerStillFiresOnce() {
        var r = SwipeRecognizer(fingerCount: 4)
        var fired = 0
        for step in 0...24 {
            let y = 0.75 - Float(step) * 0.02
            let frame = step % 5 == 3 ? fingers(3, y: y) : fingers(4, y: y)
            if r.feed(frame) == .fired { fired += 1 }
        }
        _ = r.feed([])
        #expect(fired == 1)
    }

    @Test func fiveFingersDoNotFireFourFingerRecognizer() {
        var r = SwipeRecognizer(fingerCount: 4)
        var fired = 0
        for step in 0...20 {
            if r.feed(fingers(5, y: 0.8 - Float(step) * 0.02)) == .fired { fired += 1 }
        }
        _ = r.feed([])
        #expect(fired == 0)
    }

    // MARK: - Upward swipes (⌘W)

    @Test func threeFingerUpFiresOnce() {
        var r = SwipeRecognizer(fingerCount: 3, direction: .up)
        let fired = swipe(&r, n: 3, from: 0.3, to: 0.7)
        #expect(fired == 1)
    }

    @Test func upRecognizerIgnoresDownAndHorizontalSwipes() {
        var r = SwipeRecognizer(fingerCount: 3, direction: .up)
        #expect(swipe(&r, n: 3, from: 0.7, to: 0.3) == 0, "down is not up")
        #expect(swipe(&r, n: 3, from: 0.6, to: 0.45, dx: 0.4) == 0, "mostly horizontal")
        #expect(swipe(&r, n: 3, from: 0.4, to: 0.48) == 0, "too short")
        #expect(swipe(&r, n: 2, from: 0.3, to: 0.7) == 0, "two-finger scroll")
        #expect(swipe(&r, n: 4, from: 0.3, to: 0.7) == 0, "four fingers")
    }

    @Test func downAndUpRecognizersAreIndependent() {
        var down = SwipeRecognizer(fingerCount: 3, direction: .down)
        var up = SwipeRecognizer(fingerCount: 3, direction: .up)
        var downFired = 0
        var upFired = 0
        for step in 0...20 {
            let frame = fingers(3, y: 0.3 + Float(step) * 0.02)
            if down.feed(frame) == .fired { downFired += 1 }
            if up.feed(frame) == .fired { upFired += 1 }
        }
        _ = down.feed([])
        _ = up.feed([])
        #expect(upFired == 1)
        #expect(downFired == 0)
    }

    @Test func cancelStopsInProgressSwipe() {
        var r = SwipeRecognizer(fingerCount: 3, direction: .up)
        var fired = 0
        for step in 0...3 {
            if r.feed(fingers(3, y: 0.3 + Float(step) * 0.02)) == .fired { fired += 1 }
        }
        r.cancel()
        for step in 4...25 {
            if r.feed(fingers(3, y: 0.3 + Float(step) * 0.02)) == .fired { fired += 1 }
        }
        _ = r.feed([])
        #expect(fired == 0, "cancelled gesture must not fire later in the same touch; got \(fired)")
        #expect(swipe(&r, n: 3, from: 0.3, to: 0.7) == 1, "next gesture works again")
    }
}
