import AppKit
import SwiftUI

private enum DisplayBottomBarAnimation {
    static let contentSwap = Animation.easeInOut(duration: 0.2)
    static let appListMutation = Animation.spring(response: 0.28, dampingFraction: 0.86)
    static let appStateChange = Animation.easeInOut(duration: 0.16)
    static let pillHover = Animation.easeOut(duration: 0.12)
    static let launcherToggle = Animation.spring(response: 0.24, dampingFraction: 0.8)
}

struct DisplayBottomBarView: View {
    let apps: [RunningAppItem]
    let pinnedApps: [PinnedAppItem]
    let runningUnpinnedApps: [PinnedAppItem]
    let pinStripMaxWidth: CGFloat
    let pinDisplayMode: PinDisplayMode
    let pinnedIconDensity: BarDensity
    let runningAppIconDensity: BarDensity
    let appPillDensity: BarDensity
    let isAdaptiveLayoutEnabled: Bool
    let displayVisibility: BarDisplayVisibility
    let launchableApplications: [LaunchableApplicationItem]
    let isAutoCollapseEnabled: Bool
    let hidesOffScreenWindows: Bool
    let isAeroSpaceAvailable: Bool
    let showsWorkspaces: Bool
    let pillsFollowWorkspace: Bool
    let showsEmptyWorkspaces: Bool
    let systemStatsMonitor: SystemStatsMonitor
    let showsSystemStats: Bool
    let onShowsSystemStatsToggled: (Bool) -> Void
    let folderPeekManager: FolderPeekManager
    let showsFolders: Bool
    let onShowsFoldersToggled: (Bool) -> Void
    let onOpenFolderMenu: (PeekFolder) -> Void
    let onAddFolder: () -> Void
    let onChooseImage: (String) -> String?
    let workspaceGroups: [WorkspaceGroup]
    let minimizedWindows: [MinimizedWindow]
    let onRestoreMinimizedWindow: (MinimizedWindow) -> Void
    let onMinimizeWindow: (CGWindowID) -> Void
    let emptyWorkspaceTarget: String?
    let onSwitchWorkspace: (String) -> Void
    let onFocusWorkspaceWindow: (CGWindowID) -> Void
    let onMoveWindowToWorkspace: (CGWindowID, String) -> Void
    let onShowsWorkspacesToggled: (Bool) -> Void
    let onPillsFollowWorkspaceToggled: (Bool) -> Void
    let onShowsEmptyWorkspacesToggled: (Bool) -> Void
    let onShowStartMenu: () -> Void
    let onOpenPinnedApp: (PinnedAppItem) -> Void
    /// Pin right-click: the item, the moves it allows, the event and view.
    let onShowPinMenu: (PinnedAppItem, Set<PinMove>, NSEvent, NSView) -> Void
    let onPinDisplayModeChanged: (PinDisplayMode) -> Void
    let onAdaptiveLayoutToggled: (Bool) -> Void
    let onDisplayVisibilityChanged: (BarDisplayVisibility) -> Void
    let onPinnedIconDensityChanged: (BarDensity) -> Void
    let onRunningAppIconDensityChanged: (BarDensity) -> Void
    let onAppPillDensityChanged: (BarDensity) -> Void
    let onSwitch: (RunningAppItem) -> Void
    let onShowAppMenu: (pid_t, NSEvent, NSView) -> Void
    let onOpenApplication: (URL) -> Void
    let onAppHoverChanged: (pid_t?, CGRect?) -> Void
    let onBarHoverChanged: (Bool) -> Void
    let onAutoCollapseToggled: (Bool) -> Void
    let onHidesOffScreenWindowsToggled: (Bool) -> Void
    let onRequestQuit: () -> Void
    /// Draw the configured icon stacks / folded pills unfolded without a
    /// pointer over them. Only for rendered documentation images.
    var showsPinStackUnfolded = false
    var showsPillsUnfolded = false

    @State private var isApplicationLauncherPresented = false

    private var isWorkspaceRowVisible: Bool {
        isAeroSpaceAvailable && showsWorkspaces
    }

    /// The pills are drawn inside the group of the workspace on screen. False
    /// when there is no such group (AeroSpace not running or not answering):
    /// the pills then follow the groups, so they never disappear.
    private var pillsAreInWorkspaceGroup: Bool {
        pillsFollowWorkspace && workspaceGroups.contains { $0.isVisible }
    }

