# Workspace Overview Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A 4-finger swipe up (Swipes app) toggles a full-screen OpenBoringBar overview of AeroSpace workspaces with window screenshots; click to jump.

**Architecture:** Swipes posts a distributed notification; OpenBoringBar's `AppRuntimeCoordinator` observes it and toggles a `WorkspaceOverviewController` (DisplayBar) that shows one non-activating panel per screen. A pure `WorkspaceOverviewBuilder` (Bar) turns AeroSpace state plus minimized windows into tiles per screen; `BarManager` exposes tiles, screenshots and the jump actions it already has.

**Tech Stack:** Swift 5, SwiftUI + AppKit, XCTest (OpenBoringBar); Swift 6 package, Swift Testing (Swipes).

**Spec:** `docs/designs/workspace_overview.md`

## Global Constraints

- Notification name: `io.github.ansgomez.OpenBoringBar.toggleOverview` (DistributedNotificationCenter, `deliverImmediately: true`).
- OpenBoringBar bundle ID: `com.openboringbar.app`.
- 4 fingers up → overview (Mission Control if OpenBoringBar is not running); 4 fingers down → Mission Control; 3 fingers → Show Desktop.
- Opening/closing must not activate OpenBoringBar or reorder other windows (`.nonactivatingPanel`).
- Screenshots are taken once at open time, never streamed.
- Follow `.agents/rules/`: one primary type per file, models in `Core/Domain/Models`, no AX/CGWindow code in `DisplayBar`, never edit `OpenBoringBar.xcodeproj` by hand (`pod install` regenerates it), run `./scripts/bootstrap.sh` after every code change, update `AGENTS.md` source layout for new files.
- Commit only when the user asks. Commits end with the session's Co-Authored-By / Claude-Session lines. Manual signing stays.
- Builds: OpenBoringBar via `./scripts/bootstrap.sh`; Swipes via `swift test` and `NO_OPEN=1 scripts/build.sh`.

## Review Focus

1. Windows parked by AeroSpace on hidden workspaces: `CGWindowListCreateImage` may return nil or a blank image → the window shows its app icon and title instead, never an empty card. (Task 3 manual check.)
2. AeroSpace not answering (empty state) → panels show "AeroSpace isn't responding" and still close on swipe/Esc, not an empty dark screen. (Task 2 test `testEmptyStateGivesNoTiles`; Task 4 message.)
3. A screen whose visible workspace has no windows → that tile still appears with "No windows". (Task 2 test.)
4. Swipe again while open, or two swipes in quick succession → toggles closed, never stacks two sets of panels. (Task 4 check.)
5. Window with empty title → card shows the app name. (Task 2 test.)

---

### Task 1: Swipes — 4 fingers up sends the overview toggle

Repo: `~/git/tools/Swipes`

**Files:**
- Modify: `Sources/SwipesCore/SwipeDetector.swift` (`Action`, `Gesture.action`)
- Modify: `Sources/Swipes/Dock.swift` (`perform`)
- Modify: `Sources/Swipes/AppDelegate.swift` (menu text)
- Modify: `Tests/SwipesCoreTests/SwipeDetectorTests.swift`
- Modify: `README.md`

**Interfaces:**
- Produces: `Action.workspaceOverview`; posts the notification from Global Constraints.

- [ ] **Step 1: Update the test** — in the existing action test, change to:

```swift
#expect(Gesture.fourUp.action == .workspaceOverview)
#expect(Gesture.fourDown.action == .missionControl)
```

- [ ] **Step 2: Run** `swift test` → FAIL (`workspaceOverview` not a member).
- [ ] **Step 3: Implement** `case workspaceOverview` in `Action`; `.fourUp → .workspaceOverview`, `.fourDown → .missionControl`. In `Dock.perform`, `.workspaceOverview`: if `NSRunningApplication.runningApplications(withBundleIdentifier: "com.openboringbar.app")` is non-empty, post the notification; else `perform(.missionControl)`.
- [ ] **Step 4: Menu and README** — menu lines `4 fingers ↑  Workspace Overview` and `4 fingers ↓  Mission Control`; README bullets to match, plus "falls back to Mission Control when OpenBoringBar isn't running".
- [ ] **Step 5: Run** `swift test` → PASS; `NO_OPEN=1 scripts/build.sh` → succeeds.

### Task 2: Overview models and builder (pure, tested)

Repo: `~/git/tools/OpenBoringBar`

