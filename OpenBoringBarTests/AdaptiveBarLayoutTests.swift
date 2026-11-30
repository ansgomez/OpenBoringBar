import CoreGraphics
import XCTest

final class AdaptiveBarLayoutTests: XCTestCase {
    func testEverythingStaysNormalWhenTheFullBarFits() {
        let content = Self.content()
        let required = AdaptiveBarLayout.requiredWidth(for: .normal, content: content)

        let result = AdaptiveBarLayout.resolve(barWidth: required, content: content)

        XCTAssertEqual(result.pinnedIconDensity, .normal)
        XCTAssertEqual(result.runningAppIconDensity, .normal)
        XCTAssertEqual(result.appPillDensity, .normal)
    }

    func testItUsesCompactBeforeStackedAsSpaceRunsOut() {
        let content = Self.content()
        let normal = AdaptiveBarLayout.requiredWidth(for: .normal, content: content)
        let compact = AdaptiveBarLayout.requiredWidth(for: .compact, content: content)
        let stacked = AdaptiveBarLayout.requiredWidth(for: .stacked, content: content)

        XCTAssertGreaterThan(normal, compact)
        XCTAssertGreaterThan(compact, stacked)

        let compactResult = AdaptiveBarLayout.resolve(
            barWidth: (normal + compact) / 2,
            content: content
        )
        XCTAssertEqual(compactResult.pinnedIconDensity, .compact)
        XCTAssertEqual(compactResult.appPillDensity, .compact)

        let stackedResult = AdaptiveBarLayout.resolve(barWidth: stacked, content: content)
        XCTAssertEqual(stackedResult.pinnedIconDensity, .stacked)
        XCTAssertEqual(stackedResult.runningAppIconDensity, .stacked)
        XCTAssertEqual(stackedResult.appPillDensity, .stacked)
    }

    func testNormalAndCompactDoNotFoldUnfocusedPills() {
        var focused = Self.content(pillCount: 4)
        focused.pills[0].isFrontmost = true
        var withoutFocus = focused
        withoutFocus.pills[0].isFrontmost = false

        XCTAssertEqual(
            AdaptiveBarLayout.requiredWidth(for: .normal, content: focused),
            AdaptiveBarLayout.requiredWidth(for: .normal, content: withoutFocus)
        )
        XCTAssertEqual(
            AdaptiveBarLayout.requiredWidth(for: .compact, content: focused),
            AdaptiveBarLayout.requiredWidth(for: .compact, content: withoutFocus)
        )
        XCTAssertGreaterThan(
            AdaptiveBarLayout.requiredWidth(for: .stacked, content: focused),
            AdaptiveBarLayout.requiredWidth(for: .stacked, content: withoutFocus)
        )
    }

    func testEachDisplayUsesItsOwnContentAndWidth() {
        let sparse = AdaptiveBarLayout.Content(
            showsWorkspaces: false,
            pillsFollowWorkspace: false
        )
        let crowded = Self.content(pillCount: 16, pinCount: 14)

        XCTAssertEqual(
            AdaptiveBarLayout.resolve(barWidth: 900, content: sparse).appPillDensity,
            .normal
        )
        XCTAssertEqual(
            AdaptiveBarLayout.resolve(barWidth: 900, content: crowded).appPillDensity,
            .stacked
        )
    }

    func testFoldersAndStatsReduceTheSpaceAvailableToAdaptiveContent() {
        let plain = AdaptiveBarLayout.Content(
            pinnedRunningStates: [false, false],
            pills: [AdaptiveBarLayout.Pill(name: "One")],
            showsWorkspaces: false,
            pillsFollowWorkspace: false
        )
        var decorated = plain
        decorated.folderContent = .icons(3)
        decorated.showsSystemStats = true
        let available = AdaptiveBarLayout.requiredWidth(for: .normal, content: plain)

        XCTAssertEqual(AdaptiveBarLayout.resolve(barWidth: available, content: plain).appPillDensity, .normal)
        XCTAssertNotEqual(AdaptiveBarLayout.resolve(barWidth: available, content: decorated).appPillDensity, .normal)
    }

    func testPinStripUsesItsWholeNaturalWidthWhenItFits() {
        let content = AdaptiveBarLayout.Content(
            pinnedRunningStates: [false, false, false, false],
            runningUnpinnedCount: 2,
            showsWorkspaces: false,
            pillsFollowWorkspace: false
        )

        let result = AdaptiveBarLayout.resolve(barWidth: 2_000, content: content)

        XCTAssertEqual(result.pinnedIconDensity, .normal)
        XCTAssertEqual(result.pinStripMaxWidth, 4 * 30 + 2 * 30 + 7)
    }

    func testStackedOverflowStillLimitsPinsForScrolling() {
        let content = Self.content(pillCount: 18, pinCount: 20)

        let result = AdaptiveBarLayout.resolve(barWidth: 300, content: content)

        XCTAssertEqual(result.pinnedIconDensity, .stacked)
        XCTAssertGreaterThan(result.pinStripMaxWidth, 0)
        XCTAssertLessThanOrEqual(result.pinStripMaxWidth, 120)
    }

    func testTilingMarkWidensItsWorkspaceGroup() {
        var plain = Self.content()
        var marked = plain
        marked.workspaces[1].isTilingEnabled = true
        plain.workspaces[1].isTilingEnabled = false
        let extra = AdaptiveBarLayout.requiredWidth(for: .normal, content: marked)
            - AdaptiveBarLayout.requiredWidth(for: .normal, content: plain)
        XCTAssertEqual(extra, AdaptiveBarLayout.workspaceTilingMarkWidth, accuracy: 0.5)
        XCTAssertNotEqual(plain, marked, "a toggle changes the content, so the bar measures again")
    }

    private static func content(pillCount: Int = 3, pinCount: Int = 4) -> AdaptiveBarLayout.Content {
        AdaptiveBarLayout.Content(
            pinnedRunningStates: Array(repeating: false, count: pinCount),
            runningUnpinnedCount: 2,
            pills: (0..<pillCount).map { index in
                AdaptiveBarLayout.Pill(name: "Window \(index) with a document title")
            },
            workspaces: [
                AdaptiveBarLayout.Workspace(name: "1", isVisible: true, windowCount: pillCount),
                AdaptiveBarLayout.Workspace(name: "2", windowCount: 2),
                AdaptiveBarLayout.Workspace(name: "3")
            ],
            minimizedWindowCount: 1,
            hasEmptyWorkspaceTarget: true
        )
    }
}
