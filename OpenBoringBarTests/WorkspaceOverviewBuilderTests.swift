import CoreGraphics
import XCTest

final class WorkspaceOverviewBuilderTests: XCTestCase {
    private func workspace(_ name: String, screen: Int? = 1, visible: Bool = false) -> AeroSpaceWorkspace {
        AeroSpaceWorkspace(name: name, screenNumber: screen, isVisible: visible, isFocused: visible)
    }

    private func window(_ id: UInt32, on workspace: String, app: String = "App", title: String = "T") -> AeroSpaceWindow {
        AeroSpaceWindow(
            id: id, workspace: workspace, processID: 1, bundleIdentifier: nil,
            appName: app, layout: "h_tiles", title: title
        )
    }

    private func minimized(_ id: UInt32) -> MinimizedWindow {
        MinimizedWindow(id: id, processID: 2, appName: "Min", title: "M", frame: .zero)
    }

    func testKeepsWorkspacesWithWindowsAndTheVisibleOneInOrder() {
        let state = AeroSpaceState(
            workspaces: [workspace("1", visible: true), workspace("2"), workspace("3"), workspace("5")],
            windows: [window(10, on: "2"), window(11, on: "5")]
        )
        let tiles = WorkspaceOverviewBuilder.tiles(state: state, minimized: [], lastKnownWorkspace: [:], screenNumber: 1)
        XCTAssertEqual(tiles.map(\.workspace), ["1", "2", "5"])
        XCTAssertTrue(tiles[0].isVisible)
        XCTAssertTrue(tiles[0].windows.isEmpty, "the visible workspace stays even without windows")
    }

    func testOnlyThisScreensWorkspaces() {
        let state = AeroSpaceState(
            workspaces: [workspace("1", screen: 1, visible: true), workspace("2", screen: 2, visible: true)],
            windows: [window(10, on: "2")]
        )
        let tiles = WorkspaceOverviewBuilder.tiles(state: state, minimized: [], lastKnownWorkspace: [:], screenNumber: 2)
        XCTAssertEqual(tiles.map(\.workspace), ["2"])
    }

    func testWorkspaceWithoutScreenCountsAsScreenOne() {
        let state = AeroSpaceState(workspaces: [workspace("4", screen: nil)], windows: [window(10, on: "4")])
        XCTAssertEqual(
            WorkspaceOverviewBuilder.tiles(state: state, minimized: [], lastKnownWorkspace: [:], screenNumber: 1).map(\.workspace),
            ["4"]
        )
    }

    func testMinimizedWindowGoesToLastKnownWorkspaceAfterTiledOnes() {
        let state = AeroSpaceState(
            workspaces: [workspace("1", visible: true), workspace("3"), workspace("4")],
            windows: [window(10, on: "3")]
        )
        let tiles = WorkspaceOverviewBuilder.tiles(
            state: state, minimized: [minimized(11), minimized(12)],
            lastKnownWorkspace: [11: "3", 12: "4"], screenNumber: 1
        )
        XCTAssertEqual(tiles.map(\.workspace), ["1", "3", "4"])
        XCTAssertEqual(tiles[1].windows.map(\.id), [10, 11])
        XCTAssertEqual(tiles[1].windows.last?.isMinimized, true)
        XCTAssertEqual(tiles[1].windows.first?.isMinimized, false)
        XCTAssertEqual(tiles[2].windows.map(\.id), [12])
    }

    func testMinimizedWithoutKnownWorkspaceJoinsVisibleTile() {
        let state = AeroSpaceState(workspaces: [workspace("1"), workspace("2", visible: true)], windows: [window(10, on: "1")])
        let tiles = WorkspaceOverviewBuilder.tiles(state: state, minimized: [minimized(11)], lastKnownWorkspace: [:], screenNumber: 1)
        XCTAssertEqual(tiles.map(\.workspace), ["1", "2"])
        XCTAssertEqual(tiles[1].windows.map(\.id), [11])
    }

    func testEmptyTitleFallsBackToAppName() {
        let state = AeroSpaceState(workspaces: [workspace("1", visible: true)], windows: [window(10, on: "1", app: "Arc", title: "")])
        let tiles = WorkspaceOverviewBuilder.tiles(state: state, minimized: [], lastKnownWorkspace: [:], screenNumber: 1)
        XCTAssertEqual(tiles.first?.windows.first?.title, "Arc")
    }

    func testEmptyStateGivesNoTiles() {
        XCTAssertTrue(
            WorkspaceOverviewBuilder.tiles(state: .empty, minimized: [minimized(1)], lastKnownWorkspace: [:], screenNumber: 1).isEmpty
        )
    }