    private var appLayoutAnimationKeys: [String] {
        apps.map { "\($0.id)-\($0.name)" }
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(
                    Rectangle()
                        .stroke(Color.white.opacity(0.55), lineWidth: 1)
                )

            HStack(spacing: 8) {
                DisplayBarStartButton(onShowMenu: onShowStartMenu)

                Divider()
                    .padding(.vertical, 9)

                if !pinnedApps.isEmpty || !runningUnpinnedApps.isEmpty {
                    DisplayBarPinnedStrip(
                        pinnedApps: pinnedApps,
                        runningApps: runningUnpinnedApps,
                        pinnedDensity: pinnedIconDensity,
                        runningDensity: runningAppIconDensity,
                        isAlwaysUnfolded: showsPinStackUnfolded,
                        maxWidth: pinStripMaxWidth,
                        onOpen: onOpenPinnedApp,
                        onShowMenu: onShowPinMenu
                    )

                    Divider()
                        .padding(.vertical, 9)
                }

                Group {
                    if isWorkspaceRowVisible {
                        // One row: workspace groups, the one on screen
                        // holding the pills (Pills Follow Workspace), else
                        // the per-app pills after the groups.
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                WorkspaceRowView(
                                    groups: workspaceGroups,
                                    minimizedWindows: minimizedWindows,
                                    emptyWorkspaceTarget: emptyWorkspaceTarget,
                                    expandsVisibleWorkspace: pillsAreInWorkspaceGroup,
                                    onSwitchWorkspace: onSwitchWorkspace,
                                    onFocusWindow: onFocusWorkspaceWindow,
                                    onMoveWindow: onMoveWindowToWorkspace,
                                    onRestoreMinimizedWindow: onRestoreMinimizedWindow,
                                    onMinimizeWindow: onMinimizeWindow,
                                    pills: { appPills() }
                                )

                                if !pillsAreInWorkspaceGroup, !apps.isEmpty {
                                    Divider()
                                        .padding(.vertical, 9)

                                    appPills()
                                }
                            }
                            .padding(.trailing, 10)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    } else if apps.isEmpty {
                        Text("No windows on this display")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.trailing, 10)
                            .transition(
                                .asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .bottom)),
                                    removal: .opacity
                                )
                            )
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            appPills()
                                .padding(.trailing, 10)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .move(edge: .bottom)),
                                removal: .opacity
                            )
                        )
                    }
                }
                .frame(height: BarLayoutConstants.panelHeight)

                if showsFolders {
                    FolderPeekStripView(
                        manager: folderPeekManager,
                        rowCount: 1,
                        onOpenFolderMenu: onOpenFolderMenu,
                        onAddFolder: onAddFolder,
                        onChooseImage: onChooseImage
                    )
                }

                if showsSystemStats {
                    Divider()
                        .padding(.vertical, 9)

                    SystemStatsWidgetsView(
                        monitor: systemStatsMonitor,
                        rowCount: 2
                    )
                }
            }
            .padding(.leading, 8)
            .animation(
                DisplayBottomBarAnimation.contentSwap,
                value: apps.isEmpty
            )
            .animation(
                DisplayBottomBarAnimation.appListMutation,
                value: appLayoutAnimationKeys
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onHover(perform: onBarHoverChanged)
        .contextMenu {
            barMenuItems
        }
    }

    /// Normal and Compact keep every window full; only Stacked folds pills.
    private func appPills() -> some View {
        DisplayBarPillRow(
            apps: apps,
            density: appPillDensity,
            foldsIdle: appPillDensity == .stacked && !showsPillsUnfolded,
            onSwitch: onSwitch,
            onHoverChanged: onAppHoverChanged,
            onShowAppMenu: onShowAppMenu
        )
        // A new row per workspace, so its unfolded state never carries over
        // to another workspace's pills.
        .id(workspaceGroups.first(where: \.isVisible)?.name)
    }

    @ViewBuilder
    private var barMenuItems: some View {
        Button(action: onRequestQuit) {
            Label("Quit OpenBoringBar", systemImage: "power")
        }

        Toggle(
            "Auto-collapse",
            isOn: Binding(
                get: { isAutoCollapseEnabled },
                set: onAutoCollapseToggled
            )
        )

        if isAeroSpaceAvailable {
            Toggle(
                "Show Workspaces",
                isOn: Binding(
                    get: { showsWorkspaces },
                    set: onShowsWorkspacesToggled
                )
            )

            Toggle(
                "Show Empty Workspaces",
                isOn: Binding(
                    get: { showsEmptyWorkspaces },
                    set: onShowsEmptyWorkspacesToggled
                )
            )
            .disabled(!showsWorkspaces)

            Toggle(
                "Pills Follow Workspace",
                isOn: Binding(
                    get: { pillsFollowWorkspace },
                    set: onPillsFollowWorkspaceToggled
                )
            )
        }

        Button("Add Folder…", action: onAddFolder)

        Toggle(
            "Show Folders",
            isOn: Binding(
                get: { showsFolders },
                set: onShowsFoldersToggled
            )
        )

        Toggle(
            "Show System Stats",
            isOn: Binding(
                get: { showsSystemStats },
                set: onShowsSystemStatsToggled
            )
        )

        Toggle(
            "Hide Off-Screen Windows",
            isOn: Binding(
                get: { hidesOffScreenWindows },
                set: onHidesOffScreenWindowsToggled
            )
        )

        Picker(
            "Show Bar On",
            selection: Binding(
                get: { displayVisibility },
                set: onDisplayVisibilityChanged
            )
        ) {
            ForEach(BarDisplayVisibility.allCases, id: \.self) { visibility in
                Text(visibility.menuTitle).tag(visibility)
            }
        }

        Toggle(
            "Adaptive Layout",
            isOn: Binding(
                get: { isAdaptiveLayoutEnabled },
                set: onAdaptiveLayoutToggled
            )
        )

        Picker(
            "Pinned Icon Layout",
            selection: Binding(
                get: { pinnedIconDensity },
                set: onPinnedIconDensityChanged
            )
        ) {
            ForEach(BarDensity.allCases, id: \.self) { density in
                Text(density.menuTitle).tag(density)
            }
        }
        .disabled(isAdaptiveLayoutEnabled)

        Picker(
            "Running App Icon Layout",
            selection: Binding(
                get: { runningAppIconDensity },
                set: onRunningAppIconDensityChanged
            )
        ) {
            ForEach(BarDensity.allCases, id: \.self) { density in
                Text(density.menuTitle).tag(density)
            }
        }
        .disabled(isAdaptiveLayoutEnabled)

        Picker(
            "App Pill Layout",
            selection: Binding(
                get: { appPillDensity },
                set: onAppPillDensityChanged
            )
        ) {
            ForEach(BarDensity.allCases, id: \.self) { density in
                Text(density.menuTitle).tag(density)
            }
        }
        .disabled(isAdaptiveLayoutEnabled)

        Picker(
            "Show Pins On",
            selection: Binding(
                get: { pinDisplayMode },
                set: onPinDisplayModeChanged
            )
        ) {
            ForEach(PinDisplayMode.allCases, id: \.self) { mode in
                Text(mode.menuTitle).tag(mode)
            }
        }
    }

    private var applicationLauncherButton: some View {
        Button {
            withAnimation(DisplayBottomBarAnimation.launcherToggle) {
                isApplicationLauncherPresented.toggle()
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        Color.white.opacity(
                            isApplicationLauncherPresented ? 0.2 : 0.12
                        )
                    )

                Image(systemName: "square.grid.2x2")
                    .font(.system(size: BarLayoutConstants.launcherBaseFontSize, weight: .semibold))
                    .foregroundStyle(.primary)
                    .rotationEffect(
                        .degrees(isApplicationLauncherPresented ? 8 : 0)
                    )
                    .scaleEffect(isApplicationLauncherPresented ? 0.94 : 1)
            }
            .frame(
                width: BarLayoutConstants.launcherButtonSize,
                height: BarLayoutConstants.launcherButtonSize
            )
            .animation(
                DisplayBottomBarAnimation.launcherToggle,
                value: isApplicationLauncherPresented
            )
        }
        .buttonStyle(.plain)
        .popover(
            isPresented: $isApplicationLauncherPresented,
            attachmentAnchor: .point(.topLeading),
            arrowEdge: .bottom
        ) {
            ApplicationLauncherPopoverView(applications: launchableApplications) { app in
                isApplicationLauncherPresented = false
                onOpenApplication(app.bundleURL)
            }
            .padding(8)
        }
    }
}

