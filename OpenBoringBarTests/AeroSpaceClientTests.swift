import XCTest

final class AeroSpaceClientTests: XCTestCase {
    func testMoveWindowArgumentsMakeFocusFollowWindow() {
        XCTAssertEqual(
            AeroSpaceClient.moveWindowArguments(windowID: 42, workspace: "W"),
            ["move-node-to-workspace", "--focus-follows-window", "--window-id", "42", "W"]
        )
    }

    func testUsesNewWorkspaceFormatUnlessOldAeroSpaceWasSeenRecently() {
        let now = Date(timeIntervalSince1970: 1_000)
        XCTAssertEqual(
            AeroSpaceClient.workspaceFormat(legacyUntil: nil, now: now),
            AeroSpaceOutputParser.workspaceListFormat
        )
        XCTAssertEqual(
            AeroSpaceClient.workspaceFormat(legacyUntil: now.addingTimeInterval(1), now: now),
            AeroSpaceOutputParser.legacyWorkspaceListFormat
        )
        XCTAssertEqual(
            AeroSpaceClient.workspaceFormat(legacyUntil: now, now: now),
            AeroSpaceOutputParser.workspaceListFormat,
            "re-probes once the back-off ends, so a newer AeroSpace is picked up without relaunching the bar"
        )
    }
}
