import Testing
@testable import GestureCore

@Suite struct GestureRoutingTests {
    @Test func downRightClosesAndRightDownReloads() {
        let settings = GestureSettings()
        #expect(GestureRouter.action(for: .downRight, settings: settings) == .close)
        #expect(GestureRouter.action(for: .rightDown, settings: settings) == .reload)
    }

    @Test func perGestureTogglesAreHonoured() {
        var settings = GestureSettings()
        settings.closeCorner = false
        #expect(GestureRouter.action(for: .downRight, settings: settings) == nil)
        #expect(GestureRouter.action(for: .rightDown, settings: settings) == .reload)

        settings = GestureSettings()
        settings.reloadCorner = false
        #expect(GestureRouter.action(for: .downRight, settings: settings) == .close)
        #expect(GestureRouter.action(for: .rightDown, settings: settings) == nil)

        settings = GestureSettings()
        settings.minimize3 = false
        settings.quit4 = false
        #expect(GestureRouter.action(forSwipeDownFingers: 3, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 4, settings: settings) == nil)
    }

    @Test func masterSwitchDisablesEverything() {
        var settings = GestureSettings()
        settings.enabled = false
        #expect(GestureRouter.action(for: .downRight, settings: settings) == nil)
        #expect(GestureRouter.action(for: .rightDown, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 3, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 4, settings: settings) == nil)
    }

    @Test func swipeFingerCountMapsToMinimizeAndQuit() {
        let settings = GestureSettings()
        #expect(GestureRouter.action(forSwipeDownFingers: 3, settings: settings) == .minimizeWindow)
        #expect(GestureRouter.action(forSwipeDownFingers: 4, settings: settings) == .quitApplication)
        #expect(GestureRouter.action(forSwipeDownFingers: 2, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 5, settings: settings) == nil)
    }
}
