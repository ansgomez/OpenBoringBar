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

    // Each CLI run used to leave both pipe read ends open; at 3 runs every
    // 2 s the bar ran out of file descriptors and every launch then failed
    // with "Bad file descriptor", emptying the workspace row.
    func testCliRunsDoNotLeakFileDescriptors() {
        for executable in ["/bin/echo", "/usr/bin/false", "/usr/bin/yes"] {
            let client = AeroSpaceClient(executableURL: URL(fileURLWithPath: executable))
            _ = client.fetchState(timeout: 0.05)
            let before = Self.openFileDescriptorCount()
            for _ in 0..<20 {
                _ = client.fetchState(timeout: 0.05)
            }
            XCTAssertLessThanOrEqual(
                Self.openFileDescriptorCount() - before, 2,
                "\(executable): file descriptors left open after 20 state reads"
            )
        }
    }

    private static func openFileDescriptorCount() -> Int {
        (0..<Int32(4096)).filter { fcntl($0, F_GETFD) != -1 }.count
    }
}