**Files:**
- Create: `OpenBoringBar/Core/Domain/Models/OverviewWindow.swift`
- Create: `OpenBoringBar/Core/Domain/Models/OverviewTile.swift`
- Create: `OpenBoringBar/Core/Bar/WorkspaceOverviewBuilder.swift`
- Test: `OpenBoringBarTests/WorkspaceOverviewBuilderTests.swift`

**Interfaces:**
- Produces:

```swift
struct OverviewWindow: Identifiable, Hashable {
    let id: CGWindowID
    let processID: pid_t?
    let bundleIdentifier: String?
    let appName: String
    let title: String          // never empty: falls back to appName
    let isMinimized: Bool
}
struct OverviewTile: Identifiable, Hashable {
    let workspace: String
    let isVisible: Bool        // shown on its screen now
    let windows: [OverviewWindow]
    var id: String { workspace }
}
enum WorkspaceOverviewBuilder {
    /// Tiles for the screen `screenNumber` (1-based, like AeroSpaceWorkspace.screenNumber).
    static func tiles(state: AeroSpaceState, minimized: [MinimizedWindow],
                      lastKnownWorkspace: [CGWindowID: String], screenNumber: Int) -> [OverviewTile]
    /// Columns and rows for `count` items: columns = ceil(sqrt(count)), rows = ceil(count / columns); (0,0) for 0.
    static func grid(count: Int) -> (columns: Int, rows: Int)
}
```

Rules for `tiles`: workspaces whose `screenNumber` equals `screenNumber` (a nil `screenNumber` counts as screen 1), in AeroSpace order; keep a workspace if it has windows (AeroSpace windows on it, or minimized windows whose `lastKnownWorkspace` is it) or `isVisible`. Within a tile, AeroSpace windows in state order, then minimized ones. Minimized windows with no known workspace go to the screen's visible tile. Empty `state.workspaces` → `[]`.

- [ ] **Step 1: Write failing tests** (helpers build `AeroSpaceState` / `MinimizedWindow` values):
  - `testKeepsWorkspacesWithWindowsAndTheVisibleOneInOrder`: workspaces 1(vis, empty),2(win),3(empty),5(win) on screen 1 → `["1","2","5"]`.
  - `testOnlyThisScreensWorkspaces`: ws 1 on screen 1, ws 2 (with window) on screen 2 → screen 2 gives `["2"]`.
  - `testMinimizedWindowGoesToLastKnownWorkspaceAfterTiledOnes`: ws 3 has window 10; minimized 11 last seen on 3; ws 4 empty but minimized 12 last seen there → tile 3 ids `[10, 11]`, `windows.last!.isMinimized == true`, tile 4 present with `[12]`.
  - `testMinimizedWithoutKnownWorkspaceJoinsVisibleTile`.
  - `testEmptyTitleFallsBackToAppName`: window title `""`, app `"Arc"` → `title == "Arc"`.
  - `testEmptyStateGivesNoTiles`: `.empty` → `[]`.
  - `testGrid`: `0→(0,0)`, `1→(1,1)`, `2→(2,1)`, `3→(2,2)`, `5→(3,2)`, `9→(3,3)`, `10→(4,3)`.
- [ ] **Step 2: Run** `./scripts/bootstrap.sh` → test target fails to compile (types missing).
- [ ] **Step 3: Implement** the two models and the builder.
- [ ] **Step 4: Run** `./scripts/bootstrap.sh` → build and all tests PASS.

### Task 3: BarManager overview API and window screenshot

**Files:**
- Modify: `OpenBoringBar/Core/Infrastructure/Application/WindowPreviewProvider.swift` (protocol + impl)
- Modify: `OpenBoringBar/Core/Bar/BarManager.swift`
- Modify: any test double conforming to `WindowPreviewProviding` (grep the tests)

**Interfaces:**
- Consumes: `WorkspaceOverviewBuilder.tiles`, `OverviewTile`, `OverviewWindow`.
- Produces on `WindowPreviewProviding`: `func windowImage(windowID: CGWindowID) -> CGImage?` — `CGWindowListCreateImage(.null, .optionIncludingWindow, id, [.bestResolution, .boundsIgnoreFraming])`; returns nil for a 1×1 or smaller image.
- Produces on `BarManager` (main actor):
  - `func overviewTiles(screenNumber: Int) -> [OverviewTile]` — fresh `currentAeroSpaceState()`, `MinimizedWindowProvider.minimizedWindows()`, `workspaceManager.lastKnownWorkspaceByWindowID`.
  - `func overviewImage(windowID: CGWindowID) -> CGImage?` — callable off the main thread (pure provider call).
  - `func openOverviewWindow(_ window: OverviewWindow)` — minimized with `processID` → `restoreMinimizedWindow(processID:windowID:)`; else `focusAeroSpaceWindow(window.id)`.
  - existing `switchToWorkspace(_:)` for headers.