/// Opens the Start menu (frequently used apps, all apps, Applications folder).
private struct DisplayBarStartButton: View {
    let onShowMenu: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onShowMenu) {
            Image(systemName: "apple.logo")
                .font(.system(size: BarLayoutConstants.startButtonSymbolSize, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(
                    width: BarLayoutConstants.pinHitAreaSize,
                    height: BarLayoutConstants.pinHitAreaSize
                )
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(isHovering ? 0.18 : 0))
                )
                // Full bar height, so a click at the screen edge still lands.
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help("Start menu: applications, folders, layouts")
    }
}

/// Normal keeps full titles, Compact shortens titles and spacing, and Stacked
/// folds unfocused pills (or every pill when none is focused). Folded pills
/// expand after a deliberate hover; brief exits do not fold them again.
private struct DisplayBarPillRow: View {
    private static let spacing: CGFloat = 5

    let apps: [RunningAppItem]
    let density: BarDensity
    let foldsIdle: Bool
    let onSwitch: (RunningAppItem) -> Void
    let onHoverChanged: (pid_t?, CGRect?) -> Void
    let onShowAppMenu: (pid_t, NSEvent, NSView) -> Void

    @State private var isExpanded = false
    @State private var unfoldTask: Task<Void, Never>?
    @State private var foldTask: Task<Void, Never>?

