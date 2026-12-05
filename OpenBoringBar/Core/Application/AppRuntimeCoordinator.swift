import AppKit
import Foundation

@MainActor
final class AppRuntimeCoordinator: ObservableObject {
    @Published private(set) var barManager: BarManager?

    private let eventBus: AppEventBus
    private let aeroSpaceClient: AeroSpaceControlling
    private var displayPanelController: DisplayPanelController?
    private var activeWindowBottomGuardManager: ActiveWindowBottomGuardManager?
    private var workspaceOverviewController: WorkspaceOverviewController?
    private var overviewObserver: NSObjectProtocol?

    /// Posted by the Swipes app (4-finger swipe up) to open or close the overview.
    static let toggleOverviewNotification = Notification.Name("io.github.ansgomez.OpenBoringBar.toggleOverview")

    init(
        eventBus: AppEventBus = DefaultAppEventBus(),
        aeroSpaceClient: AeroSpaceControlling = AeroSpaceClient()
    ) {
        self.eventBus = eventBus
        self.aeroSpaceClient = aeroSpaceClient
    }

    func startBarManagerIfNeeded() {
        guard barManager == nil else {
            return
        }

        barManager = BarManager(eventBus: eventBus)
    }

    func startPanelsIfNeeded() {
        guard let barManager else {
            return
        }

        startActiveWindowBottomGuardIfNeeded()

        if displayPanelController == nil {
            let controller = DisplayPanelController(
                barManager: barManager,
                eventBus: eventBus
            )
            controller.start()
            displayPanelController = controller

            closeHostWindowsKeepingPanels()
        }

        startWorkspaceOverviewIfNeeded(barManager: barManager)
    }

    private func startWorkspaceOverviewIfNeeded(barManager: BarManager) {
        guard workspaceOverviewController == nil else {
            return
        }
        workspaceOverviewController = WorkspaceOverviewController(barManager: barManager)
        overviewObserver = DistributedNotificationCenter.default().addObserver(
            forName: Self.toggleOverviewNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.workspaceOverviewController?.toggle() }
        }
    }

    func stopPanelsAndReset() {
        displayPanelController?.stop()
        displayPanelController = nil
        if let overviewObserver {
            DistributedNotificationCenter.default().removeObserver(overviewObserver)
        }
        overviewObserver = nil
        workspaceOverviewController?.close()
        workspaceOverviewController = nil
        activeWindowBottomGuardManager = nil
        barManager = nil
    }

    private func closeHostWindowsKeepingPanels() {
        DispatchQueue.main.async {
            for window in NSApp.windows where !(window is DisplayPanelWindow) {
                window.orderOut(nil)
                window.close()
            }
        }
    }

    private func startActiveWindowBottomGuardIfNeeded() {
        guard activeWindowBottomGuardManager == nil,
              BottomGuardFramePolicy.shouldStart(
                isAeroSpaceAvailable: aeroSpaceClient.isAvailable
              ) else {
            return
        }

        activeWindowBottomGuardManager = ActiveWindowBottomGuardManager(eventBus: eventBus)
    }
}
