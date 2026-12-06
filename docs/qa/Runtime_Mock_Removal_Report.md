# Runtime mock removal report (native iOS)

Audit 2026-12-06, read-only. Paths are under `native-apps/ios/FamilyHug/`. "Release?" = compiled into a Release build (no `#if DEBUG` around it). No `#Preview` or `PreviewProvider` exists in the app target (grep: 0), so previews are not a runtime risk.

## Status after the removal pass (2026-12-06, second pass)
Legend: **removed** = no longer compiled into Release; **DEBUG-only** = exists only in DEBUG builds (`-fhDemo`, tests); **open** = still there, with why. Release build verified: `xcodebuild -configuration Release` compiles, Release Info.plist has `FHApiBaseURL` empty and no `NSAppTransportSecurity`; `strings` on the Release binary finds no demo accounts, phones, codes or names.

| ID | Status | What changed / why |
|---|---|---|
| M-1 | removed | `APIConfig.live` is true unless DEBUG + `-fhDemo`; demo seeding happens only in `AppEnvironment.seedDemo()` (DEBUG). |
| M-2, M-2b | DEBUG-only | `AuthStore` accounts, pair codes, `peekCode`, `signIn(code:)`, `latency` are `#if DEBUG` and empty until `seedDemo()`. Release without a client: login/register/reset fail with "could not reach the server". |
| M-3, M-3b | removed / DEBUG-only | `MembersStore` starts empty (`init(roster: [])`), a failed refresh keeps the last server list or shows `loadError`; demo add/remove/setRole/pair/invite are DEBUG-only; `remind`, `transferOwnership`, `leaveFamily`, pairing, revoke return an error text without a client. |
| M-4 | DEBUG-only | `enum Demo` is inside `#if DEBUG`. |
| M-5 | DEBUG-only | `FamilyStore` demo tables behind `#if DEBUG` and `demoData` (off by default); empty dashboard otherwise; demo remind only with `demoData`, else `.failed`. |
| M-6 | DEBUG-only | `SchedulesStore.demo` is DEBUG-only, `init(items: [])`; save/remove/pause/skip without a server say "nothing was changed". |
| M-7 | removed | TransferOwner uses `members.all` + `MembersStore.transferOwnership` (server first, "handed over" only after 200); SosEscalation consent list from `members.all`; ProfileView and InviteMemberView family name from the live overview / members list; member Home "Call" and the W05 widget use the person's own first saved number (`SettingsStore.primary`). **Deviation:** the server's emergency-contacts have no phone field (`display_name`, `status` only), so they cannot be dialled; the local contact list (UserDefaults, typed by the person) is the only phone source. None = "Add number" button that opens Contacts. |
| M-8, M-8b | removed / DEBUG-only | `ActivityStore` starts empty; `seedDemo`, `transport`, demo helper are DEBUG-only. `sendSos` live = `SOSAPI.send`; `loadHelper` (GET helper-info) and `acknowledgeHelper` (POST acknowledge) are wired. |
| M-9 | removed | ProfileEditView -> `PATCH /me` (`AuthStore.updateName`), saved only after 200, errors shown in the form. Phone is kept on the phone only; the text key `phone_stays_on_this_phone` says so. |
| M-10 | removed / DEBUG-only | No default contacts (empty list; Emergency screen shows the add prompt). Demo roles/helpers DEBUG-only. Without a client delete-account, push token, policy, consent, helper calls return an error text. |
| M-11 | removed | `SetupStore.redeem` without a client returns false (error text); demo codes/create/peek/renew/revoke DEBUG-only; privacy export/leave/delete fall back to an error in Release. |
| M-12 | removed | `HelpModel` without a client is `.failed`; faking "sent" needs `demo: true` (DEBUG). The client is attached right before every send (no `.task` race). Settings > Emergency uses the same `HelpModel`. |
| M-13 | DEBUG-only | `InMemoryCheckInRepository` is `#if DEBUG`; `AppEnvironment` defaults to `HTTPCheckInRepository`; the watch app uses `UnavailableCheckInRepository` (always "try again") in Release. |
| M-14 | removed | `PlanLimits` has no constants: `plan`/`limits` are nil until `GET /subscriptions/entitlements` answers ("Loading plan..."); `max_members`, `max_families`, `history_days` (0 = unlimited) are shown as sent; the member pre-check runs only when `max_members` is present; `PLAN_LIMIT_REACHED` `details` (plan, max, used) become the popup text. |
| M-15 | removed | Widgets: AdminHome publishes only a loaded overview (`FamilyStore.hasData`), with the server read time as `familyUpdatedAt`; otherwise `WidgetPublisher.clearFamily()`; member Home clears the call keys when there is no number; sign-out clears everything (counts removed, not zeroed). |
| M-16 | removed | `AppSession` defaults are neutral (empty name and family, role member, no family); set from the server on login (`/me`, `/families`) and refreshed at launch. DEBUG `-fhDemo` restores the demo values. |
| M-17 | DEBUG-only | Demo 6-digit sign-in path in `CodeLoginView` is `#if DEBUG`. |
| M-18 | removed | `-fhLive/-fhDemo/-fhApi/-fhResetOnboarding` and the `fh.apiBase` default are DEBUG-only; base URL from Info.plist `FHApiBaseURL` (build setting `FH_API_BASE_URL`: Debug `http://127.0.0.1:8787`, Release **empty**, https only); empty/invalid in Release = blocking "server not configured" screen; `NSAllowsLocalNetworking` is added only to the Debug Info.plist by a build phase. `fh.live`/`fh.signedIn`... defaults other than `fh.live` remain normal state. |
| M-19 | DEBUG-only | unchanged. |
| M-20 | open | Watch app has no phone link and no data (Release shows "try again"); widget extension has no network code by design. |
| M-21 | DEBUG-only | remaining `i18n:demo` literals are inside `#if DEBUG` or in tests. |
| B3 (timezone) | removed | Routines are saved as UTC (`timezone: "UTC"`, repeat days shifted across midnight) and shown in the device zone (list, detail, editor, widgets use the converted `Schedule.minutes`); legacy routines in another zone are converted from the zone the server reports. Live test `testLiveRoutineIsStoredInUTCAndReadBackInTheDeviceZone`. Managed members are still created without `timezone` (server default UTC): **open**, no screen needs it now. |

