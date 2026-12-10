import AppKit
import SwiftUI

/// One group per AeroSpace workspace, in the bar's single row. A group shows
/// an icon per window; with `expandsVisibleWorkspace`, the workspace on screen
/// shows `pills` (the window pills) instead. Drag an icon or pill onto another
/// group (or "+") to move the window. Minimized windows have their own "–"
/// group after the workspaces: click an icon to restore the window onto the
/// workspace on screen, drop a window on the group to minimize it. The
/// caller provides the scroll view.
struct WorkspaceRowView<Pills: View>: View {
    let groups: [WorkspaceGroup]
    let minimizedWindows: [MinimizedWindow]
    let emptyWorkspaceTarget: String?
    let expandsVisibleWorkspace: Bool
    let onSwitchWorkspace: (String) -> Void
    let onFocusWindow: (CGWindowID) -> Void
    let onMoveWindow: (CGWindowID, String) -> Void
    let onRestoreMinimizedWindow: (MinimizedWindow) -> Void
    let onMinimizeWindow: (CGWindowID) -> Void
    @ViewBuilder let pills: () -> Pills

    var body: some View {
        HStack(spacing: BarLayoutConstants.workspaceGroupSpacing) {
            ForEach(groups) { group in
                WorkspaceGroupView(
                    group: group,
                    isExpanded: expandsVisibleWorkspace && group.isVisible,
                    onSwitchWorkspace: onSwitchWorkspace,
                    onFocusWindow: onFocusWindow,
                    onMoveWindow: onMoveWindow,
                    pills: pills
                )
            }

            if !minimizedWindows.isEmpty {
                WorkspaceMinimizedGroupView(
                    windows: minimizedWindows,
                    onRestore: onRestoreMinimizedWindow,
                    onMinimizeWindow: onMinimizeWindow
                )
            }

            if let emptyWorkspaceTarget {
                WorkspaceEmptyTargetView(
                    workspace: emptyWorkspaceTarget,
                    onMoveWindow: onMoveWindow
                )
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// The "–" group: one dimmed icon per minimized window of the display.
private struct WorkspaceMinimizedGroupView: View {
    let windows: [MinimizedWindow]
    let onRestore: (MinimizedWindow) -> Void
    let onMinimizeWindow: (CGWindowID) -> Void

    @State private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 3) {
            Text("–")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.primary.opacity(0.6))
                .frame(minWidth: 12)
                .padding(.trailing, 2)

            ForEach(windows) { window in
                WindowIconView(
                    bundleIdentifier: window.bundleIdentifier
                        ?? NSRunningApplication(processIdentifier: window.processID)?.bundleIdentifier,
                    title: window.title
                )
                .opacity(0.6)
                .contentShape(Rectangle())
                .onTapGesture { onRestore(window) }
                .help(
                    (window.title.isEmpty ? window.appName : "\(window.appName) — \(window.title)")
                        + " (minimized; click to restore here)"
                )
            }
        }
        .padding(.horizontal, 7)
        .frame(height: BarLayoutConstants.workspaceGroupHeight)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isDropTargeted ? Color.accentColor.opacity(0.25) : Color.white.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.accentColor, lineWidth: isDropTargeted ? 1.5 : 0)
        )
        .frame(maxHeight: .infinity)
        .dropDestination(for: String.self) { items, _ in
            guard let windowID = WorkspaceDragPayload.windowID(from: items),
                  !windows.contains(where: { $0.id == windowID }) else {
                return false
            }
            onMinimizeWindow(windowID)
            return true
        } isTargeted: { isDropTargeted = $0 }
        .help("Minimized windows. Drop a window here to minimize it.")
    }
}

/// Marks a workspace whose windows AeroSpace tiles (`workspace-tiling`):
/// a grid glyph before the name and the name in bold teal. Unknown (old
/// AeroSpace) and tiling off draw nothing. Teal, so it does not read as
/// focus (accent) in either appearance.
private let workspaceTilingColor = Color(nsColor: .systemTeal)

/// Outlines the whole focused workspace box, so it stands out from the
/// other visible ones.
private let workspaceFocusColor = Color.accentColor

/// Drag payload: the window ID as text.
enum WorkspaceDragPayload {
    static func windowID(from items: [String]) -> CGWindowID? {
        items.lazy.compactMap { CGWindowID($0) }.first
    }
}

private struct WorkspaceGroupView<Pills: View>: View {
    let group: WorkspaceGroup
    /// Show the window pills instead of icons (the workspace on screen).
    let isExpanded: Bool
    let onSwitchWorkspace: (String) -> Void
    let onFocusWindow: (CGWindowID) -> Void
    let onMoveWindow: (CGWindowID, String) -> Void
    @ViewBuilder let pills: () -> Pills

    @State private var isDropTargeted = false

