import AppKit

/// What one screen of the overview shows; the panel appears at once and this
/// fills in when the background reads finish.
@MainActor
final class WorkspaceOverviewScreenModel: ObservableObject {
    /// Nil while AeroSpace is being read; empty when it did not answer.
    @Published var tiles: [OverviewTile]?
    /// Nil until decoded (or when the screen has no desktop picture).
    @Published var wallpaper: NSImage?
}
