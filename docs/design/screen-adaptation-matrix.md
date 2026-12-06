# Screen adaptation matrix

Layout rule (ADR 0007): compact = single pane + bottom tabs; wide (tablet, open Duo, open fold) = left rail + list and detail panes; a reported hinge is never crossed. Verified by eye on the iPhone Duo simulator (951x669, dark, Standard) for D01 and the sign-in screens; other rows by widget tests only. Not run: Senior/Kids on the Duo, RTL, large text on these screens, real hardware.

| ID | Screen | Compact (phone) | Open Duo (side strip) | Change made |
|---|---|---|---|---|
| E01 | Member Home | header buttons, tab bar | rail on the left; check-in, Call, SOS stay in one column | header buttons are `AppNavigationButton`; plain style follows theme accent |
| F01 | Focused check-in | `AppFocusedHeader`: Back only | same, one pane | Material `AppBar` and title removed |
| D01 | Caregiver dashboard | single column | list on the left, member detail on the right (no Back in the pane) | header buttons semantic; split threshold 680 pt |
| H02 | Routine editor | `AppModalHeader` Cancel; sticky Save; unsaved guard (now a Cupertino alert) | same | via `PageScaffold(cancelInstead)` |
| J02 | Emergency access | `AppInlineTitleBar` with Close | same | via `PageScaffold(closeInstead)` |

Also changed: `PageScaffold` (used by 9 files) now draws `AppInlineTitleBar` instead of a Material `AppBar`, so every screen using it moved too.
Known gaps: D02, Inbox, Pending and Family switch still have Material `AppBar`s (Phase 5); H02 keeps its bottom Save instead of Save in the header (repo rule: sticky Save); Home check-in diameter is 18 pt smaller in Senior on short phones to keep the taller header inside the screen.

Phase 5 additions: every screen now uses `ScreenFrame`/`PageScaffold` (no Material `AppBar` left in screens). Root tabs (History, Routines, Family) use `AppRootTitleBar`; pushed screens use `AppInlineTitleBar`. Confirm dialogs are `showAppConfirm` (Cupertino alert); filters use `AppSegmentedControl`; routine on/off uses `AppSwitch`; contact row actions and QR scan use semantic roles.
Still Material by design: bottom sheets (style picker, advanced options), time picker (platform picker), filter and choice chips, the Switches on member settings and privacy rows, the debug panel.