    var body: some View {
        HStack(spacing: isExpanded ? 5 : 3) {
            if isTiling {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(workspaceTilingColor)
                    .frame(width: BarLayoutConstants.workspaceTilingGlyphWidth)
                    .padding(.trailing, -1)
            }
            Text(group.name)
                .font(.system(size: 12, weight: isTiling ? .bold : .semibold, design: .monospaced))
                .foregroundStyle(nameColor)
                .frame(minWidth: 12)
                .padding(.trailing, 2)

            if isExpanded {
                pills()
            } else {
                ForEach(group.windows) { window in
                    WorkspaceWindowIcon(window: window, onFocus: onFocusWindow)
                }
            }
        }
        .padding(.leading, 7)
        .padding(.trailing, isExpanded ? 4 : 7)
        .frame(
            height: isExpanded
                ? BarLayoutConstants.workspaceExpandedGroupHeight
                : BarLayoutConstants.workspaceGroupHeight
        )
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(backgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.accentColor, lineWidth: isDropTargeted ? 1.5 : 0)
        )
        .overlay {
            if group.isFocused && !isDropTargeted {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(workspaceFocusColor, lineWidth: 1.5)
            }
        }
        // The whole group is the click and drop target, over the full row
        // height: the name, the gaps and the padding all switch workspace.
        // Icons keep their own tap (focus that window), which wins over this.
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { onSwitchWorkspace(group.name) }
        .help(helpText)
        .dropDestination(for: String.self) { items, _ in
            guard let windowID = WorkspaceDragPayload.windowID(from: items),
                  !group.windows.contains(where: { $0.id == windowID }) else {
                return false
            }
            onMoveWindow(windowID, group.name)
            return true
        } isTargeted: { isDropTargeted = $0 }
    }

    private var isTiling: Bool { group.isTilingEnabled == true }

    private var helpText: String {
        switch group.isTilingEnabled {
        case true?: return "Go to workspace \(group.name) (tiling on)"
        case false?: return "Go to workspace \(group.name) (tiling off: windows float)"
        case nil: return "Go to workspace \(group.name)"
        }
    }

    /// Teal when tiling (matches the glyph), else accent for the focused
    /// workspace; empty workspaces are the dimmest.
    private var nameColor: Color {
        if isTiling {
            return workspaceTilingColor
        }
        if group.isFocused {
            return Color.accentColor
        }
        if group.isVisible {
            return Color.primary.opacity(0.9)
        }
        return Color.primary.opacity(group.windows.isEmpty ? 0.35 : 0.6)
    }

    private var backgroundColor: Color {
        if isDropTargeted {
            return Color.accentColor.opacity(0.25)
        }
        if isExpanded {
            // Fainter than a compact visible group, so the pills stand out.
            return Color.white.opacity(0.12)
        }
        if group.isVisible {
            return Color.white.opacity(0.22)
        }
        return Color.white.opacity(0.07)
    }
}

/// A window's icon: the zellij session's emoji for terminal windows (see
/// `TerminalSessionBadge`), so several terminals can be told apart;
/// otherwise the app icon.
private struct WindowIconView: View {
    let bundleIdentifier: String?
    let title: String

    var body: some View {
        if let badge = TerminalSessionBadge.badge(bundleIdentifier: bundleIdentifier, title: title) {
            Text(badge)
                .font(.system(size: BarLayoutConstants.workspaceIconSize * 0.85))
                .frame(
                    width: BarLayoutConstants.workspaceIconSize,
                    height: BarLayoutConstants.workspaceIconSize
                )
        } else {
            Image(nsImage: AppIconProvider.shared.icon(forBundleIdentifier: bundleIdentifier))
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(
                    width: BarLayoutConstants.workspaceIconSize,
                    height: BarLayoutConstants.workspaceIconSize
                )
        }
    }
}

private struct WorkspaceWindowIcon: View {
    let window: AeroSpaceWindow
    let onFocus: (CGWindowID) -> Void

    var body: some View {
        WindowIconView(bundleIdentifier: window.bundleIdentifier, title: window.title)
            .contentShape(Rectangle())
            .onTapGesture { onFocus(window.id) }
            .windowDragSource(
                windowID: window.id,
                previewIcon: AppIconProvider.shared.icon(forBundleIdentifier: window.bundleIdentifier)
            )
            .help(window.title.isEmpty ? window.appName : "\(window.appName) — \(window.title)")
    }
}

private struct WorkspaceEmptyTargetView: View {
    let workspace: String
    let onMoveWindow: (CGWindowID, String) -> Void

    @State private var isDropTargeted = false

    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: BarLayoutConstants.workspaceGroupHeight, height: BarLayoutConstants.workspaceGroupHeight)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isDropTargeted ? Color.accentColor : Color.primary.opacity(0.3),
                        style: StrokeStyle(lineWidth: 1, dash: [3, 2])
                    )
            )
            .dropDestination(for: String.self) { items, _ in
                guard let windowID = WorkspaceDragPayload.windowID(from: items) else {
                    return false
                }
                onMoveWindow(windowID, workspace)
                return true
            } isTargeted: { isDropTargeted = $0 }
            .help("Drop a window here to move it to empty workspace \(workspace)")
    }
}