    var body: some View {
        let folded = foldsIdle
            ? FoldedStackLayout.foldedFlags(
                isFrontmost: apps.map(\.isFrontmost),
                isExpanded: isExpanded,
                foldsWithoutFocus: density == .stacked
            )
            : apps.map { _ in false }
        let positions = FoldedStackLayout.runPositions(isFolded: folded)

        HStack(spacing: density == .compact ? 3 : Self.spacing) {
            ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                let position = positions[index]
                DisplayBarAppPill(
                    app: app,
                    density: density,
                    isCompact: position != nil,
                    onSwitch: onSwitch,
                    onHoverChanged: onHoverChanged
                )
                .overlay(
                    DisplayBarPillRightClickCatcher { event, view in
                        onShowAppMenu(app.processID, event, view)
                    }
                )
                // Before the negative padding, so the whole chip reacts.
                .onHover { isHovering in
                    guard isHovering else {
                        return
                    }
                    cancelScheduledFold()
                    guard position != nil else {
                        return
                    }
                    scheduleUnfold()
                }
                // A folded pill covers part of the folded one before it.
                .padding(.leading, (position ?? 0) > 0 ? -FoldedStackLayout.pillOverlap : 0)
                .offset(y: position.map { FoldedStackLayout.rise(position: $0, total: FoldedStackLayout.pillRise) } ?? 0)
                .zIndex(Double(index))
                .transition(
                    .asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.92)),
                        removal: .opacity
                    )
                )
            }
        }
        // Focus moving to another window folds and unfolds pills too.
        .animation(DisplayBottomBarAnimation.appListMutation, value: folded)
        .contentShape(Rectangle())
        .onHover { isHovering in
            if isHovering {
                cancelScheduledFold()
            } else {
                scheduleFold()
            }
        }
        .onDisappear(perform: fold)
    }

    private func scheduleUnfold() {
        guard !isExpanded, unfoldTask == nil else {
            return
        }
        cancelScheduledFold()
        unfoldTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(FoldedStackLayout.pillHoverIntentDelay * 1_000_000_000))
            guard !Task.isCancelled else {
                return
            }
            unfoldTask = nil
            withAnimation(DisplayBottomBarAnimation.appListMutation) {
                isExpanded = true
            }
        }
    }

    private func scheduleFold() {
        unfoldTask?.cancel()
        unfoldTask = nil
        guard isExpanded, foldTask == nil else {
            return
        }
        foldTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(FoldedStackLayout.pillFoldIntentDelay * 1_000_000_000))
            guard !Task.isCancelled else {
                return
            }
            foldTask = nil
            withAnimation(DisplayBottomBarAnimation.appListMutation) {
                isExpanded = false
            }
        }
    }

    private func cancelScheduledFold() {
        foldTask?.cancel()
        foldTask = nil
    }

    private func fold() {
        unfoldTask?.cancel()
        unfoldTask = nil
        cancelScheduledFold()
        guard isExpanded else {
            return
        }
        withAnimation(DisplayBottomBarAnimation.appListMutation) {
            isExpanded = false
        }
    }
}

private func barPinIconSlot(for density: BarDensity) -> CGFloat {
    BarLayoutConstants.pinIconSlot(for: density)
}

private func barPinIconSize(for density: BarDensity) -> CGFloat {
    BarLayoutConstants.pinIconSize(for: density)
}

