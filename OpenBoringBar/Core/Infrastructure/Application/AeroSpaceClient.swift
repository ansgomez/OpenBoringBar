import CoreGraphics
import Foundation

protocol AeroSpaceControlling {
    /// `true` when the `aerospace` CLI was found.
    var isAvailable: Bool { get }
    /// Current state, or `.empty` when AeroSpace is missing or does not answer.
    func fetchState() -> AeroSpaceState
    func moveWindow(_ windowID: CGWindowID, toWorkspace workspace: String)
    func moveWindowAndTile(_ windowID: CGWindowID, toWorkspace workspace: String)
    func focusWindow(_ windowID: CGWindowID)
    func switchToWorkspace(_ workspace: String)
    func minimizeWindow(_ windowID: CGWindowID)
}

/// Talks to AeroSpace through its CLI. Each CLI run takes ~20 ms (a state
/// fetch runs it three times); callers keep it
/// off the main thread where it runs often.
final class AeroSpaceClient: AeroSpaceControlling {
    private static let candidatePaths = [
        "/opt/homebrew/bin/aerospace",
        "/usr/local/bin/aerospace"
    ]
    private static let timeout: TimeInterval = 0.5
    /// How long to use the old workspace format after AeroSpace rejected
    /// `%{workspace-tiling}`, before trying the new one again.
    private static let legacyFormatBackoff: TimeInterval = 30

    private let executableURL: URL?
    private let legacyFormatLock = NSLock()
    private var legacyFormatUntil: Date?

    init(fileManager: FileManager = .default) {
        executableURL = Self.candidatePaths
            .first { fileManager.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    var isAvailable: Bool { executableURL != nil }

    func fetchState() -> AeroSpaceState {
        guard let workspaceOutput = fetchWorkspaceList(),
        let windowOutput = run([
            "list-windows", "--all", "--format", AeroSpaceOutputParser.windowListFormat
        ]) else {
            return .empty
        }

        // No focused window (e.g. empty workspace) makes the CLI fail; that is fine.
        let focusedOutput = run([
            "list-windows", "--focused", "--format", AeroSpaceOutputParser.focusedWindowFormat
        ])

        return AeroSpaceState(
            workspaces: AeroSpaceOutputParser.workspaces(from: workspaceOutput),
            windows: AeroSpaceOutputParser.windows(from: windowOutput),
            focusedWindowID: focusedOutput.flatMap(AeroSpaceOutputParser.focusedWindowID(from:))
        )
    }

    /// Asks for `%{workspace-tiling}`; an AeroSpace without it rejects the
    /// format, and then the old format is used for `legacyFormatBackoff`.
    private func fetchWorkspaceList() -> String? {
        let now = Date()
        let format = legacyFormatLock.withLock {
            Self.workspaceFormat(legacyUntil: legacyFormatUntil, now: now)
        }
        let result = runCapturingErrors(["list-workspaces", "--all", "--format", format])
        if result.stdout == nil,
           format == AeroSpaceOutputParser.workspaceListFormat,
           AeroSpaceOutputParser.isUnknownVariableError(result.stderr) {
            legacyFormatLock.withLock {
                legacyFormatUntil = now.addingTimeInterval(Self.legacyFormatBackoff)
            }
            return run([
                "list-workspaces", "--all", "--format", AeroSpaceOutputParser.legacyWorkspaceListFormat
            ])
        }
        return result.stdout
    }

    static func workspaceFormat(legacyUntil: Date?, now: Date) -> String {
        if let legacyUntil, now < legacyUntil {
            return AeroSpaceOutputParser.legacyWorkspaceListFormat
        }
        return AeroSpaceOutputParser.workspaceListFormat
    }

    func moveWindow(_ windowID: CGWindowID, toWorkspace workspace: String) {
        _ = run(Self.moveWindowArguments(windowID: windowID, workspace: workspace))
    }

    func moveWindowAndTile(_ windowID: CGWindowID, toWorkspace workspace: String) {
        guard run(Self.moveWindowArguments(windowID: windowID, workspace: workspace)) != nil else {
            return
        }
        _ = run(["layout", "--window-id", String(windowID), "tiling"])
    }

    static func moveWindowArguments(windowID: CGWindowID, workspace: String) -> [String] {
        ["move-node-to-workspace", "--focus-follows-window", "--window-id", String(windowID), workspace]
    }

    func focusWindow(_ windowID: CGWindowID) {
        _ = run(["focus", "--window-id", String(windowID)])
    }

    func switchToWorkspace(_ workspace: String) {
        _ = run(["workspace", workspace])
    }

    func minimizeWindow(_ windowID: CGWindowID) {
        _ = run(["macos-native-minimize", "--window-id", String(windowID)])
    }

    private func run(_ arguments: [String]) -> String? {
        runCapturingErrors(arguments).stdout
    }

    /// `stdout` is nil when the command failed; `stderr` says why.
    private func runCapturingErrors(_ arguments: [String]) -> (stdout: String?, stderr: String) {
        guard let executableURL else {
            return (nil, "")
        }

        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        let errors = Pipe()
        process.standardError = errors

        do {
            try process.run()
        } catch {
            return (nil, "")
        }

        let deadline = Date().addingTimeInterval(Self.timeout)
        while process.isRunning && Date() < deadline {
            usleep(5_000)
        }
        if process.isRunning {
            process.terminate()
            return (nil, "")
        }

        let errorText = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        guard process.terminationStatus == 0 else {
            return (nil, errorText)
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (String(data: data, encoding: .utf8), errorText)
    }
}
