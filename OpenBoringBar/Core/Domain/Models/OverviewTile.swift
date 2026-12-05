/// One AeroSpace workspace in the workspace overview.
struct OverviewTile: Identifiable, Hashable {
    let workspace: String
    /// Shown on its screen right now.
    let isVisible: Bool
    let windows: [OverviewWindow]

    var id: String { workspace }
}