Still open: production base URL (build setting is empty on purpose), APNs, StoreKit products and server verification, password reset (501), the DEBUG `-fhDemo` mode itself (kept for UI tests), `LiveFlowUITests` register step (see Release_Readiness_Report).

## 0. How demo data is selected (state BEFORE this pass) (composition)
| Switch | Where | Release? | Effect |
|---|---|---|---|
| `APIConfig.live` default **false** | Core/API/APIClient.swift:92-98 (`-fhLive` arg, `-fhDemo` arg, UserDefaults `fh.live`) | **yes** | false = every store runs its in-memory demo |
| `AppEnvironment.live = APIConfig.live` | Core/Environment.swift:10 | yes | `attachLive()` (Environment.swift:30-45) is skipped unless live; views also guard with `env.live` |
| `AppEnvironment.init(checkIn: InMemoryCheckInRepository())` | Core/Environment.swift:24 | yes | demo check-in repo is the default |
| Store `attach(api:live: = APIConfig.live)` | FamilyStore:100, SchedulesStore:258, ActivityStore:131 | yes | no-op when not live |
| Debug panel toggle `Server thật` | Features/Debug/DebugPanel.swift:55-65 (whole file `#if DEBUG`) | no | writes `fh.live`, needs restart |
| Default base URL `http://127.0.0.1:8787` + ATS `NSAllowsLocalNetworking` | APIClient.swift:89, project.yml:29-30 | yes | loopback only; a device or App Store build cannot reach a server without a new URL |

So **a Release build with no launch arguments and no saved `fh.live` runs 100 % on demo data**, accepts demo logins and never contacts the server.

## 1. Inventory: every place that can show non-server business data

