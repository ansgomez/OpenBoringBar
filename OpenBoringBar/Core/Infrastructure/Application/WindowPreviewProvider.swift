import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

protocol WindowPreviewProviding {
    func fetchWindowPreviews(
        for processID: pid_t,
        displayID: CGDirectDisplayID
    ) -> [AppWindowPreviewItem]

    func activateWindow(
        windowID: CGWindowID,
        processID: pid_t
    ) -> Bool

    /// On-screen, normal-layer windows of the process, front-to-back.
    /// Pass `nil` for `displayID` to include every display.
    func orderedWindowIDs(
        for processID: pid_t,
        displayID: CGDirectDisplayID?
    ) -> [CGWindowID]

    /// Window IDs and titles on `displayID`, left to right. No screenshots.
    func windowTitles(
        for processID: pid_t,
        displayID: CGDirectDisplayID
    ) -> [(windowID: CGWindowID, title: String)]

    /// Screenshot of one window, wherever it is (also off screen). Nil when
    /// macOS returns nothing useful.
    func windowImage(windowID: CGWindowID) -> CGImage?
}

final class WindowPreviewProvider: WindowPreviewProviding {
    func windowImage(windowID: CGWindowID) -> CGImage? {
        // Nominal (1x) resolution: overview cards are small, and Retina
        // captures of many windows would hold hundreds of MB.
        guard let image = CGWindowListCreateImage(
            .null,
            .optionIncludingWindow,
            windowID,
            [.nominalResolution, .boundsIgnoreFraming]
        ), image.width > 1, image.height > 1 else {
            return nil
        }
        return Self.downsampled(image, maxDimension: 960)
    }

