# Navigation Component Inventory (audit, V3 Cupertino adaptive spec)

Audited on Flutter 3.38.5. Source: grep over `apps/family_hug/lib` and `packages/design_system/lib`. Status: audit only, nothing converted yet.

## Findings
- No `Cupertino*` widget is used anywhere. Navigation is Material (`AppBar`, `NavigationRail`, `IconButton`, `SegmentedButton`, `showDialog`).
- `PageScaffold` (`shared/page.dart`) is the nearest thing to a shared header: 9 feature files use it. Another 19 `Scaffold(` call sites build their own headers.
- Router (`app/router.dart`, GoRouter) has no `pageBuilder`: every route uses the platform default transition. Keep GoRouter; only add page builders.
- Design system has no `navigation/` or `controls/` folder; only components (buttons, cards, icons).
- Adaptive layer already exists in `shared/adaptive.dart`: `WindowClass`, `SplitView` (hinge-aware), `foldOf`, `tabletopFold`, `BackOnRight`. `AuthSplit` (`features/auth/auth_split.dart`) is the only fold-aware screen wrapper. Extend these; do not duplicate.

## Inventory
| Screen / place | Current | Role | Required replacement | Adaptive | A11y |
|---|---|---|---|---|---|
| `app/shell.dart` AppShell | `NavigationRail` / `AppTabBar`, per width | Root tabs (Home, Routines, Family, Settings) | `AppTabBar` (Cupertino-style) + `AppNavigationRail` + sidebar | compact bottom bar, medium rail, expanded rail/sidebar, fold: pane-aware | selected state, 48/64 targets, labels |
| `shared/page.dart` PageScaffold | Material `AppBar`, back via `automaticallyImplyLeading`, `BackOnRight` hack | Inline title (secondary screens) | `AppInlineTitleBar` + `AppBackButton` | back side per posture; avoid hinge | label, 48 target, RTL arrow |
| Home (member) `home_screen.dart` | bare `Scaffold`, `HeaderActions` | Focused member header | `FocusedMemberHeader` (minimal) | tabletop split already done | Senior 64 |
| Check-in focused `checkin_screen.dart` | `AppBar` + `leading` | Focused header | same | - | - |
| Family list/admin `admin_screens.dart` | `Scaffold` + `AppBar`, `SegmentedButton<_Filter>` | Root large title + filter | `AppLargeTitleBar` (sliver), `AppSegmentedControl` | list/detail via `SplitView` | - |
| Members `members_screens.dart` | `Scaffold`+`AppBar`, `PageScaffold`, `IconButton` | Root + detail | large title + inline title; Edit/More in `AppToolbar` | `SplitView` | - |
| Routines `schedules_screens.dart` | `AppBar`, `SegmentedButton<ScheduleFilter>`, `showDialog` | Root large title + filter; editor modal | large title; `AppModalHeader` (Close/Cancel + Save/Done, unsaved guard); `AppAlertDialog` | `SplitView` | - |
| History/Inbox `activity_screens.dart` | `AppBar` x3, `PageScaffold` | Large/inline | `AppLargeTitleBar` / inline | - | - |
| Settings `settings_screens.dart` | `PageScaffold`, `IconButton` x2, `showDialog` x2 | Root + secondary | large title root; inline children; `AppSwitch`, action sheet | - | - |
| Family setup `setup_screens.dart` | `PageScaffold` | Flow (set up) | modal/inline header | - | - |
| Pairing `pairing_screens.dart` | `PageScaffold` | Back or Close + Help | `AppModalHeader` | - | - |
| Emergency `emergency_screen.dart` | `PageScaffold` | Close | close button | - | - |
| Auth `auth_screens.dart` | bare `Scaffold`, `PageScaffold`, `AuthSplit` | Setup flow | inline header; back on right in two-pane | `AuthSplit` | - |
| `shared/inbox_bell.dart`, `shared/mode_button.dart`, debug panel | bare `IconButton` | Notifications / mode switch | `AppNavigationButton(role: notifications)` | - | badge label |

## Not yet decided (need the owner)
- Back button side in two-pane: currently right side of the form pane (read from "back on the right when open"). Confirm.
- iOS-only vs shared look: spec allows Android to share the visual language; Material ripple replaced by pressed-opacity everywhere?
- Liquid-Glass-like material: spec says optional. Default off.
