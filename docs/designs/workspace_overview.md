# Workspace overview

Status: implemented 2026-12-05 (plan: `docs/plans/workspace-overview.md`).

## Why

AeroSpace hides windows from other workspaces by parking them in a screen
corner, not with macOS Spaces. Mission Control therefore shows every window of
every workspace at once, very small. Turning on "Group windows by application"
makes them larger but loses which workspace each window is on. Mission Control
cannot know about AeroSpace workspaces, so no setting fixes this.

The user wants a view that shows windows at a readable size, grouped by
AeroSpace workspace, to find a window and jump to it.

## Goals

- One gesture opens a full-screen overview of the AeroSpace workspaces.
- Each window is readable: screenshot, app icon and title.
- Clicking a window focuses it (switching workspace); clicking a workspace
  header switches to that workspace.
- The same gesture, or Esc, closes it.

## Non-goals

- Live (video) thumbnails.
- Dragging windows between workspaces in the overview (the bar already does it).
- Replacing Mission Control entirely: it stays on the 4-finger down swipe.

## Anti-goals

- The gesture doing nothing. If OpenBoringBar is not running, Swipes falls back
  to Mission Control.
- Stealing focus or reordering windows just by opening and closing the overview.

## Approaches

1. **Distributed notification from Swipes (chosen).** Swipes posts
   `io.github.ansgomez.OpenBoringBar.toggleOverview` on
   `DistributedNotificationCenter`; OpenBoringBar observes it. Fast, does not
   activate an app, no URL scheme to register.
2. URL scheme (`openboringbar://overview`). Works too, but `open` activates the
   app and is slower; rejected.
3. AeroSpace key binding. Not what the user asked for (they want the trackpad
   gesture via their Swipes app); rejected.

## Design

### Swipes (separate trackpad gesture app)

- 4 fingers up: if OpenBoringBar (bundle ID `com.openboringbar.app`) is
  running, post the toggle notification; otherwise open Mission Control.
- 4 fingers down: Mission Control (unchanged).
- 3 fingers up or down: Show Desktop (unchanged).
- Status menu text updated to match.

### OpenBoringBar

- Listens for the toggle notification on the main thread.
- On open, reads AeroSpace state fresh (`fetchStateNow`), then shows one
  borderless, non-activating full-screen panel per display above other windows.
- The panel background is the display's desktop picture, blurred and dimmed
  and fully opaque, so the windows behind it don't add clutter (Mission Control
  moves windows aside; only the Dock can do that).
- Each panel shows that display's workspaces that have windows, plus its
  visible workspace (highlighted), as a grid of tiles in workspace order.
- Each tile lists its windows: a screenshot taken at open time (existing
  window preview code, existing Screen Recording permission), app icon and
  title. Minimized windows (known from the bar's minimized list) show a dimmed
  app icon.
- Clicking a window: close the overview, focus the window through AeroSpace
  (`focus --window-id`; for minimized windows, the existing restore path).
- Clicking a tile header: close, `workspace <name>`.
- Esc, a click on empty space, or the toggle notification close it.
- Tile ordering and grid sizing live in a pure layout type with unit tests.

## Left to the builder

- Exact grid metrics, colors and fonts (follow the bar's existing style).
- Whether screenshots load asynchronously after the panel appears (preferred
  if capture is slow).
