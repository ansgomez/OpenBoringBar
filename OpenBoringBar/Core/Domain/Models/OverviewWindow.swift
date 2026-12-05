import CoreGraphics

/// One window card in the workspace overview.
struct OverviewWindow: Identifiable, Hashable {
    let id: CGWindowID
    let processID: pid_t?
    let bundleIdentifier: String?
    let appName: String
    /// Never empty: falls back to the app name.
    let title: String
    let isMinimized: Bool
}
