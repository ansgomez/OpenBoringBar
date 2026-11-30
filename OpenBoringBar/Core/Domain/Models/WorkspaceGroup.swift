/// A workspace as drawn in the bar's workspace row.
struct WorkspaceGroup: Identifiable, Hashable {
    let name: String
    let isVisible: Bool
    let isFocused: Bool
    let windows: [AeroSpaceWindow]
    /// See `AeroSpaceWorkspace.isTilingEnabled`.
    var isTilingEnabled: Bool? = nil

    var id: String { name }
}
