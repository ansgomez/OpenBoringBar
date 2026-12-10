import XCTest

final class TerminalSessionBadgeTests: XCTestCase {
    private let alacritty = "org.alacritty"

    func testSessionNameIsTheTitlePrefixBeforeThePipe() {
        XCTAssertEqual(
            TerminalSessionBadge.sessionName(bundleIdentifier: alacritty,
                                             title: "research | user@host:~/src"),
            "research"
        )
    }

    func testNoSessionWithoutPipeOrForOtherApps() {
        XCTAssertNil(TerminalSessionBadge.sessionName(bundleIdentifier: alacritty,
                                                      title: "user@host:~/src"))
        XCTAssertNil(TerminalSessionBadge.sessionName(bundleIdentifier: "com.apple.Safari",
                                                      title: "research | page"))
        XCTAssertNil(TerminalSessionBadge.sessionName(bundleIdentifier: nil,
                                                      title: "research | x"))
        XCTAssertNil(TerminalSessionBadge.sessionName(bundleIdentifier: alacritty,
                                                      title: " | x"))
    }

    func testKeywordEmojisForTheUsersSessions() {
        XCTAssertEqual(TerminalSessionBadge.emoji(forSession: "local-admin"), "🛠")
        XCTAssertEqual(TerminalSessionBadge.emoji(forSession: "research"), "🔬")
        XCTAssertEqual(TerminalSessionBadge.emoji(forSession: "teaching"), "🎓")
        XCTAssertEqual(TerminalSessionBadge.emoji(forSession: "email"), "✉️")
        XCTAssertEqual(TerminalSessionBadge.emoji(forSession: "Mail-Triage"), "✉️")
    }

    func testFallbackEmojiIsStableAndFromThePalette() {
        let first = TerminalSessionBadge.emoji(forSession: "zz-unmatched-session")
        XCTAssertEqual(first, TerminalSessionBadge.emoji(forSession: "zz-unmatched-session"))
        XCTAssertTrue(TerminalSessionBadge.fallbackPalette.contains(first))
        // FNV-1a pins the value across launches (Swift's hashValue is seeded).
        XCTAssertEqual(first, TerminalSessionBadge.fallbackPalette[
            Int(TerminalSessionBadge.fnv1a("zz-unmatched-session")
                % UInt64(TerminalSessionBadge.fallbackPalette.count))
        ])
    }

    func testDifferentUnmatchedSessionsUsuallyDiffer() {
        let names = ["alpha", "bravo", "charlie", "delta", "echo", "foxtrot"]
        let emojis = Set(names.map { TerminalSessionBadge.emoji(forSession: $0) })
        XCTAssertGreaterThanOrEqual(emojis.count, 4)
    }

    func testBadgeCombinesBoth() {
        XCTAssertEqual(TerminalSessionBadge.badge(bundleIdentifier: alacritty,
                                                  title: "teaching | ✳ Marp"), "🎓")
        XCTAssertNil(TerminalSessionBadge.badge(bundleIdentifier: alacritty, title: "plain"))
    }
}