| ID | What | File:line | Selected by | Release? | Live-mode leak? |
|---|---|---|---|---|---|
| M-1 | Demo mode itself (`live == false`) | Core/Environment.swift:10,30; APIClient.swift:92 | default | yes | n/a: this is the master switch |
| M-2 | Demo accounts `ha@/cham@/giamho@/xem@/ba@familyhug.vn`, password `Demo.password = "familyhug"`, pairing codes `123456` (valid) and `111111` (expired) | Features/Auth/AuthStore.swift:42-52; Core/Roster.swift:29 | `api == nil` | yes | no (live uses `live()` path) |
| M-2b | Artificial sleeps `latency` 500 ms on login/register/reset | AuthStore.swift:41,104,122,143 | `api == nil` | yes | no |
| M-3 | `MembersStore.init(roster: Demo.roster)` seeds 6 people and roles/modes; stays if first live `refresh()` fails | Features/Members/MembersStore.swift:117-127 | init | yes | **yes**: failed refresh leaves the demo family on screen with a `loadError` text |
| M-3b | Demo `add/remove/setRole/issuePairCode/revokeDevice/renew/revokeInvite`, `latency` 250 ms; `remind` returns success without a server | MembersStore.swift:137-225 (demo methods), 374 (`guard let api else { return nil }` in `remind`), 403, 425, 456, 464 | `api == nil` | yes | no |
| M-4 | `Demo.families` (nguyen, ngoai), `Demo.roster` (6 people, phones 09012345xx) | Core/Roster.swift:21-28 | direct reads | yes | **yes**, see M-7 |
| M-5 | `FamilyStore` demo dashboard: `today`, `lateBy`, `roles`, `families`, `overview`, `latency` 400 ms, `contact`, demo `remind` | Features/Family/FamilyStore.swift:68-77,91,127-146,164 | `isLive == false` (before/without attach) | yes | `contact(...)` reads `Demo.roster` even live: nil for UUID family ids, so member Home "Call" is disabled live (no server source for a contact) |
| M-6 | `SchedulesStore.demo` (5 routines) and `init(items: nil) -> Self.demo`; demo `save/remove/restore/pause/skip` | Features/Schedules/SchedulesStore.swift:247-255,324-425 | init / `isLive == false` | yes | cleared on attach (`items = []`, :260) |
| M-7 | `Demo.roster/families` read by screens that run live: TransferOwnerView.swift:11 (list empty live; action only edits in-memory `SettingsStore.roles` = **fake**), SosEscalationView.swift:37 (consent rows empty live), ProfileView.swift:64 (family name blank live), InviteMemberView.swift:14 | Features/Settings, Features/Members | direct reads | yes | **yes** |
| M-8 | `ActivityStore.seedDemo()` (8 events), `helper["h1"]` Bà Lan "12 Nguyễn Trãi", `transport` stub with 350 ms sleep, demo `markRead/ack/remind/sendSos` | Features/Activity/ActivityStore.swift:81,101-125,211-300 | init `seed: true` default / `isLive == false` | yes | cleared on attach (:134 `events = []; helper = [:]`) |
| M-8b | Fake-failure branches (honest, but not wired to the server): `sendSos` live sets `.failed` always (ActivityStore.swift:281-285, used by Settings > EmergencyView.swift:44); `acknowledgeHelper` live sets `helperFailed` (:297, used by HelperRequestView.swift:29) | ActivityStore.swift | `isLive` | yes | **yes**: the Settings "Help" button and the helper acknowledge button can never succeed live |
| M-9 | `ProfileEditView` writes name/phone only to `AppSession`/`SettingsStore` (UserDefaults), never PATCH /me; screen confirms as saved | Features/Settings/ProfileEditView.swift:23-30 | always | yes | **yes**: fake persistence live |
| M-10 | `SettingsStore.defaultContacts` Hà 0901234569, Minh 0901234580 (`i18n:demo`) used when UserDefaults has none; `roles` demo dictionary; demo helpers/`issuedCodes`; `acceptHelperCode` local; `exportJSON` local; `reset()` restores demo contacts | Features/Settings/SettingsStore.swift:63,77,87-90,113,288 | always (contacts), `settingsAPI == nil` (rest) | yes | **yes**: a real user sees two strangers as emergency contacts and "Home Call" dials `primary` |
| M-11 | Fake-success branches when a client is nil: `SetupStore.redeem` returns true (:125), `create` demo codes `HUG1xxxx`, `peek` codes `NGUYEN24` valid / `HETHAN01` expired, 400 ms sleeps; `SettingsStore` `deleteAccountLive`, `registerPushToken`, `savePolicy`, `revokeHelperLive` return nil (lines 209-282); `exportLive` returns failure `OFFLINE_DEMO` | SetupStore.swift:34-52,72,104,129,138-146; SettingsStore.swift:209-282 | `api == nil` | yes | no, except if an attach is missed |
| M-12 | `HelpModel` without client: sleeps 600 ms and shows **sent** unless `offline` (fake SOS success). Client attached lazily in `HomeView .task` (HomeView.swift:103), not in `attachLive()` | Features/Home/HomeView.swift:10-33 | `sos == nil` | yes | small race: a tap before `.task` runs would fake a send |
| M-13 | `InMemoryCheckInRepository` (3 canned occurrences `oc-demo`, `oc-early`, `oc-old`, latency 700 ms) used by `HomeView(repo: env.checkIn)` (RootView.swift:276) and `FocusedCheckInView`; `CheckInViewModel(id: "oc-demo")` | Domain/Occurrence.swift:46-72; HomeView.swift:56 | `!env.live` (live swaps in `HTTPCheckInRepository` in `prepare`, CheckInContent.swift:38) | yes | no |
| M-14 | Subscription constants `PlanLimits.free = 2/1/7`, `.plus = 15/3/365`, default `plan = .free`, `limits = .free`; spoken summary and plan-limit popup text come from them until/unless entitlements load | Core/Subscription.swift:16-17,31,35 | always | yes | **yes**; contradicts the server (D5) |
| M-15 | `WidgetPublisher.publishFamily(name: "", confirmed: 0, pending: 0, overdue: 0, ...)` from member Home with the `Demo.roster` contact; admin Home publishes real overview | Features/Home/HomeView.swift:121; Core/WidgetPublisher.swift:44 | `onAppear` | yes | zero counts shown as real on W02 until the admin app publishes (member device) |
| M-16 | `AppSession` defaults `displayName "Mẹ Hà"`, `familyId "nguyen"`, `hasFamily true`, `role .admin` (before login they feed the demo dashboard) | Core/Session.swift:52-56 | init | yes | overwritten by `AuthStore.enter` on live login |
| M-17 | Demo-mode sign-in by code: 6-digit input and `peekCode` demo table | Features/Auth/CodeLoginView.swift:13,38-45 | `!env.live` | yes | no |
| M-18 | Launch args compiled into Release: `-fhLive`, `-fhDemo`, `-fhApi` (APIClient.swift:85-97), `-fhResetOnboarding` (App/FamilyHugApp.swift:12-15); UserDefaults `fh.live`, `fh.apiBase`, `fh.signedIn`, `fh.role`, `fh.family` | | args / defaults | **yes** | anyone with a debugger or MDM can flip to demo or a rogue server |
| M-19 | **DEBUG only** (not in Release): `-fhRole`, `-fhStyle` (sign-in skip: `signedIn = true`), `-fhNoFamily`, `-fhFreshSession`, `-fhDemo` familyId reset (Core/Session.swift:57-66); `-fhOpen` (Core/Routes.swift:42-99); `-fhRoute` incl. `app` (Features/Shell/RootView.swift:41-55); `debugOpen`, `debugOverlayIfNeeded`, `debugNav`, `debugTabSwitch` (RootView.swift:314-355); `-fhServer` (SettingsStore.swift:114-115); `-fhLang` (Core/Tr.swift:29); whole `Features/Debug/DebugPanel.swift` incl. **mock login 0907000111 / familyhug1** and role switcher (DebugPanel.swift:58, 120-124); `isIdleTimerDisabled` (FamilyHugApp.swift:9) | | `#if DEBUG` | no | n/a |
| M-20 | Watch app stub (44 lines, no data) and widget extension with no network code | FamilyHugWatch/WatchHomeView.swift; FamilyHugWidgetsApp | n/a | yes | shows only what the app writes to the App Group |
| M-21 | i18n demo strings (`// i18n:demo`) in Session, Roster, SettingsStore, AuthStore, ActivityStore, SetupStore, FamilyStore, Occurrence | grep `i18n:demo` | n/a | yes | part of the items above |

