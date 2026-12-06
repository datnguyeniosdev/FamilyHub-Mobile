# AGENTS.md

Project rules for any coding agent. `CLAUDE.md` holds the product rules (in-place actions, commands, language). This file
adds the UI standard below; nothing in it replaces those rules.

## Mandatory Adaptive UI standard

All UI implementation, modification, refactoring and review MUST comply with
[`docs/design/Family_Hug_Adaptive_UI_Engineering_Spec.md`](docs/design/Family_Hug_Adaptive_UI_Engineering_Spec.md).
Platform decisions and known limits: [`docs/adr/0007-adaptive-navigation-policy.md`](docs/adr/0007-adaptive-navigation-policy.md),
[`docs/design/device-capability-report.md`](docs/design/device-capability-report.md).

Every new screen and reusable component MUST support: constraint-based layout; horizontal and vertical navigation where
applicable; iPhone Duo reserved regions; Android foldable display features; safe areas and keyboard insets; Standard,
Senior and Kids themes; dynamic text scaling; accessibility semantics; state continuity across window changes.

- Navigation actions use the semantic components in `packages/design_system/lib/src/navigation/`
  (`AppNavigationButton`, `AppToolbar`, the bar variants). Do not write per-screen navigation button styles.
- Geometry comes from `AdaptiveLayoutContext` / `ReservedRegionResolver`
  (`packages/design_system/lib/src/adaptive/`). Do not hardcode device models, do not infer hardware from aspect ratio.
- UI review checks compact, expanded, landscape, foldable and large-text configurations.
- A UI task is not complete without test evidence and documented limitations. Do not claim device support that was not
  run on that device.