private func barPinFoldedStep(for density: BarDensity) -> CGFloat {
    BarLayoutConstants.pinFoldedStep(for: density)
}

/// Pinned and newly running app icons at the left of the bar. Normal and
/// Compact keep icons inline; Stacked folds every configured group, with
/// independent hover expansion for pins and newly running apps. The strip
/// scrolls sideways past `maxWidth`.
private struct DisplayBarPinnedStrip: View {
    private enum StackGroup: Hashable {
        case pins
        case runningApps
    }

    private static let runningSeparatorWidth: CGFloat = 7
    private static let stackAnimation = Animation.spring(response: 0.26, dampingFraction: 0.82)

    let pinnedApps: [PinnedAppItem]
    /// Running apps that are not pinned, drawn after the pins like in the Dock.
    let runningApps: [PinnedAppItem]
    let pinnedDensity: BarDensity
    let runningDensity: BarDensity
    /// Unfolded without a pointer over either stack (documentation images).
    var isAlwaysUnfolded = false
    let maxWidth: CGFloat
    let onOpen: (PinnedAppItem) -> Void
    let onShowMenu: (PinnedAppItem, Set<PinMove>, NSEvent, NSView) -> Void

    @State private var expandedGroups: Set<StackGroup> = []
    @State private var unfoldTask: Task<Void, Never>?
    @State private var foldTask: Task<Void, Never>?

    private func isExpanded(_ group: StackGroup) -> Bool {
        isAlwaysUnfolded || expandedGroups.contains(group)
    }

