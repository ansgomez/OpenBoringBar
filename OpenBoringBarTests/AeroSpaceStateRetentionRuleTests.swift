import XCTest

final class AeroSpaceStateRetentionRuleTests: XCTestCase {
    private func keeps(new: Bool, previous: Bool, running: Bool) -> Bool {
        AeroSpaceStateRetentionRule.keepsPreviousState(
            newStateIsEmpty: new,
            previousStateIsEmpty: previous,
            aeroSpaceIsRunning: running
        )
    }

    func testFailedReadsKeepTheRowForAsLongAsAeroSpaceRuns() {
        // AeroSpace always has at least one workspace, so an empty read while
        // it runs is a failed read (timeout, busy server), however long it lasts.
        XCTAssertTrue(keeps(new: true, previous: false, running: true))
    }

    func testRowClearsWhenAeroSpaceQuits() {
        XCTAssertFalse(keeps(new: true, previous: false, running: false))
    }

    func testGoodReadsAndAlreadyEmptyStateAreNeverHeldBack() {
        XCTAssertFalse(keeps(new: false, previous: false, running: true))
        XCTAssertFalse(keeps(new: true, previous: true, running: true))
    }

    func testBackgroundReadsGetMoreTimeThanReadsThatBlockTheBar() {
        XCTAssertGreaterThanOrEqual(AeroSpaceClient.backgroundReadTimeout, 2)
        XCTAssertLessThanOrEqual(AeroSpaceClient.interactiveTimeout, 0.5)
    }
}
