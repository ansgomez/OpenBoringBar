import CoreGraphics
import XCTest

final class BarDisplayVisibilityTests: XCTestCase {
    func testEveryDisplayIncludesAllScreens() {
        XCTAssertTrue(BarDisplayVisibility.everyDisplay.includes(displayID: 1, mainDisplayID: 1))
        XCTAssertTrue(BarDisplayVisibility.everyDisplay.includes(displayID: 2, mainDisplayID: 1))
        XCTAssertTrue(BarDisplayVisibility.everyDisplay.includes(displayID: 2, mainDisplayID: nil))
    }

    func testMainDisplayOnlyIncludesJustThePrimaryScreen() {
        XCTAssertTrue(BarDisplayVisibility.mainDisplayOnly.includes(displayID: 1, mainDisplayID: 1))
        XCTAssertFalse(BarDisplayVisibility.mainDisplayOnly.includes(displayID: 2, mainDisplayID: 1))
    }

    func testMainDisplayOnlyFollowsPrimaryScreenChanges() {
        XCTAssertFalse(BarDisplayVisibility.mainDisplayOnly.includes(displayID: 1, mainDisplayID: 2))
        XCTAssertTrue(BarDisplayVisibility.mainDisplayOnly.includes(displayID: 2, mainDisplayID: 2))
    }

    func testMainDisplayOnlyWorksWithOneScreen() {
        XCTAssertTrue(BarDisplayVisibility.mainDisplayOnly.includes(displayID: 7, mainDisplayID: 7))
        XCTAssertFalse(BarDisplayVisibility.mainDisplayOnly.includes(displayID: 7, mainDisplayID: nil))
    }

    func testHiddenScreensAreIdentifiedBeforeAnyPanelExists() {
        XCTAssertEqual(
            BarDisplayVisibility.mainDisplayOnly.hiddenDisplayIDs([1, 2, 3], mainDisplayID: 2),
            [1, 3]
        )
        XCTAssertEqual(
            BarDisplayVisibility.everyDisplay.hiddenDisplayIDs([1, 2, 3], mainDisplayID: 2),
            []
        )
    }
}