    var body: some View {
        let isRunning = pinnedApps.map(\.isRunning)
        let stackedPins = pinnedDensity == .stacked
            ? FoldedStackLayout.stackedIndexes(
                isRunning: isRunning,
                includesRunning: true
            ).map { pinnedApps[$0] }
            : []
        let inlinePins = pinnedDensity == .stacked
            ? FoldedStackLayout.inlineIndexes(
                isRunning: isRunning,
                includesRunning: true
            ).map { pinnedApps[$0] }
            : pinnedApps
        let pinSlot = barPinIconSlot(for: pinnedDensity)
        let runningSlot = barPinIconSlot(for: runningDensity)
        let hasRunningStack = runningDensity == .stacked
            && FoldedStackLayout.isStacked(idleCount: runningApps.count)
        let stackedRunning = hasRunningStack ? runningApps : []
        let inlineRunning = hasRunningStack ? [] : runningApps
        let pinStackWidth = FoldedStackLayout.width(
            count: stackedPins.count,
            isExpanded: isExpanded(.pins),
            iconSlot: pinSlot,
            foldedStep: barPinFoldedStep(for: pinnedDensity)
        )
        let runningStackWidth = FoldedStackLayout.width(
            count: stackedRunning.count,
            isExpanded: isExpanded(.runningApps),
            iconSlot: runningSlot,
            foldedStep: barPinFoldedStep(for: runningDensity)
        )
        let hasSeparator = !pinnedApps.isEmpty && !runningApps.isEmpty
        let contentWidth = pinStackWidth
            + CGFloat(inlinePins.count) * pinSlot
            + runningStackWidth
            + CGFloat(inlineRunning.count) * runningSlot
            + (hasSeparator ? Self.runningSeparatorWidth : 0)

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                if !stackedPins.isEmpty {
                    stackedIcons(stackedPins, group: .pins, density: pinnedDensity)
                }

                ForEach(Array(inlinePins.enumerated()), id: \.element.id) { position, item in
                    icon(
                        for: item,
                        position: position,
                        groupCount: inlinePins.count,
                        density: pinnedDensity,
                        allowsMoves: true
                    )
                }

                if hasSeparator {
                    Divider()
                        .padding(.vertical, 13)
                        .frame(width: Self.runningSeparatorWidth)
                }

                if !stackedRunning.isEmpty {
                    stackedIcons(stackedRunning, group: .runningApps, density: runningDensity)
                }

                ForEach(Array(inlineRunning.enumerated()), id: \.element.id) { position, item in
                    icon(
                        for: item,
                        position: position,
                        groupCount: inlineRunning.count,
                        density: runningDensity,
                        allowsMoves: false
                    )
                }
            }
            .frame(maxHeight: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: min(contentWidth, maxWidth))
        // Keep expanded groups open while the pointer travels within the strip,
        // and for a grace period after it leaves, so it can come back.
        .onHover { isHovering in
            if isHovering {
                cancelScheduledFold()
            } else {
                scheduleFold()
            }
        }
        .onChange(of: stackedPins.isEmpty) { _, isEmpty in
            if isEmpty {
                fold(.pins)
            }
        }
        .onChange(of: stackedRunning.isEmpty) { _, isEmpty in
            if isEmpty {
                fold(.runningApps)
            }
        }
        .onDisappear {
            unfoldTask?.cancel()
            cancelScheduledFold()
        }
    }

    private func stackedIcons(
        _ items: [PinnedAppItem],
        group: StackGroup,
        density: BarDensity
    ) -> some View {
        let slot = barPinIconSlot(for: density)
        let expanded = isExpanded(group)
        let width = FoldedStackLayout.width(
            count: items.count,
            isExpanded: expanded,
            iconSlot: slot,
            foldedStep: barPinFoldedStep(for: density)
        )

        return ZStack(alignment: .leading) {
            ForEach(Array(items.enumerated()), id: \.element.id) { position, item in
                let offset = FoldedStackLayout.offset(
                    index: position,
                    isExpanded: expanded,
                    iconSlot: slot,
                    foldedStep: barPinFoldedStep(for: density)
                )
                icon(
                    for: item,
                    position: position,
                    groupCount: items.count,
                    density: density,
                    allowsMoves: group == .pins
                )
                .offset(x: offset.width, y: offset.height)
                .zIndex(Double(position))
            }
        }
        .frame(width: width, alignment: .leading)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onHover { isHovering in
            if isHovering {
                scheduleUnfold(group)
            } else {
                unfoldTask?.cancel()
            }
        }
    }

    private func icon(
        for item: PinnedAppItem,
        position: Int,
        groupCount: Int,
        density: BarDensity,
        allowsMoves: Bool
    ) -> some View {
        DisplayBarPinnedIcon(
            item: item,
            density: density,
            isFirst: !allowsMoves || position == 0,
            isLast: !allowsMoves || position == groupCount - 1,
            onOpen: onOpen,
            onShowMenu: onShowMenu
        )
    }

    private func scheduleUnfold(_ group: StackGroup) {
        unfoldTask?.cancel()
        unfoldTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(FoldedStackLayout.hoverIntentDelay * 1_000_000_000))
            guard !Task.isCancelled else {
                return
            }
            withAnimation(Self.stackAnimation) {
                expandedGroups.insert(group)
            }
        }
    }

    private func fold(_ group: StackGroup) {
        unfoldTask?.cancel()
        guard expandedGroups.contains(group) else {
            return
        }
        withAnimation(Self.stackAnimation) {
            _ = expandedGroups.remove(group)
        }
    }

    private func scheduleFold() {
        unfoldTask?.cancel()
        guard !expandedGroups.isEmpty, foldTask == nil else {
            return
        }
        foldTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(FoldedStackLayout.pillFoldIntentDelay * 1_000_000_000))
            guard !Task.isCancelled else {
                return
            }
            foldTask = nil
            fold()
        }
    }

    private func cancelScheduledFold() {
        foldTask?.cancel()
        foldTask = nil
    }

    private func fold() {
        unfoldTask?.cancel()
        cancelScheduledFold()
        guard !expandedGroups.isEmpty else {
            return
        }
        withAnimation(Self.stackAnimation) {
            expandedGroups.removeAll()
        }
    }
}

/// App icons of the pin strip and the pills by bundle path, so a bar refresh
/// does not ask the system for every icon again. Main thread only.
private enum DisplayBarPinIconCache {
    private static var iconByPath: [String: NSImage] = [:]

    static func icon(forApplicationAt url: URL) -> NSImage {
        if let cached = iconByPath[url.path] {
            return cached
        }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        iconByPath[url.path] = icon
        return icon
    }
}

private struct DisplayBarPinnedIcon: View {
    let item: PinnedAppItem
    let density: BarDensity
    let isFirst: Bool
    let isLast: Bool
    let onOpen: (PinnedAppItem) -> Void
    let onShowMenu: (PinnedAppItem, Set<PinMove>, NSEvent, NSView) -> Void

    @State private var isHovering = false

    private var availableMoves: Set<PinMove> {
        Set(PinMove.allCases.filter(isMoveAvailable))
    }

    private func isMoveAvailable(_ move: PinMove) -> Bool {
        switch move {
        case .left, .toStart:
            return !isFirst
        case .right, .toEnd:
            return !isLast
        }
    }