## 2. What must change to remove each from Release, and order

Proposed removal order (each step independently shippable and covered by an existing live test):

| Step | Change | Removes | Prerequisite / verification |
|---|---|---|---|
| 1 | Make server mode the only mode: remove `APIConfig.live` switch (or force `true` outside `#if DEBUG`), remove `-fhLive/-fhDemo/-fhResetOnboarding` handling from Release (`#if DEBUG`), keep `-fhApi` DEBUG-only, supply the base URL from build settings (Info.plist) with HTTPS and drop `NSAllowsLocalNetworking` for Release | M-1, M-18 | `testDemoModeUnchangedWithoutAttach` style tests must then construct stores explicitly; run `FamilyAPITests`, `AuthSetupAPITests` |
| 2 | Move all demo seeds behind `#if DEBUG` or into the test target: `AuthStore.accounts/pairCodes` and `signIn(code:)`/`peekCode`, `SetupStore` demo codes, `InMemoryCheckInRepository`, `SchedulesStore.demo`, `FamilyStore` demo tables, `ActivityStore.seedDemo/transport/helper`, `Demo` enum, `MembersStore` roster seed; give stores a `nil` api = `precondition`/empty state instead of fake success | M-2, M-3b, M-5, M-6, M-8, M-11, M-13, M-16, M-17, M-21 | tests that use demo stores keep them via a `FamilyHugTests` helper (`MemoryTokenStore`, StubURLProtocol already exist) |
| 3 | Start every store empty (`MembersStore.all = []`), never fall back to a roster on failure | M-3 | add test: unreachable server + MembersStore shows error, not 6 people |
| 4 | Replace demo reads in live screens: Transfer owner via `MembersStore.transferOwnership` (delete `TransferOwnerView` demo path), SosEscalationView consent list from `members.all`, ProfileView family name from `family.liveOverview`, InviteMemberView from `members.familyName`, member Home contact from a server field | M-4, M-7 | needs a family-contact source on the backend (not in contract) |
| 5 | Wire or hide the unwired live branches: Settings Help button -> `HelpModel`/`SOSAPI.send`, helper acknowledge -> `SOSAPI.helperInfo/acknowledge`; attach `HelpModel` at launch | M-8b, M-12 | live test exists for the API (`testLivePolicyContactsAndRequestLifecycle`) |
| 6 | Profile edit -> `PATCH /me` (name) and drop local phone or add it to the server | M-9 | contract already has `patch_me` |
| 7 | Remove `defaultContacts`; empty list + onboarding prompt; decide server ownership of contacts | M-10 | product decision |
| 8 | Drive limits from entitlements only (`max_members`, `max_families`, `history_days`; treat `0` as unlimited), no 15/3/365 constants; read `details` of PLAN_LIMIT_REACHED | M-14 | `testServerEntitlementsRaiseTheLimit` |
| 9 | Stop publishing zero/placeholder widget family data; publish only server-derived values or clear | M-15 | `WidgetTests` |
| 10 | Gate or delete the remaining demo `latency`/`Task.sleep` parameters (they stay only as test seams) | M-2b, M-3b | none |

