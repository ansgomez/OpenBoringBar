import AppKit
import CoreGraphics

enum AdaptiveBarLayout {
    struct Pill: Equatable {
        var name: String
        var isFrontmost = false
        var badgeCount = 0
    }

    struct Workspace: Equatable {
        var name: String
        var isVisible = false
        var windowCount = 0
        var isTilingEnabled: Bool? = nil
    }

    /// Extra width of a collapsed workspace group drawn with the tiling mark:
    /// the glyph, the row spacing (3) and the glyph's -1 trailing padding.
    static let workspaceTilingMarkWidth = BarLayoutConstants.workspaceTilingGlyphWidth + 3 - 1

    enum FolderContent: Equatable {
        case hidden
        case empty
        case addButton
        case icons(Int)
    }

    struct Content: Equatable {
        var pinnedRunningStates: [Bool] = []
        var runningUnpinnedCount = 0
        var pills: [Pill] = []
        var workspaces: [Workspace] = []
        var minimizedWindowCount = 0
        var hasEmptyWorkspaceTarget = false
        var showsWorkspaces = true
        var pillsFollowWorkspace = true
        var folderContent: FolderContent = .hidden
        var showsSystemStats = false
    }

    struct Result: Equatable {
        let pinnedIconDensity: BarDensity
        let runningAppIconDensity: BarDensity
        let appPillDensity: BarDensity
        let pinStripMaxWidth: CGFloat
    }

    private struct Measurement {
        let pinWidth: CGFloat
        let totalWidth: CGFloat
    }

    private static let pillFont = NSFont.systemFont(ofSize: 13, weight: .semibold)
    private static let badgeFont = NSFont.systemFont(ofSize: 11, weight: .bold)
    private static let workspaceFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
    private static let emptyFont = NSFont.systemFont(ofSize: 12, weight: .medium)

    static func resolve(barWidth: CGFloat, content: Content) -> Result {
        let densities: [BarDensity] = [.normal, .compact, .stacked]
        let measurements = densities.map { density in
            (density, measurement(for: density, content: content))
        }
        let selected = measurements.first { $0.1.totalWidth <= barWidth } ?? measurements[measurements.count - 1]
        let density = selected.0
        let selectedMeasurement = selected.1
        let hasPins = hasPins(content)
        let overflows = selectedMeasurement.totalWidth > barWidth
        let availableContentWidth = max(0, barWidth - fixedWidth(content))
        let pinStripMaxWidth = hasPins
            ? overflows
                ? min(
                    selectedMeasurement.pinWidth,
                    max(
                        BarLayoutConstants.pinHitAreaSize,
                        availableContentWidth * BarLayoutConstants.pinStripMaxWidthFraction
                    )
                )
                : selectedMeasurement.pinWidth
            : 0

        return Result(
            pinnedIconDensity: density,
            runningAppIconDensity: density,
            appPillDensity: density,
            pinStripMaxWidth: pinStripMaxWidth
        )
    }

    static func requiredWidth(for density: BarDensity, content: Content) -> CGFloat {
        measurement(for: density, content: content).totalWidth
    }

    private static func measurement(for density: BarDensity, content: Content) -> Measurement {
        let pinWidth = pinStripWidth(for: density, content: content)
        return Measurement(
            pinWidth: pinWidth,
            totalWidth: fixedWidth(content) + pinWidth + centralWidth(for: density, content: content)
        )
    }

    private static func hasPins(_ content: Content) -> Bool {
        !content.pinnedRunningStates.isEmpty || content.runningUnpinnedCount > 0
    }

    private static func fixedWidth(_ content: Content) -> CGFloat {
        var childCount = 3
        var width: CGFloat = 8 + BarLayoutConstants.pinHitAreaSize + 1

        if hasPins(content) {
            childCount += 2
            width += 1
        }
        if content.folderContent != .hidden {
            childCount += 1
            width += folderWidth(content.folderContent)
        }
        if content.showsSystemStats {
            childCount += 2
            width += 1 + 108
        }

        return width + CGFloat(childCount - 1) * 8
    }

    private static func folderWidth(_ content: FolderContent) -> CGFloat {
        switch content {
        case .hidden, .empty:
            return 0
        case .addButton:
            return 1 + 8 + BarLayoutConstants.pinHitAreaSize
        case .icons(let count):
            guard count > 0 else {
                return 0
            }
            return 1 + 8 + CGFloat(count) * BarLayoutConstants.pinHitAreaSize
        }
    }

    private static func pinStripWidth(for density: BarDensity, content: Content) -> CGFloat {
        let stackedPinCount = density == .stacked
            ? FoldedStackLayout.stackedIndexes(
                isRunning: content.pinnedRunningStates,
                includesRunning: true
            ).count
            : 0
        let inlinePinCount = content.pinnedRunningStates.count - stackedPinCount
        let runningCount = max(0, content.runningUnpinnedCount)
        let hasRunningStack = density == .stacked && FoldedStackLayout.isStacked(idleCount: runningCount)
        let stackedRunningCount = hasRunningStack ? runningCount : 0
        let inlineRunningCount = hasRunningStack ? 0 : runningCount
        let pinSlot = BarLayoutConstants.pinIconSlot(for: density)
        let runningSlot = pinSlot
        let separator = !content.pinnedRunningStates.isEmpty && runningCount > 0 ? CGFloat(7) : 0

        return FoldedStackLayout.width(
            count: stackedPinCount,
            isExpanded: false,
            iconSlot: pinSlot,
            foldedStep: BarLayoutConstants.pinFoldedStep(for: density)
        ) + CGFloat(inlinePinCount) * pinSlot
            + FoldedStackLayout.width(
                count: stackedRunningCount,
                isExpanded: false,
                iconSlot: runningSlot,
                foldedStep: BarLayoutConstants.pinFoldedStep(for: density)
            ) + CGFloat(inlineRunningCount) * runningSlot
            + separator
    }

