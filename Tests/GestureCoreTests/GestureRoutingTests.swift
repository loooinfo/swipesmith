import Testing
@testable import GestureCore

@Suite struct GestureRoutingTests {
    @Test func rightDownCornerReloads() {
        #expect(GestureRouter.action(forCorner: GestureSettings()) == .reload)
    }

    @Test func perGestureTogglesAreHonoured() {
        var settings = GestureSettings()
        settings.closeUp3 = false
        #expect(GestureRouter.action(forSwipeUpFingers: 3, settings: settings) == nil)
        #expect(GestureRouter.action(forCorner: settings) == .reload)

        settings = GestureSettings()
        settings.reloadCorner = false
        #expect(GestureRouter.action(forCorner: settings) == nil)
        #expect(GestureRouter.action(forSwipeUpFingers: 3, settings: settings) == .close)

        settings = GestureSettings()
        settings.minimize3 = false
        settings.quit4 = false
        #expect(GestureRouter.action(forSwipeDownFingers: 3, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 4, settings: settings) == nil)
    }

    @Test func masterSwitchDisablesEverything() {
        var settings = GestureSettings()
        settings.enabled = false
        #expect(GestureRouter.action(forCorner: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 3, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 4, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeUpFingers: 3, settings: settings) == nil)
    }

    @Test func swipeFingerCountMapsToMinimizeCloseAndQuit() {
        let settings = GestureSettings()
        #expect(GestureRouter.action(forSwipeDownFingers: 3, settings: settings) == .minimizeWindow)
        #expect(GestureRouter.action(forSwipeDownFingers: 4, settings: settings) == .quitApplication)
        #expect(GestureRouter.action(forSwipeDownFingers: 2, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeDownFingers: 5, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeUpFingers: 3, settings: settings) == .close)
        #expect(GestureRouter.action(forSwipeUpFingers: 4, settings: settings) == nil)
        #expect(GestureRouter.action(forSwipeUpFingers: 2, settings: settings) == nil)
    }
}
