# 0007 Adaptive navigation policy and geometry

Status: accepted (revised 2026-12-06). Hardware claims pending.

## Context
The adaptive spec (`docs/design/Family_Hug_Adaptive_UI_Engineering_Spec.md`) describes side controls on iPhone Duo.
The product owner reviewed that on the Duo simulator and decided: **no Duo-specific navigation bar**. An open Duo or
foldable behaves like a tablet or iPad in landscape: the window is split into panes.

## Decision
- Navigation is the ordinary one: bottom tab bar on compact, left rail on wider windows (extended with labels from 1100 pt).
  No side strip, no back button moved to an edge, no per-device bar.
- Wide windows split into list and detail. The test is usable pane width (list >= 280, detail >= 360, gutter), not device
  model and not aspect ratio. `SplitView.fits` is 680 pt of content width; list 340 pt.
- A hinge or fold reported by the OS (`MediaQuery.displayFeatures`) is cut out of the layout: panes never cross it
  (`ReservedRegionResolver`, `AdaptiveLayoutContext.resolve`, `SplitView`). Half-open horizontal fold: Home puts the
  check-in button below the fold.
- A detail pane shown inside the right-hand side has no Back (`embedded`); the list stays on the left.
- Sign-in screens on a wide window: form on the left, a self-playing preview of the app on the right (`AuthSplit`).
- Router, controllers and state are untouched; layout changes never recreate them.
- The earlier side-strip experiment (back and tabs on the right edge, `FH_FORCE_DUO_OPEN`) was removed.

## Consequences
The Duo simulator reports no `displayFeatures` and right safe inset 84 in landscape, so hinge handling is covered by
synthetic unit tests only. Real hardware is untested.