    private static func centralWidth(for density: BarDensity, content: Content) -> CGFloat {
        let pillsAreInWorkspace = content.showsWorkspaces
            && content.pillsFollowWorkspace
            && content.workspaces.contains(where: \.isVisible)

        if content.showsWorkspaces {
            var width = workspaceRowWidth(for: density, content: content)
            if !pillsAreInWorkspace, !content.pills.isEmpty {
                width += 16 + 1 + pillRowWidth(for: density, pills: content.pills)
            }
            return width + 10
        }

        if content.pills.isEmpty {
            return textWidth("No windows on this display", font: emptyFont) + 10
        }
        return pillRowWidth(for: density, pills: content.pills) + 10
    }

    private static func workspaceRowWidth(for density: BarDensity, content: Content) -> CGFloat {
        var width = content.workspaces.reduce(CGFloat(0)) { partialResult, workspace in
            partialResult + workspaceWidth(for: density, workspace: workspace, content: content)
        }
        var componentCount = content.workspaces.count

        if content.minimizedWindowCount > 0 {
            componentCount += 1
            let count = content.minimizedWindowCount
            width += 7 + 12 + 2 + 3
                + CGFloat(count) * BarLayoutConstants.workspaceIconSize
                + CGFloat(count - 1) * 3 + 7
        }
        if content.hasEmptyWorkspaceTarget {
            componentCount += 1
            width += BarLayoutConstants.workspaceGroupHeight
        }
        if componentCount > 1 {
            width += CGFloat(componentCount - 1) * BarLayoutConstants.workspaceGroupSpacing
        }
        return width
    }

    private static func workspaceWidth(
        for density: BarDensity,
        workspace: Workspace,
        content: Content
    ) -> CGFloat {
        let nameWidth = max(12, textWidth(workspace.name, font: workspaceFont)) + 2
        let isExpanded = content.pillsFollowWorkspace && workspace.isVisible
        let markWidth: CGFloat = workspace.isTilingEnabled == true
            ? BarLayoutConstants.workspaceTilingGlyphWidth + (isExpanded ? 5 : 3) - 1
            : 0
        if isExpanded {
            return 7 + markWidth + nameWidth + 5 + pillRowWidth(for: density, pills: content.pills) + 4
        }

        let count = max(0, workspace.windowCount)
        let iconsWidth = CGFloat(count) * BarLayoutConstants.workspaceIconSize
            + CGFloat(max(0, count - 1)) * 3
        return 7 + markWidth + nameWidth + (count > 0 ? 3 : 0) + iconsWidth + 7
    }

    private static func pillRowWidth(for density: BarDensity, pills: [Pill]) -> CGFloat {
        guard !pills.isEmpty else {
            return 0
        }

        let folded = density == .stacked
            ? FoldedStackLayout.foldedFlags(
                isFrontmost: pills.map(\.isFrontmost),
                isExpanded: false,
                foldsWithoutFocus: true
            )
            : pills.map { _ in false }
        let positions = FoldedStackLayout.runPositions(isFolded: folded)
        var width = pills.enumerated().reduce(CGFloat(0)) { partialResult, entry in
            let (index, pill) = entry
            let position = positions[index]
            let itemWidth = position == nil
                ? fullPillWidth(for: density, pill: pill)
                : BarLayoutConstants.workspaceIconSize + 10
            let negativeLeadingPadding = (position ?? 0) > 0 ? FoldedStackLayout.pillOverlap : 0
            return partialResult + itemWidth - negativeLeadingPadding
        }
        width += CGFloat(pills.count - 1) * (density == .compact ? 3 : 5)
        return width
    }

    private static func fullPillWidth(for density: BarDensity, pill: Pill) -> CGFloat {
        let contentSpacing: CGFloat = density == .compact ? 6 : 8
        let horizontalPadding: CGFloat = density == .compact ? 6 : 8
        let titleMaxWidth: CGFloat = density == .compact ? 90 : 140
        var width = BarLayoutConstants.workspaceIconSize + contentSpacing
            + min(titleMaxWidth, textWidth(pill.name, font: pillFont))

        if pill.badgeCount > 0 {
            let badgeText = pill.badgeCount > 99 ? "99+" : String(pill.badgeCount)
            let badgeWidth = max(18, textWidth(badgeText, font: badgeFont) + 12)
            width += contentSpacing + badgeWidth
        }
        return width + horizontalPadding * 2
    }

    private static func textWidth(_ text: String, font: NSFont) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }
}
