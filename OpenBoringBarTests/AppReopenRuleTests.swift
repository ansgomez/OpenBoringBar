import XCTest

final class AppReopenRuleTests: XCTestCase {
    func testActiveAppWithVisibleWindowNeedsNoReopen() {
        XCTAssertFalse(AppReopenRule.shouldReopen(isActive: true, hasVisibleWindow: true, restoredMinimizedWindow: false))
    }

    func testActiveAppWithoutAnyWindowIsReopened() {
        // BusyCal after its main window was closed: it comes to the front, but
        // only a reopen (what a Dock click sends) shows its window again.
        XCTAssertTrue(AppReopenRule.shouldReopen(isActive: true, hasVisibleWindow: false, restoredMinimizedWindow: false))
    }

    func testRestoredMinimizedWindowNeedsNoReopen() {
        XCTAssertFalse(AppReopenRule.shouldReopen(isActive: true, hasVisibleWindow: false, restoredMinimizedWindow: true))
    }

    func testAppThatDidNotComeForwardIsReopened() {
        XCTAssertTrue(AppReopenRule.shouldReopen(isActive: false, hasVisibleWindow: true, restoredMinimizedWindow: false))
    }
}
