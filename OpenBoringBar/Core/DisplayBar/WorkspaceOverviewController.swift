import AppKit
import SwiftUI

/// Shows and hides the workspace overview: one panel per screen.
@MainActor
final class WorkspaceOverviewController {
    private let barManager: BarManager
    private var panels: [WorkspaceOverviewPanel] = []
    private var screenObserver: NSObjectProtocol?
    private let captureQueue = DispatchQueue(label: "com.openboringbar.overview-capture", qos: .userInitiated)
    /// Each display's decoded desktop picture and its file URL; decoding a 5K
    /// HEIC on every swipe would delay opening. Only the current one is kept.
    private var wallpapers: [CGDirectDisplayID: (url: URL, image: NSImage?)] = [:]

    init(barManager: BarManager) {
        self.barManager = barManager
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    var isOpen: Bool { !panels.isEmpty }

    func toggle() {
        if isOpen {
            close()
        } else {
            open()
        }
    }

    private func wallpaper(for screen: NSScreen) -> NSImage? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen),
              let displayID = screen.displayID else { return nil }
        if let cached = wallpapers[displayID], cached.url == url { return cached.image }
        let image = NSImage(contentsOf: url)
        wallpapers[displayID] = (url, image)
        return image
    }

    func close() {
        let closing = panels
        panels = []
        for panel in closing {
            panel.orderOut(nil)
            panel.close()
        }
    }

    private func open() {
        let images = WorkspaceOverviewImages()
        var windowIDs: [CGWindowID] = []
        let mouse = NSEvent.mouseLocation
        let screens = NSScreen.screens
        let tilesByScreen = barManager.overviewTiles(screenCount: screens.count)
        let keyIndex = screens.firstIndex { NSMouseInRect(mouse, $0.frame, false) } ?? 0

        for (index, screen) in screens.enumerated() {
            let tiles = tilesByScreen[index]
            windowIDs += tiles.flatMap(\.windows).filter { !$0.isMinimized }.map(\.id)

            let panel = WorkspaceOverviewPanel(screen: screen)
            panel.onEscape = { [weak self] in self?.close() }
            let view = WorkspaceOverviewView(
                tiles: tiles,
                wallpaper: wallpaper(for: screen),
                images: images,
                onSelectWindow: { [weak self] window, workspace in
                    self?.close()
                    self?.barManager.openOverviewWindow(window, shownOn: workspace)
                },
                onSelectWorkspace: { [weak self] workspace in
                    self?.close()
                    self?.barManager.switchToWorkspace(workspace)
                },
                onDismiss: { [weak self] in self?.close() }
            )
            panel.contentView = NSHostingView(rootView: view)
            panels.append(panel)

            if index == keyIndex {
                panel.makeKeyAndOrderFront(nil)
            } else {
                panel.orderFrontRegardless()
            }
        }

        // Screenshots after the panels are up, so opening feels instant.
        // BarManager.overviewImage only reads its immutable preview provider.
        nonisolated(unsafe) let barManager = barManager
        captureQueue.async {
            for windowID in windowIDs {
                let image = barManager.overviewImage(windowID: windowID)
                DispatchQueue.main.async {
                    images.set(image, for: windowID)
                }
            }
        }
    }
}