    var body: some View {
        Button(action: { onOpen(item) }) {
            VStack(spacing: 1) {
                Image(nsImage: DisplayBarPinIconCache.icon(forApplicationAt: item.resolvedURL))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(
                        width: barPinIconSize(for: density),
                        height: barPinIconSize(for: density)
                    )

                Circle()
                    .fill(Color.primary.opacity(item.isRunning ? 0.7 : 0))
                    .frame(
                        width: BarLayoutConstants.pinRunningDotSize,
                        height: BarLayoutConstants.pinRunningDotSize
                    )
            }
            .frame(
                width: barPinIconSlot(for: density),
                height: BarLayoutConstants.pinHitAreaSize
            )
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(isHovering ? 0.18 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(item.name)
        .onHover { hovering in
            withAnimation(DisplayBottomBarAnimation.pillHover) {
                isHovering = hovering
            }
        }
        // AppKit menu (not .contextMenu) so it can list the app's windows
        // from every workspace and offer Quit, like a pill's menu.
        .overlay(
            DisplayBarPillRightClickCatcher { event, view in
                onShowMenu(item, availableMoves, event, view)
            }
        )
        .animation(DisplayBottomBarAnimation.appStateChange, value: item.isRunning)
    }
}

private struct DisplayBarAppPill: View {
    let app: RunningAppItem
    let density: BarDensity
    /// Icon only, no title or badge: a folded pill of an unfocused window.
    var isCompact = false

    private var appNameMaxWidth: CGFloat {
        density == .compact ? 90 : 140
    }
    let onSwitch: (RunningAppItem) -> Void
    let onHoverChanged: (pid_t?, CGRect?) -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: { onSwitch(app) }) {
            HStack(spacing: density == .compact ? 6 : 8) {
                DisplayBarAppIcon(processID: app.processID, bundleIdentifier: app.bundleIdentifier, title: app.name)

                if !isCompact {
                    Text(app.name)
                        .font(.system(size: 13, weight: .semibold))
                        .italic(app.isMinimized)
                        .foregroundStyle(app.isFrontmost ? Color.black : Color.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: appNameMaxWidth, alignment: .leading)
                        .contentTransition(.opacity)
                }

                if app.notificationBadgeCount > 0, !isCompact {
                    DisplayBarAppNotificationBadge(
                        count: app.notificationBadgeCount
                    )
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 0.85).combined(with: .opacity),
                            removal: .opacity
                        )
                    )
                }
            }
            .padding(.horizontal, isCompact ? 5 : (density == .compact ? 6 : 8))
            .padding(.vertical, 6)
            .frame(alignment: .leading)
            // A folded pill has no room for the count: a dot says "unread".
            .overlay(alignment: .topTrailing) {
                if isCompact, app.notificationBadgeCount > 0 {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 7, height: 7)
                        .offset(x: 1, y: -1)
                }
            }
            // Minimized windows stay on their workspace, dimmed.
            .opacity(app.isMinimized ? 0.5 : 1)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        app.isFrontmost
                            ? Color.white.opacity(0.72)
                            // Folded pills overlap: more opaque, so the
                            // one in front reads as a separate chip.
                            : Color.white.opacity(isCompact ? 0.3 : 0.1)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        app.isFrontmost
                            ? Color.accentColor.opacity(0.42)
                            : Color.black.opacity(0.08),
                        lineWidth: 1
                    )
            )
            .scaleEffect(isHovering ? 1.02 : 1)
            .shadow(
                color: Color.black.opacity(isHovering ? 0.2 : 0),
                radius: isHovering ? 9 : 0,
                x: 0,
                y: 4
            )
            .background(
                DisplayBarPillHoverTrackingArea { hovering, frameInScreen in
                    withAnimation(DisplayBottomBarAnimation.pillHover) {
                        isHovering = hovering
                    }

                    if hovering {
                        onHoverChanged(app.processID, frameInScreen)
                    } else {
                        onHoverChanged(nil, nil)
                    }
                }
            )
        }
        .buttonStyle(.plain)
        // Per-window pills (Pills Follow Workspace) can be dropped on a
        // workspace in the workspace row.
        .windowDragSource(
            // AeroSpace cannot move a minimized window.
            windowID: app.isMinimized ? nil : app.windowID,
            previewIcon: NSRunningApplication(processIdentifier: app.processID)?.icon
                ?? NSWorkspace.shared.icon(for: .applicationBundle)
        )
        .animation(
            DisplayBottomBarAnimation.appStateChange,
            value: app.isFrontmost
        )
        .animation(
            DisplayBottomBarAnimation.appStateChange,
            value: app.notificationBadgeCount
        )
        .animation(
            DisplayBottomBarAnimation.appListMutation,
            value: app.name
        )
    }
}

