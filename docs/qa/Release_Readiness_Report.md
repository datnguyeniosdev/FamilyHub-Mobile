# Release readiness: native iOS app vs server contract

Audit 2026-12-06. Verdict: **NOT READY for release** (B2 production URL, B5 purchase backend, B6 APNs remain; B1, B3, B4 and the limits half of B5 were fixed in the removal pass below).

## Status after the removal pass
| ID | Status |
|---|---|
| B1 demo mode in Release | **fixed**: demo data is `#if DEBUG` + `-fhDemo`; Release has no demo accounts, codes, rosters, contacts. Release build compiles and the binary contains none of the demo strings. |
| B2 base URL / ATS | **partly fixed**: URL comes from `FH_API_BASE_URL` (Debug `http://127.0.0.1:8787`, Release empty, https only), Release shows a blocking "server not configured" screen when empty, Release Info.plist has no ATS exception. **Open:** no production host is set (not invented). |
| B3 timezone | **fixed**: routines saved as UTC, shown in the device zone, live test added. |
| B4 demo leaks / unwired SOS / local profile | **fixed** (M-3, M-7..M-10, M-12; see the mock report). |
| B5 entitlements | limits **fixed** (server only, no constants); purchase backend still 501 (**open**). |
| B6 push | **open**. |

Tests of this pass: `FamilyHugTests` 186 passed, 0 failed (live tests ran against http://127.0.0.1:8787); `OnboardingUITests` 6/6 on iPhone 18 Pro; screenshots `docs/design/screenshots/live-{home,routines,family,settings}.png` taken through the UI from the real server (see the run notes in the mock report). `LiveFlowUITests` register step fails in the simulator: the password field stays empty after `typeText` (validation error under the field), a UI-automation/autofill problem, not the server; sign-in through the UI works (`LiveScreenshotsUITests`).


## Blockers
| ID | Blocker | Evidence | Fix (see Runtime_Mock_Removal_Report) |
|---|---|---|---|
| B1 | Release default is demo mode: `APIConfig.live == false` unless `-fhLive` or UserDefaults `fh.live`; demo logins (`ha@familyhug.vn` / `familyhug`) work, no server call | APIClient.swift:92-98, Environment.swift:30, AuthStore.swift:42-52 | step 1 and 2 |
| B2 | Base URL is `http://127.0.0.1:8787` and ATS allows only local networking; no production URL, no HTTPS | APIClient.swift:89, project.yml:29-30 | build-setting URL, HTTPS, remove `NSAllowsLocalNetworking` for Release |
| B3 | Routines and members are created without `timezone`, so server stores UTC: Vietnamese users get reminders 7 hours late | Discrepancies D7 (curl: `10:00` -> `17:00+07:00`) | send device timezone on member and routine create |
| B4 | Demo data leaks into live: `MembersStore` seeded roster survives a failed refresh; demo emergency contacts (Hà, Minh); `Demo.roster` read by TransferOwner / SosEscalation / ProfileView; Settings "Help" and helper acknowledge never succeed live; profile edit is local-only | Mock report M-3, M-7, M-8b, M-9, M-10 | steps 3-7 |
| B5 | Subscription cannot work: `/subscriptions/verify` and webhooks answer 501 NOT_CONFIGURED, no App Store products; app limit constants contradict the server (Plus 15/3/365 vs 20/5/0; free history 7 vs 30); `history_days:0` would render "0 days" | Discrepancies D5 | step 8 + backend/store setup |
| B6 | Push not implemented: no APNs registration anywhere, `POST /devices/push-token` has no caller; reminders and SOS alerts to adults cannot arrive | grep `registerForRemoteNotifications`: 0; matrix #44 | add APNs + entitlement + call |

## Non-blocking gaps
- Password reset is 501 (forgot/reset): recovery text says unavailable (honest). Needs email provider.
- 21 documented operations not integrated (sessions list/revoke, PATCH /me, family rename/delete, routine templates/occurrences, member occurrences/checkins list, widget endpoints, SOS resolve/cancel/helper-info, DELETE /pairing/{pid}); see matrix section 1.
- `EMERGENCY_CLOSED` (409) missing from `APICode`; events never follow `next_before` (history capped at 200).
- Invitations can only be created as `caregiver`; guardian role exists only in the app.
- Local `docs/api/openapi.yaml` is stale versus what 8788 serves (D0).
- Widgets and Watch are stubs relative to the contract (no widget credential, no direct API).
- Rate limiting (429) and token expiry mid-flight were not probed.

## Verified
| What | Evidence | Status |
|---|---|---|
| Server reachable and contract probed | 86 operations; 80+ calls by curl on 2026-12-06 (register, login, refresh reuse, families, members, pairing redeem, routines, check-in with idempotency, SOS lifecycle, policy/consent/contacts/helper redeem, invitations, notifications, entitlements, export, delete me) | verified |
| Unit + live tests (last full run, `native-apps/ios/build-final`, 2026-12-06 17:51, iPhone Duo iOS 27.1) | 152 passed, 0 failed, 0 skipped (0 skipped means the dev-server tests ran, not skipped). Earlier `build-integ` 15:59: 124 passed, 0 skipped | verified (pre-dates the key-rewrite) |
| Latest run after string-key rewrite (`build-keys` 18:12) | 153 passed, 2 failed: `testScheduleTextsAreTranslatedAndWeekdaysAreSpokenInFull`, `testHmPadsAndDaysLabels` (localized text, another agent's in-progress work) | not green, unrelated to the API |
| Live API tests by name | `APILiveTests` (register/login/me/logout, wrong password, refresh rotation), `AuthSetupAPITests` (duplicate, forgot unavailable, create family/invite/join/renew/revoke, wrong code), `FamilyAPITests.testLiveOverviewAndFamilies`, `MembersAPITests` (add/patch/remind/pair/remove, invite, last organizer, viewer cannot add), `SchedulesAPITests` (lifecycle, one routine per person), `CheckInAPITests.testLiveMemberCheckInIsIdempotent`, `ActivityAPITests` (feed, read marks, notifications, contract errors, SOS never fakes success), `SOSAPITests.testLivePolicyContactsAndRequestLifecycle`, `SettingsAPITests.testLivePrefsExportPushAndDelete`, `SubscriptionTests` (entitlements raise limit, plan limit popup) | verified at 17:51 |
| Honest offline behaviour | `testUnreachableServerIsHonestOffline`, `testUnreachableShowsOfflineNotDemoEvents`, `testUnreachableServerShowsOfflineNotDemoData`, `testOfflineIsQueuedNeverSuccessAndSyncDeliversWithSameKey`, `testOfflineActionsChangeNothingAndSayWhy` | verified |
| UI end to end | `LiveFlowUITests.testRegisterCreateFamilyAndSeeDashboard` exists; no xcresult in `build-*` shows it was run | not verified |
| A11y UI tests | `build-a11yact` 5/5, `build-a11yfam` 6/6, `build-a11yhome` 3/3, `build-final` 3/3 (17:46-17:53) | verified (earlier code) |

## Not verified
- Release configuration build, signing, archive, TestFlight; no run was made on a physical device.
- Behaviour on a real network (TLS, timeouts beyond `timeoutIntervalForRequest = 15`).
- StoreKit purchase and restore (no products, server 501).
- APNs delivery, Watch and widget extensions against the server.
- `overdue` event kind and tier-2 SOS escalation (helper-info reachable only after escalation) were not produced in this audit.
- Rate limits, Family Plus entitlements (only the `plans` map was read).

## Release checklist
- [x] B1 demo mode removed from Release
- [ ] B2 HTTPS production base URL
- [x] B3 timezone sent
- [x] B4 demo leaks removed, unwired SOS paths fixed
- [ ] B5 entitlements-driven limits + purchase backend
- [ ] B6 APNs registration
- [ ] Re-run the full native suite: `native-apps/ios/build-check.sh <name> test` (green) and `LiveFlowUITests`
- [ ] Re-copy `docs/api/openapi.yaml` from the live server
