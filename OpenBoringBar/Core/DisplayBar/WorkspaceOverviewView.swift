import AppKit
import SwiftUI

/// Screenshots for the overview cards; filled in after the panels appear.
@MainActor
final class WorkspaceOverviewImages: ObservableObject {
    /// A window without an entry shows its app icon.
    @Published private(set) var images: [CGWindowID: CGImage] = [:]

    func set(_ image: CGImage?, for windowID: CGWindowID) {
        if let image {
            images[windowID] = image
        }
    }
}

/// One screen of the workspace overview: a grid of workspace tiles, each a
/// grid of window cards.
struct WorkspaceOverviewView: View {
    /// Tiles (nil while loading) and the desktop picture, drawn blurred and
    /// opaque so other windows don't show through (solid dark until loaded).
    @ObservedObject var model: WorkspaceOverviewScreenModel
    @ObservedObject var images: WorkspaceOverviewImages
    let onSelectWindow: (OverviewWindow, String) -> Void
    let onSelectWorkspace: (String) -> Void
    let onDismiss: () -> Void

    @ViewBuilder
    private var backdrop: some View {
        GeometryReader { proxy in
            ZStack {
                Color(white: 0.08)
                if let wallpaper = model.wallpaper {
                    Image(nsImage: wallpaper)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .blur(radius: 24, opaque: true)
                        .clipped()
                }
                Color.black.opacity(0.35)
            }
        }
    }

    var body: some View {
        ZStack {
            backdrop
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)

            if let tiles = model.tiles {
                tileGrid(tiles)
            }
        }
    }

    @ViewBuilder
    private func tileGrid(_ tiles: [OverviewTile]) -> some View {
        if tiles.isEmpty {
            Text("AeroSpace isn't responding")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
        } else {
            GeometryReader { proxy in
                let grid = WorkspaceOverviewBuilder.grid(count: tiles.count)
                let spacing: CGFloat = 24
                let width = (proxy.size.width - spacing * CGFloat(grid.columns - 1)) / CGFloat(grid.columns)
                let height = (proxy.size.height - spacing * CGFloat(grid.rows - 1)) / CGFloat(grid.rows)
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(width), spacing: spacing), count: grid.columns),
                    spacing: spacing
                ) {
                    ForEach(tiles) { tile in
                        WorkspaceOverviewTileView(
                            tile: tile,
                            images: images,
                            onSelectWindow: onSelectWindow,
                            onSelectWorkspace: onSelectWorkspace,
                            onDismiss: onDismiss
                        )
                        .frame(width: width, height: height)
                    }
                }
            }
            .padding(40)
        }
    }
}

private struct WorkspaceOverviewTileView: View {
    let tile: OverviewTile
    @ObservedObject var images: WorkspaceOverviewImages
    let onSelectWindow: (OverviewWindow, String) -> Void
    let onSelectWorkspace: (String) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { onSelectWorkspace(tile.workspace) } label: {
                Text(tile.workspace)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(tile.isVisible ? Color.accentColor : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if tile.windows.isEmpty {
                Text("No windows")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { proxy in
                    let grid = WorkspaceOverviewBuilder.grid(count: tile.windows.count)
                    let spacing: CGFloat = 12
                    let width = (proxy.size.width - spacing * CGFloat(grid.columns - 1)) / CGFloat(grid.columns)
                    let height = (proxy.size.height - spacing * CGFloat(grid.rows - 1)) / CGFloat(grid.rows)
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(width), spacing: spacing), count: grid.columns),
                        spacing: spacing
                    ) {
                        ForEach(tile.windows) { window in
                            WorkspaceOverviewCardView(window: window, image: images.images[window.id]) {
                                onSelectWindow(window, tile.workspace)
                            }
                            .frame(width: width, height: height)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(tile.isVisible ? Color.accentColor : Color.white.opacity(0.2), lineWidth: tile.isVisible ? 2 : 1)
                )
        )
        // Empty space inside a tile closes too; cards and the header are buttons.
        .contentShape(Rectangle())
        .onTapGesture(perform: onDismiss)
    }
}

private struct WorkspaceOverviewCardView: View {
    let window: OverviewWindow
    let image: CGImage?
    let onSelect: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 6) {
                ZStack {
                    if let image, !window.isMinimized {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                    } else {
                        Image(nsImage: Self.icon(for: window))
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: 96, maxHeight: 96)
                            .opacity(window.isMinimized ? 0.5 : 1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack(spacing: 6) {
                    Image(nsImage: Self.icon(for: window))
                        .resizable()
                        .frame(width: 16, height: 16)
                    Text(window.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(isHovering ? 0.18 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(window.isMinimized ? "\(window.title) (minimized)" : window.title)
    }

    /// Cached by bundle ID; a running app's own icon only when it has none.
    private static func icon(for window: OverviewWindow) -> NSImage {
        if window.bundleIdentifier != nil {
            return AppIconProvider.shared.icon(forBundleIdentifier: window.bundleIdentifier)
        }
        if let processID = window.processID,
           let icon = NSRunningApplication(processIdentifier: processID)?.icon {
            return icon
        }
        return NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil) ?? NSImage()
    }
}