## 3. What the app does today when the API fails (live mode)

| Store / flow | On failure today | Demo data shown? | Stale cache? |
|---|---|---|---|
| AuthStore | login/register: error text (offline text, or code text); no session change; logout clears tokens regardless | no | none |
| SetupStore | error text; family created but invite failed is retried without duplicating | no | `pendingFamily` only |
| FamilyStore | `SrvState` (offline / failed code) banner; keeps last `liveOverview` and says "showing data from HH:mm"; first load fails -> empty overview | no (`isLive`) | in memory only, lost on relaunch |
| MembersStore | `loadError` text under the list | **yes: the 6 seeded `Demo.roster` people remain (M-3)** | in memory |
| SchedulesStore | `SrvState`; keeps last list; actions show "nothing was changed" | no (cleared on attach) | in memory |
| ActivityStore | `SrvState`; keeps last feed; read/ack failures set `actionState`, dot stays; `testUnreachableShowsOfflineNotDemoEvents` | no | in memory |
| Check-in | load fail: "try again" button; confirm timeout: asks the server if it already has it, else `queued` + outbox (UserDefaults `confirm_outbox`), replay with same id | no | outbox of ids only |
| SOS (Home Help) | `.failed`, "call directly", never queued; status poll failure keeps last label | no | none |
| SOS (Settings Help, helper acknowledge) | always failed live (not wired, M-8b) | no | none |
| SettingsStore (prefs, policy, export, delete) | `lastError` text, local state unchanged; prefs default from UserDefaults until loaded | contacts: demo defaults (M-10) | UserDefaults |
| SubscriptionStore | `message` text; plan stays Free with constants 2/1/7 | constants (M-14) | none |
| Widgets | last written values stay with their `updatedAt`; cleared on sign-out | M-15 zeros | App Group |
| Push | no registration | n/a | n/a |
| Session expiry | refresh rejected -> tokens cleared, `session.signOut()`, "session expired" popup; offline keeps tokens | no | none |