private struct DisplayBarAppNotificationBadge: View {
    private static let minimumWidth: CGFloat = 18
    private static let horizontalPadding: CGFloat = 6
    private static let verticalPadding: CGFloat = 2
    private static let maxDisplayedCount = 99

    let count: Int

    private var text: String {
        if count > Self.maxDisplayedCount {
            return "\(Self.maxDisplayedCount)+"
        }
        return String(count)
    }

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .padding(.horizontal, Self.horizontalPadding)
            .padding(.vertical, Self.verticalPadding)
            .frame(minWidth: Self.minimumWidth)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.red.opacity(0.92))
            )
    }
}

private struct DisplayBarAppIcon: View {
    let processID: pid_t
    var bundleIdentifier: String? = nil
    /// The pill's name (a window title when known): a terminal's zellij
    /// session emoji replaces the app icon (see `TerminalSessionBadge`).
    var title: String? = nil

    private var sessionEmoji: String? {
        guard let title else { return nil }
        let bundle = bundleIdentifier
            ?? NSRunningApplication(processIdentifier: processID)?.bundleIdentifier
        return TerminalSessionBadge.badge(bundleIdentifier: bundle, title: title)
    }

    private var appIcon: NSImage? {
        if let bundleIdentifier {
            return AppIconProvider.shared.icon(forBundleIdentifier: bundleIdentifier)
        }
        guard let app = NSRunningApplication(processIdentifier: processID) else {
            return nil
        }
        // Cached by bundle: the body re-runs on every bar refresh and hover.
        return app.bundleURL.map(DisplayBarPinIconCache.icon(forApplicationAt:)) ?? app.icon
    }

    var body: some View {
        Group {
            if let sessionEmoji {
                Text(sessionEmoji)
                    .font(.system(size: 15))
            } else if let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image(systemName: "app")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 18, height: 18)
    }
}

/// Takes right-clicks on a pill (so the app menu opens instead of the bar
/// menu) and lets every other event fall through to the SwiftUI button.
private struct DisplayBarPillRightClickCatcher: NSViewRepresentable {
    let onRightClick: (NSEvent, NSView) -> Void

    func makeNSView(context: Context) -> DisplayBarPillRightClickNSView {
        let view = DisplayBarPillRightClickNSView()
        view.onRightClick = onRightClick
        return view
    }

    func updateNSView(_ nsView: DisplayBarPillRightClickNSView, context: Context) {
        nsView.onRightClick = onRightClick
    }
}

private final class DisplayBarPillRightClickNSView: NSView {
    var onRightClick: ((NSEvent, NSView) -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let eventType = NSApp.currentEvent?.type,
              eventType == .rightMouseDown || eventType == .rightMouseUp else {
            return nil
        }
        return super.hitTest(point)
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?(event, self)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        nil
    }
}

private struct DisplayBarPillHoverTrackingArea: NSViewRepresentable {
    let onHoverChanged: (Bool, CGRect) -> Void

    func makeNSView(context: Context) -> DisplayBarPillHoverTrackingNSView {
        let view = DisplayBarPillHoverTrackingNSView()
        view.onHoverChanged = onHoverChanged
        return view
    }

    func updateNSView(_ nsView: DisplayBarPillHoverTrackingNSView, context: Context) {
        nsView.onHoverChanged = onHoverChanged
    }
}

private final class DisplayBarPillHoverTrackingNSView: NSView {
    var onHoverChanged: ((Bool, CGRect) -> Void)?

    private var trackingAreaRef: NSTrackingArea?

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()

        if let trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }

        let options: NSTrackingArea.Options = [
            .mouseEnteredAndExited,
            .activeAlways,
            .inVisibleRect
        ]

        let trackingArea = NSTrackingArea(
            rect: .zero,
            options: options,
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
        trackingAreaRef = trackingArea
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        notifyHoverChanged(isHovering: true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        notifyHoverChanged(isHovering: false)
    }

    private func notifyHoverChanged(isHovering: Bool) {
        guard let window else {
            return
        }

        let frameInWindow = convert(bounds, to: nil)
        let frameInScreen = window.convertToScreen(frameInWindow)
        onHoverChanged?(isHovering, frameInScreen)
    }
}
