# Skill: Manual Regression

Run these scenarios after successful build.

## 1) Permission Setup Flow

- Launch app with missing permissions.
- Verify onboarding/setup UI appears.
- Grant required permissions and confirm app transitions to running state.

## 2) Multi-Display Bar Create/Remove

- Attach two or more displays.
- With Show Bar On set to Every Display, confirm each display has a bottom bar.
- Choose Main Display Only and confirm only the primary display keeps its bar;
  the other panel disappears and no longer reserves bottom-window space.
- Disconnect/reconnect displays and confirm bars are removed/recreated correctly,
  including moving the single bar if the primary display changes. Restore Every
  Display and confirm both bars return. Relaunch and verify the setting persists.

## 3) App Switch From Capsule

- Open several apps.
- Click capsule items from the bar.
- Verify frontmost app switches correctly and consistently.

## 4) Start Menu

- Click the Start button at the far left.
- Launch an app from Frequently Used and one from All Applications; verify
  it opens with focus.
- Right-click an app icon on the bar, choose Add to Start Menu, and verify it
  appears under Favorites; remove it again.
- Open a folder under Folders and under Applications Folder.

## 5) Bottom Guard Behavior

- Bring frontmost windows to the lower screen edge.
- Verify guard behavior prevents unintended overlap/conflict with bar.

## 6) Pinned And Running Apps

- Pin an app, quit it, and verify its icon remains inline in Normal and
  Compact, then joins the pin stack in Stacked.
- Rest the pointer on a stack; verify it unfolds and folds when the pointer
  leaves the pin strip.
- Launch an app that is not pinned; verify its icon appears after the pins
  and leaves when the app quits.
- With Adaptive Layout on, start with a few icons and short pills, then add
  windows and pins. Verify content stays full until needed, progresses through
  Normal, Compact and Stacked, and adapts independently on each display.
- Turn Adaptive Layout off. For each density picker, try Normal, Compact and
  Stacked. Verify the settings persist, the two stacks expand independently,
  and pin reorder commands work only on pinned apps.
- For App Pill Layout, verify Compact shortens titles and Stacked folds pills
  even when no window is focused. Hover to expand and verify every pill action.
- With several pills in one workspace, move across the expanded row and briefly
  leave and re-enter it. Verify it does not collapse during those transitions,
  every deeper pill remains clickable, and a longer exit folds it again.

## 7) Workspace Groups (with AeroSpace)

- Click a workspace group, then an icon in another group; verify the switch
  and the focus.
- With three windows on a workspace, verify Normal and Compact keep every
  pill full. In Stacked, only the focused window has a full pill; resting on
  a folded pill unfolds them.
- Minimize a window; verify its icon appears in the "–" group at once. Click
  it and verify the window returns on the current workspace.
- Drag a pill onto another workspace group and onto the "–" group.

## 8) Documentation Images

- After a visual change, run `./scripts/render-screenshots.sh` and look at
  the images in `docs/screenshots`.

## Regression Notes Template

- Build command and result.
- Devices/displays used.
- Scenario-by-scenario pass/fail.
- Any flaky or uncertain behavior with reproduction steps.
