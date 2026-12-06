import Foundation

/// Decides whether an empty AeroSpace read replaces the state on the bar.
/// AeroSpace always has at least one workspace, so an empty read while it
/// runs is a failed read (timeout, server busy with a slow app): the last good
/// state stays, however long the failures last. Only when AeroSpace has quit
/// does the bar clear its workspaces.
enum AeroSpaceStateRetentionRule {
    static let aeroSpaceBundleIdentifier = "bobko.aerospace"

    static func keepsPreviousState(
        newStateIsEmpty: Bool,
        previousStateIsEmpty: Bool,
        aeroSpaceIsRunning: Bool
    ) -> Bool {
        newStateIsEmpty && !previousStateIsEmpty && aeroSpaceIsRunning
    }
}
