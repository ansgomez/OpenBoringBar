# Adaptive Layout and Display Visibility

## Current state

- Each display gets its own panel and `DisplayState`, with widths derived from
  that display's frame.
- Pins, running icons, and pills have independent Normal, Compact, and Stacked
  settings. Horizontal scroll views absorb overflow instead of reducing the
  content's width automatically.
- Normal and Compact pill rows still fold unfocused windows when workspace
  pills are enabled.
- The working tree already contains the manual-density work. The hover fix is
  committed on the base branch; this feature branch preserves both.

## Design decisions

1. Adaptive layout is a persisted global setting, on by default. The existing
   manual density pickers remain available when adaptive layout is disabled.
2. A pure sizing policy evaluates the whole bar independently for each display.
   It chooses Normal when the full content fits, Compact when only that fits,
   and Stacked otherwise. It accounts for pins, running icons, pills,
   workspaces, minimized windows, folders, stats, spacing, and title widths.
3. Adaptive Normal and Compact rows keep every icon and pill full. Only
   Stacked folds them. Existing scroll views remain the final fallback when
   even Stacked cannot fit, and hover expansion keeps its current behavior.
4. A separate persisted panel-visibility setting offers Every Display and Main
   Display Only. Main means the primary screen reported first by macOS (the
   display with the menu bar), matching the existing pin behavior.
5. Display filtering lives in `DisplayPanelController`, so hiding a panel also
   closes previews, cancels transitions, and releases its reserved bottom
   space. Reconnecting or reassigning displays re-evaluates the primary screen.

## Features

1. **Adaptive horizontal layout**
   - Add the testable sizing policy and its width models.
   - Wire per-display results into the panel and bar views.
   - Add the adaptive toggle, disable manual density pickers while active, and
     refresh when folder content changes.
   - Add unit tests for full, compact, stacked, per-display, and overflow cases.
   - Run `./scripts/bootstrap.sh`, then adversarially review the feature diff.

2. **Configurable display visibility**
   - Add the persisted Every Display / Main Display Only setting and menu.
   - Filter panel states using the current primary display and exercise the
     existing removal cleanup.
   - Add unit tests for filtering, primary-display changes, and single-display
     setups.
   - Run `./scripts/bootstrap.sh`, then adversarially review the feature diff.

3. **Final validation**
   - Re-run the full gate, inspect documentation and generated files, and
     install the validated app for manual use.
   - Record any checks that require physical displays or pointer interaction.

## Validation log

- Adaptive layout: `./scripts/bootstrap.sh` passed 127 tests. Adversarial
  review found no concrete defects. Live SwiftUI measurement checks matched
  the policy for full pills, folded negative spacing, and empty workspaces.
  No findings were deferred.
- Display visibility: adversarial review found that restoring Main Display
  Only at launch could leave the bottom guard's default 44 pt reservation on a
  secondary display because no panel existed to trigger cleanup. The controller
  now posts zero for every hidden state, with a regression test identifying
  hidden screens before panel creation. The full gate passed 132 tests after
  the fix. No other findings remain; no findings were deferred.
- Final gate: 132 tests passed. Fake-data screenshots were regenerated and
  inspected. The installed app passed a real single-display persistence and
  panel-count smoke test, with the original setting restored.
- Follow-up: only one physical display was connected, so the two-display
  connect/disconnect and primary-display migration scenarios still need a
  hardware check. Automated pointer interaction remains unavailable because
  the terminal does not have Accessibility permission.

No feature commit will be created unless explicitly requested.
