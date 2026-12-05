import CoreGraphics
import Foundation

/// Turns AeroSpace state into the workspace overview's tiles.
enum WorkspaceOverviewBuilder {
    /// Tiles for screen `screenNumber` (1-based, like `AeroSpaceWorkspace.screenNumber`;
    /// a workspace without a screen counts as screen 1), in the bar's keyboard
    /// order (1-9, then 0, then the rest).
    /// A workspace is kept when it has windows or is the screen's visible one.
    /// Minimized windows follow the tiled ones on the workspace they were last
    /// seen on, or on the visible workspace when that is unknown.
    static func tiles(
        state: AeroSpaceState,
        minimized: [MinimizedWindow],
        lastKnownWorkspace: [CGWindowID: String],
        screenNumber: Int,
        screenNumberOf: (MinimizedWindow) -> Int = { _ in 1 }
    ) -> [OverviewTile] {
        let workspaces = WorkspaceGroupBuilder.keyboardOrder(
            state.workspaces.filter { ($0.screenNumber ?? 1) == screenNumber }
        )
        guard !workspaces.isEmpty else {
            return []
        }
        let names = Set(workspaces.map(\.name))
        let visible = workspaces.first(where: \.isVisible)?.name

        // AeroSpace lists a minimized window until its next read: show it once, as minimized.
        let minimizedIDs = Set(minimized.map(\.id))
        var windowsByWorkspace: [String: [OverviewWindow]] = [:]
        for window in state.windows where names.contains(window.workspace) && !minimizedIDs.contains(window.id) {
            windowsByWorkspace[window.workspace, default: []].append(
                OverviewWindow(
                    id: window.id,
                    processID: window.processID,
                    bundleIdentifier: window.bundleIdentifier,
                    appName: window.appName,
                    title: displayTitle(window.title, appName: window.appName),
                    isMinimized: false
                )
            )
        }
        for window in minimized {
            let workspace: String?
            if let known = lastKnownWorkspace[window.id] {
                workspace = known
            } else {
                // Unknown workspace: only the screen the window was on shows it.
                workspace = screenNumberOf(window) == screenNumber ? visible : nil
            }
            guard let workspace, names.contains(workspace) else {
                continue
            }
            windowsByWorkspace[workspace, default: []].append(
                OverviewWindow(
                    id: window.id,
                    processID: window.processID,
                    bundleIdentifier: window.bundleIdentifier,
                    appName: window.appName,
                    title: displayTitle(window.title, appName: window.appName),
                    isMinimized: true
                )
            )
        }

        return workspaces.compactMap { workspace in
            let windows = windowsByWorkspace[workspace.name] ?? []
            guard !windows.isEmpty || workspace.isVisible else {
                return nil
            }
            return OverviewTile(workspace: workspace.name, isVisible: workspace.isVisible, windows: windows)
        }
    }

    /// Workspace to focus before un-minimizing a window, so AeroSpace adds it
    /// there: where it was minimized from, else the tile it was shown on. Nil
    /// when that workspace is already focused or unknown.
    static func restoreWorkspace(lastKnown: String?, shownOn: String?, focused: String?) -> String? {
        guard let target = lastKnown ?? shownOn, target != focused else {
            return nil
        }
        return target
    }

    /// Size that fits `width` x `height` within `maxDimension` on both sides,
    /// keeping the aspect ratio. Never upscales and never returns 0.
    static func thumbnailSize(width: Int, height: Int, maxDimension: Int) -> (width: Int, height: Int) {
        let scale = min(1, Double(maxDimension) / Double(max(width, height, 1)))
        return (max(1, Int((Double(width) * scale).rounded())), max(1, Int((Double(height) * scale).rounded())))
    }

    /// Columns and rows that fit `count` items: columns = ceil(sqrt(count)).
    static func grid(count: Int) -> (columns: Int, rows: Int) {
        guard count > 0 else {
            return (0, 0)
        }
        let columns = Int(Double(count).squareRoot().rounded(.up))
        return (columns, (count + columns - 1) / columns)
    }

    private static func displayTitle(_ title: String, appName: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appName : trimmed
    }
}
