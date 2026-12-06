# Native iOS port (SwiftUI, iOS 17+)

App: `native-apps/ios` (xcodegen `project.yml`; sources under `FamilyHug/`). Flutter app stays the reference: `apps/family_hug/lib/features/*`.
Rules that still apply: `docs/rules.md` (an action changes state in place, never shows success before the server accepted), `CLAUDE.md`.
Vietnamese is the UI source language.

## Foundation (do not edit from a feature)
- `Core/Session.swift`: `AppSession` (role, style, signedIn, hasFamily, familyId) and `UserRole` permissions.
- `Core/Routes.swift`: `Route` enum (every pushed screen), `Router`. Push with `@Environment(Router.self)`: `router.push(.memberStatus("ba"))`.
- `Core/RouteView.swift`: maps a `Route` to its screen. Each screen is a file in `Features/<Group>/` named in that switch.
- `Core/Components.swift`: `Page`, `SectionTitle`, `Card`, `SettingRow`, `AvatarView`, `EmptyState`, `UndoBanner`. `Theme/Tokens.swift`: `Brand` colours (light and dark), `PrimaryButtonStyle`, `SecondaryButtonStyle`, `UIStyle` (Standard, Senior, Kids; `@Environment(\.uiStyle)`).
- `Core/Environment.swift`: `AppEnvironment` with `session` and one store per feature. Read it with `@Environment(AppEnvironment.self) private var env`.
- `Core/Roster.swift`: `Demo.roster`, `Demo.families` (shared member identity).
- `Features/Shell/RootView.swift`: tabs by role (caregiver: Home/Routines/Family/Settings; member: Home/History/Settings; Senior and Kids have no bar).

## Per screen
Replace the stub file (same type name and init) with the real screen, port the matching Flutter screen's behaviour and copy (Vietnamese), keep roles/permissions, honest states, 48 pt targets (Senior 64), Dynamic Type, VoiceOver labels, light and dark. Feature data lives in that feature's `XStore` (in-memory demo mirroring the Flutter in-memory repository). Unit-test store logic in `FamilyHugTests/<Group>Tests.swift`.

## Build, test, screenshot
`native-apps/ios/build-check.sh <yourname> [test]` (own DerivedData, locked xcodegen). Open any screen for a screenshot: launch args `-fhRole admin|caregiver|guardian|viewer|member`, `-fhStyle standard|senior|kids`, `-fhOpen <route>[:id]` (names in `Route.fromArgument`), `-fhNoFamily`, `-fhRoute app`. Use your own simulator (`xcrun simctl create`), save PNGs to `docs/design/screenshots/native/<group>/`.