    /// Overview cards are at most a few hundred points wide; keeping full-size
    /// captures of every window would hold hundreds of MB.
    private static func downsampled(_ image: CGImage, maxDimension: Int) -> CGImage {
        let size = WorkspaceOverviewBuilder.thumbnailSize(
            width: image.width, height: image.height, maxDimension: maxDimension
        )
        guard size.width < image.width || size.height < image.height,
              let context = CGContext(
                  data: nil,
                  width: size.width,
                  height: size.height,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              ) else {
            return image
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: size.width, height: size.height))
        return context.makeImage() ?? image
    }

    func windowTitles(
        for processID: pid_t,
        displayID: CGDirectDisplayID
    ) -> [(windowID: CGWindowID, title: String)] {
        guard let windowList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        let displayBounds = CGDisplayBounds(displayID)
        let appName = NSRunningApplication(processIdentifier: processID)?.localizedName ?? "Window"
        var windows: [(windowID: CGWindowID, title: String?, frame: CGRect)] = []

        for windowInfo in windowList {
            guard let ownerPIDNumber = windowInfo[kCGWindowOwnerPID as String] as? NSNumber,
                  pid_t(ownerPIDNumber.int32Value) == processID,
                  let windowIDNumber = windowInfo[kCGWindowNumber as String] as? NSNumber else {
                continue
            }

            if let layerNumber = windowInfo[kCGWindowLayer as String] as? NSNumber,
               layerNumber.intValue != 0 {
                continue
            }

            if let alphaNumber = windowInfo[kCGWindowAlpha as String] as? NSNumber,
               alphaNumber.doubleValue <= 0 {
                continue
            }

            guard let boundsDictionary = windowInfo[kCGWindowBounds as String] as? NSDictionary,
                  let windowBounds = CGRect(dictionaryRepresentation: boundsDictionary),
                  !windowBounds.isEmpty,
                  displayBounds.intersects(windowBounds) else {
                continue
            }

            let title = (windowInfo[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            windows.append((CGWindowID(windowIDNumber.uint32Value), title, windowBounds))
        }

        windows.sort { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX {
                return lhs.frame.minX < rhs.frame.minX
            }
            if lhs.frame.minY != rhs.frame.minY {
                return lhs.frame.minY > rhs.frame.minY
            }
            return lhs.windowID < rhs.windowID
        }

        return windows.enumerated().map { index, window in
            if let title = window.title, !title.isEmpty {
                return (window.windowID, title)
            }
            return (window.windowID, "\(appName) \(index + 1)")
        }
    }

    func orderedWindowIDs(
        for processID: pid_t,
        displayID: CGDirectDisplayID?
    ) -> [CGWindowID] {
        // CGWindowListCopyWindowInfo returns windows in front-to-back order.
        guard let windowList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        let displayBounds = displayID.map(CGDisplayBounds)

        return windowList.compactMap { windowInfo in
            guard let ownerPIDNumber = windowInfo[kCGWindowOwnerPID as String] as? NSNumber,
                  pid_t(ownerPIDNumber.int32Value) == processID,
                  let windowIDNumber = windowInfo[kCGWindowNumber as String] as? NSNumber else {
                return nil
            }

            if let layerNumber = windowInfo[kCGWindowLayer as String] as? NSNumber,
               layerNumber.intValue != 0 {
                return nil
            }

            if let alphaNumber = windowInfo[kCGWindowAlpha as String] as? NSNumber,
               alphaNumber.doubleValue <= 0 {
                return nil
            }

            guard let boundsDictionary = windowInfo[kCGWindowBounds as String] as? NSDictionary,
                  let windowBounds = CGRect(dictionaryRepresentation: boundsDictionary),
                  !windowBounds.isEmpty else {
                return nil
            }

            if let displayBounds, !displayBounds.intersects(windowBounds) {
                return nil
            }

            return CGWindowID(windowIDNumber.uint32Value)
        }
    }

    func fetchWindowPreviews(
        for processID: pid_t,
        displayID: CGDirectDisplayID
    ) -> [AppWindowPreviewItem] {
        guard let windowList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        let displayBounds = CGDisplayBounds(displayID)
        let appName = NSRunningApplication(processIdentifier: processID)?.localizedName ?? "Window"
        var rawPreviews: [RawWindowPreview] = []

        for windowInfo in windowList {
            guard let ownerPIDNumber = windowInfo[kCGWindowOwnerPID as String] as? NSNumber,
                  pid_t(ownerPIDNumber.int32Value) == processID,
                  let windowIDNumber = windowInfo[kCGWindowNumber as String] as? NSNumber else {
                continue
            }

            if let layerNumber = windowInfo[kCGWindowLayer as String] as? NSNumber,
               layerNumber.intValue != 0 {
                continue
            }

            if let alphaNumber = windowInfo[kCGWindowAlpha as String] as? NSNumber,
               alphaNumber.doubleValue <= 0 {
                continue
            }

            guard let boundsDictionary = windowInfo[kCGWindowBounds as String] as? NSDictionary,
                  let windowBounds = CGRect(dictionaryRepresentation: boundsDictionary),
                  !windowBounds.isEmpty,
                  displayBounds.intersects(windowBounds) else {
                continue
            }

            let windowID = CGWindowID(windowIDNumber.uint32Value)
            guard let image = CGWindowListCreateImage(
                .null,
                .optionIncludingWindow,
                windowID,
                [.bestResolution, .boundsIgnoreFraming]
            ) else {
                continue
            }

            let windowTitle = (windowInfo[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            rawPreviews.append(
                RawWindowPreview(
                    windowID: windowID,
                    title: windowTitle,
                    frame: windowBounds,
                    image: image
                )
            )
        }

        rawPreviews.sort { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX {
                return lhs.frame.minX < rhs.frame.minX
            }

            if lhs.frame.minY != rhs.frame.minY {
                return lhs.frame.minY > rhs.frame.minY
            }

            return lhs.windowID < rhs.windowID
        }

        return rawPreviews.enumerated().map { index, preview in
            let resolvedTitle: String
            if let title = preview.title, !title.isEmpty {
                resolvedTitle = title
            } else {
                resolvedTitle = "\(appName) \(index + 1)"
            }

            return AppWindowPreviewItem(
                windowID: preview.windowID,
                title: resolvedTitle,
                image: preview.image
            )
        }
    }

    func activateWindow(
        windowID: CGWindowID,
        processID: pid_t
    ) -> Bool {
        guard let app = NSRunningApplication(processIdentifier: processID),
              !app.isTerminated else {
            return false
        }

        let requestAccepted: Bool
        if #available(macOS 14.0, *) {
            NSApp.activate()
            NSApp.yieldActivation(to: app)
            requestAccepted = app.activate(from: .current, options: [.activateAllWindows])
        } else {
            NSApp.activate(ignoringOtherApps: true)
            requestAccepted = app.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        }

        guard AXIsProcessTrusted() else {
            return requestAccepted
        }

        let appElement = AXUIElementCreateApplication(processID)
        guard let windows = AXElementInspector.windows(from: appElement),
              !windows.isEmpty else {
            return requestAccepted
        }

        // Exact match by window number first. The title/frame heuristic below
        // cannot pick a minimized window when titles are unavailable (no Screen
        // Recording permission), because it penalizes minimized windows.
        let exactWindow = windows.first { AXElementInspector.windowID(of: $0) == windowID }
        guard let targetWindow = exactWindow ?? bestMatchingWindow(
            from: windows,
            descriptor: activationDescriptor(for: windowID, processID: processID)
        ) else {
            return requestAccepted
        }

        _ = AXUIElementSetAttributeValue(
            targetWindow,
            AXAttributeName.minimized,
            kCFBooleanFalse
        )

        let raiseResult = AXUIElementPerformAction(
            targetWindow,
            kAXRaiseAction as CFString
        )
        let focusResult = AXUIElementSetAttributeValue(
            appElement,
            AXAttributeName.focusedWindow,
            targetWindow
        )

        return requestAccepted || raiseResult == .success || focusResult == .success
    }

    private func activationDescriptor(
        for windowID: CGWindowID,
        processID: pid_t
    ) -> WindowActivationDescriptor? {
        guard let windowList = CGWindowListCopyWindowInfo(
            [.optionIncludingWindow],
            windowID
        ) as? [[String: Any]] else {
            return nil
        }

        for windowInfo in windowList {
            guard let ownerPIDNumber = windowInfo[kCGWindowOwnerPID as String] as? NSNumber,
                  pid_t(ownerPIDNumber.int32Value) == processID,
                  let windowIDNumber = windowInfo[kCGWindowNumber as String] as? NSNumber,
                  CGWindowID(windowIDNumber.uint32Value) == windowID else {
                continue
            }

            guard let boundsDictionary = windowInfo[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: boundsDictionary),
                  !frame.isEmpty else {
                continue
            }

            let title = (windowInfo[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return WindowActivationDescriptor(
                title: title,
                frame: frame
            )
        }

        return nil
    }

    private func bestMatchingWindow(
        from windows: [AXUIElement],
        descriptor: WindowActivationDescriptor?
    ) -> AXUIElement? {
        guard let descriptor else {
            return windows.first(where: { !AXElementInspector.isWindowMinimized($0) }) ?? windows.first
        }

        var bestMatch: (window: AXUIElement, score: CGFloat)?

        for window in windows {
            guard let frame = AXElementInspector.frame(of: window) else {
                continue
            }

            let title = AXElementInspector.stringAttributeValue(
                of: AXAttributeName.title,
                from: window
            )?.trimmingCharacters(in: .whitespacesAndNewlines)

            var score = frameDistance(from: frame, to: descriptor.frame)

            if let descriptorTitle = descriptor.title,
               !descriptorTitle.isEmpty {
                if title == descriptorTitle {
                    score -= 8_000
                } else if title?.localizedCaseInsensitiveContains(descriptorTitle) == true {
                    score -= 4_000
                }
            }

            if AXElementInspector.isWindowMinimized(window) {
                score += 12_000
            }

            if let currentBest = bestMatch {
                if score < currentBest.score {
                    bestMatch = (window, score)
                }
            } else {
                bestMatch = (window, score)
            }
        }

        return bestMatch?.window
            ?? windows.first(where: { !AXElementInspector.isWindowMinimized($0) })
            ?? windows.first
    }

    private func frameDistance(from lhs: CGRect, to rhs: CGRect) -> CGFloat {
        abs(lhs.midX - rhs.midX)
            + abs(lhs.midY - rhs.midY)
            + abs(lhs.width - rhs.width)
            + abs(lhs.height - rhs.height)
    }
}

private struct RawWindowPreview {
    let windowID: CGWindowID
    let title: String?
    let frame: CGRect
    let image: CGImage
}

private struct WindowActivationDescriptor {
    let title: String?
    let frame: CGRect
}