    func testGrid() {
        let expected: [(Int, Int, Int)] = [(0, 0, 0), (1, 1, 1), (2, 2, 1), (3, 2, 2), (5, 3, 2), (9, 3, 3), (10, 4, 3)]
        for (count, columns, rows) in expected {
            let grid = WorkspaceOverviewBuilder.grid(count: count)
            XCTAssertEqual(grid.columns, columns, "columns for \(count)")
            XCTAssertEqual(grid.rows, rows, "rows for \(count)")
        }
    }

    func testMinimizedWindowStillListedByAeroSpaceAppearsOnceAsMinimized() {
        let state = AeroSpaceState(workspaces: [workspace("3", visible: true)], windows: [window(10, on: "3"), window(11, on: "3")])
        let tiles = WorkspaceOverviewBuilder.tiles(
            state: state, minimized: [minimized(11)], lastKnownWorkspace: [10: "3", 11: "3"], screenNumber: 1
        )
        XCTAssertEqual(tiles.first?.windows.map(\.id), [10, 11])
        XCTAssertEqual(tiles.first?.windows.map(\.isMinimized), [false, true])
    }

    func testMinimizedWithoutKnownWorkspaceOnlyJoinsItsOwnScreen() {
        let state = AeroSpaceState(
            workspaces: [workspace("1", screen: 1, visible: true), workspace("2", screen: 2, visible: true)],
            windows: []
        )
        let onScreenTwo: (MinimizedWindow) -> Int = { _ in 2 }
        let first = WorkspaceOverviewBuilder.tiles(
            state: state, minimized: [minimized(11)], lastKnownWorkspace: [:], screenNumber: 1, screenNumberOf: onScreenTwo
        )
        let second = WorkspaceOverviewBuilder.tiles(
            state: state, minimized: [minimized(11)], lastKnownWorkspace: [:], screenNumber: 2, screenNumberOf: onScreenTwo
        )
        XCTAssertEqual(first.first?.windows.map(\.id), [])
        XCTAssertEqual(second.first?.windows.map(\.id), [11])
    }

    func testWorkspacesFollowTheKeyboardNumberRowLikeTheBar() {
        let state = AeroSpaceState(
            workspaces: [workspace("0"), workspace("1", visible: true), workspace("2")],
            windows: [window(10, on: "0"), window(11, on: "2")]
        )
        let tiles = WorkspaceOverviewBuilder.tiles(state: state, minimized: [], lastKnownWorkspace: [:], screenNumber: 1)
        XCTAssertEqual(tiles.map(\.workspace), ["1", "2", "0"])
    }

    func testRestoreUsesLastKnownWorkspaceOverTheTileItWasShownOn() {
        XCTAssertEqual(WorkspaceOverviewBuilder.restoreWorkspace(lastKnown: "3", shownOn: "5", focused: "1"), "3")
    }

    func testRestoreWithoutHistoryUsesTheTileItWasShownOn() {
        XCTAssertEqual(WorkspaceOverviewBuilder.restoreWorkspace(lastKnown: nil, shownOn: "5", focused: "1"), "5")
    }

    func testRestoreNeedsNoSwitchWhenTargetIsFocusedOrUnknown() {
        XCTAssertNil(WorkspaceOverviewBuilder.restoreWorkspace(lastKnown: "1", shownOn: "5", focused: "1"))
        XCTAssertNil(WorkspaceOverviewBuilder.restoreWorkspace(lastKnown: nil, shownOn: nil, focused: "1"))
    }

    func testThumbnailSizeKeepsAspectWithinLimit() {
        let wide = WorkspaceOverviewBuilder.thumbnailSize(width: 2560, height: 1440, maxDimension: 960)
        XCTAssertEqual(wide.width, 960)
        XCTAssertEqual(wide.height, 540)
        let tall = WorkspaceOverviewBuilder.thumbnailSize(width: 1000, height: 2000, maxDimension: 960)
        XCTAssertEqual(tall.width, 480)
        XCTAssertEqual(tall.height, 960)
    }

    func testThumbnailSizeLeavesSmallImagesAlone() {
        let small = WorkspaceOverviewBuilder.thumbnailSize(width: 400, height: 300, maxDimension: 960)
        XCTAssertEqual(small.width, 400)
        XCTAssertEqual(small.height, 300)
        let sliver = WorkspaceOverviewBuilder.thumbnailSize(width: 5000, height: 2, maxDimension: 960)
        XCTAssertEqual(sliver.height, 1, "never rounds to zero")
    }
}
