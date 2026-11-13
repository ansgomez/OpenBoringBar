import XCTest

final class AeroSpaceClientTests: XCTestCase {
    func testMoveWindowArgumentsMakeFocusFollowWindow() {
        XCTAssertEqual(
            AeroSpaceClient.moveWindowArguments(windowID: 42, workspace: "W"),
            ["move-node-to-workspace", "--focus-follows-window", "--window-id", "42", "W"]
        )
    }
}
