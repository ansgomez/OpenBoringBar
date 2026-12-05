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
    /// Bumped on every close, so data that arrives after it is dropped.
    private var generation = 0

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

    /// Fills `model.wallpaper` from the cache, or decodes the picture off the
    /// main thread (a 5K HEIC takes a moment) and caches it per display.
    private func loadWallpaper(for screen: NSScreen, into model: WorkspaceOverviewScreenModel) {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen),
              let displayID = screen.displayID else { return }
        if let cached = wallpapers[displayID], cached.url == url {
            model.wallpaper = cached.image
            return
        }
        captureQueue.async {
            nonisolated(unsafe) let image = NSImage(contentsOf: url)
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.wallpapers[displayID] = (url, image)
                    model.wallpaper = image
                }
            }
        }
    }

    func close() {
        generation += 1
        let closing = panels
        panels = []
        for panel in closing {
            panel.orderOut(nil)
            panel.close()
        }
    }

    private func open() {
        let images = WorkspaceOverviewImages()
        let mouse = NSEvent.mouseLocation
        let screens = NSScreen.screens
        let keyIndex = screens.firstIndex { NSMouseInRect(mouse, $0.frame, false) } ?? 0
        var models: [WorkspaceOverviewScreenModel] = []

        // Panels first, empty, so Esc and a second swipe work even while
        // AeroSpace or an app is slow to answer.
        for (index, screen) in screens.enumerated() {
            let model = WorkspaceOverviewScreenModel()
            models.append(model)
            loadWallpaper(for: screen, into: model)

            let panel = WorkspaceOverviewPanel(screen: screen)
            panel.onEscape = { [weak self] in self?.close() }
            let view = WorkspaceOverviewView(
                model: model,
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

        let openedGeneration = generation
        barManager.loadOverviewTiles(screenCount: screens.count) { [weak self] tilesByScreen in
            guard let self, self.generation == openedGeneration, self.isOpen else {
                return
            }
            for (model, tiles) in zip(models, tilesByScreen) {
                model.tiles = tiles
            }
            self.captureScreenshots(
                of: tilesByScreen.flatMap { $0.flatMap(\.windows) }.filter { !$0.isMinimized }.map(\.id),
                into: images
            )
        }
    }

    /// Screenshots after the tiles are up. BarManager.overviewImage only reads
    /// its immutable preview provider.
    private func captureScreenshots(of windowIDs: [CGWindowID], into images: WorkspaceOverviewImages) {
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