- [ ] **Step 1: Implement** the protocol method, impl, test-double stub (`nil`), and the three `BarManager` methods.
- [ ] **Step 2: Run** `./scripts/bootstrap.sh` → PASS.
- [ ] **Step 3: Manual check** (Review Focus 1): in a scratch Swift script or a debug print, call `CGWindowListCreateImage` for a window on a hidden AeroSpace workspace (`aerospace list-windows --all`) and note whether it returns real content. Record the result in the PR notes; Task 4's placeholder covers the nil case either way.

### Task 4: Overview panels and view

**Files:**
- Create: `OpenBoringBar/Core/DisplayBar/WorkspaceOverviewPanel.swift` (NSPanel subclass)
- Create: `OpenBoringBar/Core/DisplayBar/WorkspaceOverviewView.swift` (SwiftUI)
- Create: `OpenBoringBar/Core/DisplayBar/WorkspaceOverviewController.swift`

**Interfaces:**
- Consumes: Task 3's `BarManager` methods; `WorkspaceOverviewBuilder.grid(count:)`.
- Produces: `@MainActor final class WorkspaceOverviewController { init(barManager: BarManager); var isOpen: Bool { get }; func toggle(); func close() }`.

Behavior:
- `WorkspaceOverviewPanel`: borderless, `.nonactivatingPanel`, `canBecomeKey` true, `canBecomeMain` false, level `.popUpMenu`, `collectionBehavior [.canJoinAllSpaces, .fullScreenAuxiliary]`, translucent dark background, `keyDown` Esc (keyCode 53) calls a `onEscape` closure.
- `toggle()`: if open → `close()`; else for each `NSScreen.screens` (index i → screenNumber i+1) build tiles, create a panel covering `screen.frame`, `makeKeyAndOrderFront` the one under the mouse, `orderFrontRegardless` the rest. Never two sets of panels (Review Focus 4).
- View: header per tile (`workspace` name, accent outline when `isVisible`), cards laid out with `grid(count:)` for tiles and for windows inside a tile. Card = screenshot (aspect-fit) or, when nil / minimized, the app icon (`NSWorkspace.shared.icon` via bundle ID; minimized dimmed to 0.5) — plus the title, one line, truncated. Empty tile → "No windows". No tiles → centered "AeroSpace isn't responding" (Review Focus 2).
- Screenshots load after the panels appear: a background queue calls `barManager.overviewImage` per window and publishes to an `@MainActor` observable model; cards update as images arrive.
- Click card → `close()` then `barManager.openOverviewWindow`. Click header → `close()` then `switchToWorkspace`. Click background → `close()`.
- `close()` also runs on `NSApplication.didChangeScreenParametersNotification`.

- [ ] **Step 1: Implement** the three files.
- [ ] **Step 2: Run** `./scripts/bootstrap.sh` → PASS.

### Task 5: Wire the notification, docs, install, verify

**Files:**
- Modify: `OpenBoringBar/Core/Application/AppRuntimeCoordinator.swift`
- Modify: `AGENTS.md` (source layout: the 5 new files), `README.md` (feature line), `docs/designs/workspace_overview.md` (status: implemented)

**Interfaces:**
- Consumes: `WorkspaceOverviewController`.

- [ ] **Step 1: Wire** — in `startPanelsIfNeeded`, create the controller and observe the notification on `DistributedNotificationCenter.default()` (main queue) → `toggle()`; remove the observer and controller in `stopPanelsAndReset`.
- [ ] **Step 2: Docs** as listed.
- [ ] **Step 3: Run** `./scripts/bootstrap.sh` → PASS; `./scripts/install.sh` → installed and relaunched.
- [ ] **Step 4: Verify end to end** — `swift -e` / script posting the notification opens the overview; again closes it; 4-finger up opens it; 4-finger down opens Mission Control; quit OpenBoringBar → 4-finger up opens Mission Control. Check the five Review Focus items by hand and report results.
