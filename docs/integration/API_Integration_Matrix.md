# API Integration Matrix (native iOS, SwiftUI)

Audit date 2026-12-06. Contract: `docs/api/openapi.yaml` (86 operations). Real API: `http://127.0.0.1:8787/v1` (8788 serves only Swagger + `/openapi.yaml`, see Discrepancies D1).
App root: `native-apps/ios/FamilyHug`. Evidence: **C** = I called the real server with curl on 2026-12-06 (throwaway accounts), **T:name** = unit/live test in `FamilyHugTests` (last full xcresult with 0 skipped = `build-final` 17:51, 152 passed, so live tests ran; later `build-keys` runs belong to the string-key rewrite and had 2 unrelated failures: `testScheduleTextsAreTranslatedAndWeekdaysAreSpokenInFull`, `testHmPadsAndDaysLabels`).

Status legend: **A** Documented and available (integrated) · **U** Documented but unavailable (501 NOT_CONFIGURED / 404) · **CM** Contract mismatch (server differs from yaml) · **ID** Implemented but undocumented · **MB** Missing backend functionality · **NI** Not integrated yet (server works, app has no screen or no call) · **NR** Not required by the app.
Offline column: "SrvState" = banner via `SrvState` (offline / failed code, keeps last good data); "msg" = `APIText.message` text under the form; "popup" = `PopupCenter`.
Everything below applies only when `APIConfig.live == true` (default is **false**, demo data otherwise: see `docs/qa/Runtime_Mock_Removal_Report.md`).

## 1. Operations

| # | operationId | Method path | x-auth | Status | Swift entry point | Screen / store | Verified live | Loading / error / offline |
|---|---|---|---|---|---|---|---|---|
| 1 | get_health_live | GET /health/live | none | NR (test probe) | tests only (`APILiveTests.client`) | none | C 200 | n/a |
| 2 | get_health_ready | GET /health/ready | none | NR | none | none | C 200 | n/a |
| 3 | get_version | GET /version | none | NR | none | none | C 200 `{"version":"dev"}` | n/a |
| 4 | post_auth_register | POST /auth/register | none | A + CM (D2: flat body, not `tokens`) | AuthAPI.swift:register | RegisterView / AuthStore.register | T:testRegisterLoginMeLogout, testRegisterDuplicateLoginWrongPasswordLogout; C 201, 409, 400 | busy flag, msg; offline msg |
| 5 | post_auth_login | POST /auth/login | none | A | AuthAPI.swift:login | LoginView / AuthStore.login | T:testRegisterLoginMeLogout, testWrongPasswordGivesStableErrorCode; C | busy, msg (401 INVALID_CREDENTIALS mapped to "wrong account or password") |
| 6 | post_auth_refresh | POST /auth/refresh | none | A | APIClient.swift:refresh (single flight on 401) | every store | T:testRefreshRotatesAndOldTokenIsDead; C reuse -> 401 REFRESH_TOKEN_REUSED | offline keeps tokens; reject clears tokens + sign-out popup |
| 7 | post_auth_logout | POST /auth/logout | any | A | AuthAPI.swift:logout | ProfileView / AuthStore.logout | T:testRegisterLoginMeLogout | best effort, tokens cleared always |
| 8 | post_auth_password_forgot | POST /auth/password/forgot | none | U + CM (501, yaml says 204) | AuthAPI.swift:forgot | ResetView / AuthStore.reset | T:testForgotPasswordIsNotAvailable; C 501 | msg "recovery not available" |
| 9 | post_auth_password_reset | POST /auth/password/reset | none | U (501) | none | none (no reset screen with token) | C 501 | n/a |
| 10 | get_auth_sessions | GET /auth/sessions | adult | NI | none | none ("my devices/sessions" screen absent) | C 200 | n/a |
| 11 | delete_auth_sessions_sid | DELETE /auth/sessions/{sid} | adult | NI | none | none | C 204 (own session then 401), 404 unknown | n/a |
| 12 | get_me | GET /me | adult | A (member token: 403) | AuthAPI.swift:me | AuthStore.refreshMe, MembersStore.refresh | T:testRegisterLoginMeLogout; C | silent on failure (`try?`) |
| 13 | patch_me | PATCH /me | adult | A (display_name; phone stays local, no field) | AuthAPI.swift:updateName / AuthStore.updateName | ProfileEditView | T: live (curl 200); NoDemoInReleaseTests (no client = error) | saved only after 200; error shown in the form |
| 14 | delete_me | DELETE /me | adult | A | SettingsAPI.swift:deleteAccount | PrivacyView / SettingsStore.deleteAccountLive | T:testLivePrefsExportPushAndDelete; C 204, wrong pw 401 INVALID_CREDENTIALS | alert asks password; signs out only after 204 |
| 15 | post_me_data_export | POST /me/data-export | adult | A | SettingsAPI.swift:exportData | PrivacyView / SettingsStore.exportLive | T:testLivePrefsExportPushAndDelete; C 200 | error text under row |
| 16 | post_families | POST /families | adult | A | SetupStore.swift:createLive (inline) | SetupStartView / SetupStore.create | T:testCreateFamilyInviteJoinRenewRevoke; C 201, 403 PLAN_LIMIT_REACHED on 2nd | busy, msg; retry does not duplicate (`pendingFamily`) |
| 17 | get_families | GET /families | adult | A | FamilyAPI.swift:FamilyResolver.families, FamilyOverviewAPI.families, SOSFamilyResolver | FamilySwitchView / FamilyStore.loadFamilies; every store via resolver | T:testLiveOverviewAndFamilies; C | SrvState; N+1 calls (one GET members per family) |
| 18 | get_families_fid | GET /families/{fid} | adult | A | FamilyOverviewAPI.swift:overview | AdminHomeView / FamilyStore.load | T:testLiveOverviewAndFamilies; C | SrvState, keeps last overview |
| 19 | patch_families_fid | PATCH /families/{fid} | adult | NI (no rename screen) | none | none | C 200 (organizer), caregiver 403 | n/a |
| 20 | delete_families_fid | DELETE /families/{fid} | adult | NI | none | none ("leave" exists, "delete family" does not) | C 204 then 404 | n/a |
| 21 | get_families_fid_overview | GET /families/{fid}/overview | adult | A + ID (`phone` field not in yaml) | FamilyOverviewAPI.swift:overview/member | AdminHomeView / FamilyStore.load | T:testLiveOverviewAndFamilies, testOverdueMemberMapping, testPendingConfirmedAndEmptyMapping; C | SrvState + "showing data from HH:mm" note |
| 22 | get_families_fid_activity | GET /families/{fid}/activity | adult | NI (app uses /events) | none | none | C 200 `{checkins,next_before}` | n/a |
| 23 | get_families_fid_events | GET /families/{fid}/events | adult | A + CM (D6 member_id of sosAcknowledged = account id; no pagination follow) | ActivityAPI.swift:events | HistoryView, InboxView, MemberHistoryView / ActivityStore.load | T:testLiveFeedReadMarksAndNotifications, testLiveServerContractReadsAndErrors, testEventMapping; C | SrvState, keeps last feed; fixed `limit=200`, `next_before` ignored |
| 24 | post_families_fid_events_read | POST /families/{fid}/events/read | adult | A | ActivityAPI.swift:markRead | ActivityStore.liveMarkRead | T:testLiveFeedReadMarksAndNotifications | dot disappears only after 204 |
| 25 | post_families_fid_invitations | POST /families/{fid}/invitations | adult | A (app only ever sends `caregiver`) | SetupStore.swift:newInvite, MembersStore.swift:createInvite | InviteView, InviteMemberView | T:testCreateFamilyInviteJoinRenewRevoke, testInviteCreateRenewRevoke; C | msg; no viewer invitation possible from UI |
| 26 | post_invitations_preview | POST /invitations/preview | adult | A + CM (422 PAIRING_INVALID undocumented) | SetupStore.swift:lookupLive | JoinFamilyView / SetupStore.lookup | T:testWrongInviteCodeGivesMessage; C | msg "code wrong or expired" |
| 27 | delete_invitations_iid | DELETE /invitations/{iid} | adult | A | SetupStore.swift:revokeAsync/renewAsync, MembersStore.swift:revokeInviteAsync | InviteView, InviteMemberView | T:testInviteCreateRenewRevoke; C 204 | shows "revoked" only after 204 |
| 28 | post_invitations_redeem | POST /invitations/redeem | adult | A | SetupStore.swift:redeem | JoinFamilyView / SetupStore.redeem | T:testCreateFamilyInviteJoinRenewRevoke; C | msg |
| 29 | post_families_fid_leave | POST /families/{fid}/leave | adult | A | MembersStore.swift:leaveFamily | PrivacyView | T:testLastOrganizerCannotLeaveUntilOwnershipTransferred; C 409 LAST_ORGANIZER | msg under row |
| 30 | post_families_fid_transfer | POST /families/{fid}/transfer | adult | A (only via MemberRoleView; Settings TransferOwnerView is demo-only) | MembersStore.swift:transferOwnership | MemberRoleView | T:testLastOrganizerCannotLeaveUntilOwnershipTransferred | busy, msg; own role set to caregiver after 204 |
| 31 | post_families_fid_members | POST /families/{fid}/members | adult | A (`timezone`, `language` never sent: D7) | MembersStore.swift:addLive | AddMemberView / MembersStore.add | T:testListAddPatchRemindPairRemove, testViewerCannotAddMembers; C 201, 403 PLAN_LIMIT_REACHED | `.planLimit` popup, msg |
| 32 | get_families_fid_members | GET /families/{fid}/members | adult | A | MembersStore.swift:refresh, FamilyAPI.swift:SrvFamily.members | MembersListView, Activity/Schedules rosters | T:testListAddPatchRemindPairRemove | `loadError` text; **keeps demo roster on failure** (M-3 in the mock report) |
| 33 | get_families_fid_members_mid | GET /families/{fid}/members/{mid} | adult | NI (list is used) | none | none | C 200 | n/a |
| 34 | patch_families_fid_members_mid | PATCH /families/{fid}/members/{mid} | adult | A (theme, name, phone; no timezone/language) | MembersStore.swift:changeMode/saveProfile | MemberModeView, MemberSettingsView | T:testListAddPatchRemindPairRemove; C (caregiver 403) | applied only after 200 |
| 35 | delete_families_fid_members_mid | DELETE /families/{fid}/members/{mid} | adult | A (no undo) | MembersStore.swift:removeMember | MemberSettingsView | T:testListAddPatchRemindPairRemove; C 204 | msg |
| 36 | post_families_fid_members_mid_remind | POST .../members/{mid}/remind | adult | A (server dedupes, same `sent_at` on repeat) | MembersStore.swift:remind, ActivityAPI.swift:remind | AdminHomeView (FamilyStore.remoteRemind), MemberStatusView | T:testListAddPatchRemindPairRemove; C 200 x2 same sent_at | in place sending/sent/failed |
| 37 | post_families_fid_members_mid_pairing | POST .../members/{mid}/pairing | adult | A (code TTL 15 min, demo uses 5) | MembersStore.swift:makePairCode | PairMemberView | T:testListAddPatchRemindPairRemove; C 201 | msg |
| 38 | post_pairing_redeem | POST /pairing/redeem | none | A | AuthStore.swift:signInLive | CodeLoginView | T:testListAddPatchRemindPairRemove (signInLive), testLiveMemberCheckInIsIdempotent; C 200, second use 422 PAIRING_INVALID | msg; `notice_version` hard-coded "2026-12" |
| 39 | post_pairing_preview | POST /pairing/preview | none | A | AuthStore.swift:peekCodeLive | CodeLoginView | T:testListAddPatchRemindPairRemove; C 200 | msg |
| 40 | get_families_fid_adults | GET /families/{fid}/adults | adult | A | MembersStore.swift:refresh | MembersListView | T:testListAddPatchRemindPairRemove; C | `loadError` |
| 41 | delete_pairing_pid | DELETE /pairing/{pid} | adult | NI (unused code is not revoked) | none | none | C 204 | n/a |
| 42 | get_families_fid_devices | GET /families/{fid}/devices | adult | A | MembersStore.swift:loadDevices | PairMemberView | T:testListAddPatchRemindPairRemove; C (caregiver 403) | silent `try?` |
| 43 | delete_devices_did | DELETE /devices/{did} | adult | A | MembersStore.swift:revokeDeviceAsync | PairMemberView | T:testListAddPatchRemindPairRemove; C 204 | msg |
| 44 | post_devices_push_token | POST /devices/push-token | any | NI (call exists, **no APNs registration**; token <10 chars gives 400) | SettingsAPI.swift:registerPushToken, SettingsStore.registerPushToken | no caller | T:testLivePrefsExportPushAndDelete; C 204 | n/a |
| 45 | get_routine_templates | GET /routine-templates | adult | NI (call exists, no caller; editor defaults are hard-coded) | SchedulesAPI.swift:templates | none | C 200 (11 types incl. `water`) | n/a |
| 46 | post_families_fid_routines | POST /families/{fid}/routines | adult | A (sends `timezone: "UTC"` and UTC `local_time`; reads converted to the device zone; T:testLiveRoutineIsStoredInUTCAndReadBackInTheDeviceZone) | SchedulesAPI.swift:save | ScheduleEditorView / SchedulesStore.submit | T:testLiveRoutineLifecycle, testOneRoutinePerPersonOnCreate; C 201 | `saveError`, editor stays open |
| 47 | get_families_fid_routines | GET /families/{fid}/routines | adult | A | SchedulesAPI.swift:list | SchedulesListView / SchedulesStore.load | T:testLiveRoutineLifecycle | SrvState, keeps last list |
| 48 | get_routines_rid | GET /routines/{rid} | adult | A | SchedulesAPI.swift:get | after each action | T:testLiveRoutineLifecycle; C | notice "nothing was changed" |
| 49 | patch_routines_rid | PATCH /routines/{rid} | adult | A + MB (type change ignored) | SchedulesAPI.swift:save/stop/resume | ScheduleEditorView, SchedulesStore | T:testLiveRoutineLifecycle; C type stays | notice |
| 50 | delete_routines_rid | DELETE /routines/{rid} | adult | A | SchedulesAPI.swift:delete | ScheduleDetailView / SchedulesStore.delete | T:testLiveRoutineLifecycle; C 204 then 404 | 404 counts as deleted; no undo |
| 51 | post_routines_rid_pause | POST /routines/{rid}/pause | adult | A + MB (no future-dated pause, no skip-next) | SchedulesAPI.swift:pause | SchedulesStore.livePause | T:testLiveRoutineLifecycle, testBookedAheadPauseAndSkipAreNotFaked; C 204 | notice says server cannot do it |
| 52 | post_routines_rid_resume | POST /routines/{rid}/resume | adult | A | SchedulesAPI.swift:resume | SchedulesStore.liveSetActive | T:testLiveRoutineLifecycle; C 204 (idempotent) | notice |
| 53 | get_routines_rid_occurrences | GET /routines/{rid}/occurrences | adult | NI (call exists, no UI) | SchedulesAPI.swift:occurrences | none | C 200 (newest first) | n/a |
| 54 | get_member_occurrences | GET /member/occurrences | member | NI | none | none | C 200 | n/a |
| 55 | get_member_occurrences_next | GET /member/occurrences/next | member | A | CheckInAPI.swift:nextOccurrenceId | HomeView / CheckInViewModel.load | T:testLiveMemberCheckInIsIdempotent; C | `loadFailed` + "try again" button; `noneDue` state |
| 56 | post_member_checkins | POST /member/checkins | member-or-widget | A (app always sends source `app`; widget/notification/watch sources unused) | CheckInAPI.swift:post | HeroCheckInButton / CheckInViewModel.confirm; RootView.sendWidgetConfirm | T:testConfirmSendsStableIdempotencyKeyAndReturnsServerTime, testOfflineIsQueuedNeverSuccessAndSyncDeliversWithSameKey, testTimeoutThenServerAlreadyHasItIsConfirmedNotQueued, testLiveMemberCheckInIsIdempotent; C 200, replay same key = same body, other key `duplicate:true`, same key other body 422 | offline -> `queued` + outbox, never success |
| 57 | get_member_checkins | GET /member/checkins | member | NI | none | none | C 200 | n/a |
| 58 | get_member_occurrences_oid | GET /member/occurrences/{oid} | member | A + ID (`recipients` not in yaml, no response schema) | CheckInAPI.swift:fetch | FocusedCheckInView, Home | T:testFetchMapsStatesAndKinds; C | `loadFailed` |
| 59 | post_widgets_credential | POST /widgets/credential | member | NI | none | widgets read App Group instead (Core/WidgetPublisher.swift) | C 201 | n/a |
| 60 | get_widgets_member_next_action | GET /widgets/member/next-action | member-or-widget | NI | none | none (widget extension has no network code) | C 200 | n/a |
| 61 | get_widgets_member_overview | GET /widgets/member/overview | member-or-widget | NI | none | none | C 200 | n/a |
| 62 | get_widgets_caregiver_overview | GET /widgets/caregiver/overview | adult | NI (no response schema) | none | none | C 200 `{families:[{family_id,name,members}]}` | n/a |
| 63 | get_notifications | GET /notifications | adult | A | ActivityAPI.swift:notifications | InboxView / ActivityStore.loadNotifications | T:testLiveFeedReadMarksAndNotifications; C | SrvState; `before` paging supported in API, UI loads first 50 |
| 64 | post_notifications_nid_read | POST /notifications/{nid}/read | adult | A | ActivityAPI.swift:markNotificationRead | InboxView | T:testLiveFeedReadMarksAndNotifications | after 204 reload |
| 65 | post_notifications_read_all | POST /notifications/read-all | adult | A | ActivityAPI.swift:markAllNotificationsRead | InboxView ("Read all") | T:testLiveFeedReadMarksAndNotifications | after 204 reload |
| 66 | get_notification_preferences | GET /notification-preferences | adult | A (server default `false`) | SettingsAPI.swift:successNotifications | NotificationSettingsView / SettingsStore.loadPrefs | T:testStoreChangesPrefOnlyAfterServerAccepted, testLivePrefsExportPushAndDelete; C | msg |
| 67 | patch_notification_preferences | PATCH /notification-preferences | adult | A | SettingsAPI.swift:setSuccessNotifications | NotificationSettingsView | same | switch changes only after 200 |
| 68 | post_emergency_requests | POST /emergency/requests | member | A + CM (200 not 201, `duplicate`) | SOSAPI.swift:send | HomeView Help + EmergencyView / HelpModel.send | T:testSendIsOneRequestWithFreshUUIDAndFailureIsNeverRetried, testLivePolicyContactsAndRequestLifecycle; C 200, repeat collapses | failed = "call directly", never queued. Settings > EmergencyView uses the same HelpModel (wired) |
| 69 | get_emergency_requests | GET /emergency/requests | any | NI (`open` query ignored by UI) | none | none | C 200 | n/a |
| 70 | get_emergency_requests_rid | GET /emergency/requests/{rid} | any | A | SOSAPI.swift:status | HelpModel.refreshStatus (10 s poll) | T:testStatusLabelsAreHonest, testLivePolicyContactsAndRequestLifecycle; C | silent, keeps label |
| 71 | post_emergency_requests_rid_acknowledge | POST .../acknowledge | adult | A (idempotent 200) | ActivityAPI.swift:acknowledge, SOSAPI.acknowledge (helper) | NotificationDetailView / ActivityStore.acknowledge | T:testAcknowledgeIsIdempotentAndWaitsForServer; C | `ackFailed` + announce; reloads receipt from server |
| 72 | get_emergency_requests_rid_helper_info | GET .../helper-info | adult | A (HelperRequestView loads it, then acknowledge) | SOSAPI.swift:helperInfo | HelperRequestView / ActivityStore.loadHelper, acknowledgeHelper | C 404 for organizer and for helper while tier 1 | helperFailed |
| 73 | get_families_fid_emergency_policy | GET .../emergency-policy | adult | A | SOSAPI.swift:policy | SosEscalationView / SettingsStore.loadSos | T:testLivePolicyContactsAndRequestLifecycle; C | msg |
| 74 | put_families_fid_emergency_policy | PUT .../emergency-policy | adult | A (interval 120..600 enforced) | SOSAPI.swift:setPolicy | SosEscalationView / SettingsStore.savePolicy | T:testPolicyAndConsentRequests, testLivePolicyContactsAndRequestLifecycle; C 200, 60 -> 400 | msg |
| 75 | post_families_fid_members_mid_sos_consent | POST .../sos-consent | adult | A (UI lists `Demo.roster`, empty live: M-7 in the mock report) | SOSAPI.swift:setConsent | SosEscalationView | T:testPolicyAndConsentRequests; C 204 | msg |
| 76 | delete_families_fid_members_mid_sos_consent | DELETE .../sos-consent | adult | A (same UI gap) | SOSAPI.swift:setConsent | SosEscalationView | T:testPolicyAndConsentRequests; C 204 | msg |
| 77 | post_families_fid_emergency_contacts | POST .../emergency-contacts | adult | A | SOSAPI.swift:addContact | SosEscalationView / SettingsStore.addHelperLive | T:testLivePolicyContactsAndRequestLifecycle; C 201 (code once) | msg |
| 78 | get_families_fid_emergency_contacts | GET .../emergency-contacts | adult | A | SOSAPI.swift:contacts | SettingsStore.loadSos | same | msg |
| 79 | delete_emergency_contacts_cid | DELETE /emergency-contacts/{cid} | adult | A | SOSAPI.swift:revokeContact | SettingsStore.revokeHelperLive | same | msg |
| 80 | post_emergency_contacts_redeem | POST /emergency-contacts/redeem | adult | A | SOSAPI.swift:acceptRole | SosHelperView / SettingsStore.acceptHelperCodeLive | T:testLivePolicyContactsAndRequestLifecycle; C 200, reuse 422 | msg |
| 81 | post_emergency_requests_rid_resolve | POST .../resolve | adult | NI (function exists, no UI; docs/native-api.md) | SOSAPI.swift:resolve | none | C 200 | n/a |
| 82 | post_emergency_requests_rid_cancel | POST .../cancel | any | NI (function exists, no UI) + CM (409 EMERGENCY_CLOSED undocumented, not in `APICode`) | SOSAPI.swift:cancel | none | C 200 / 409 | n/a |
| 83 | get_subscriptions_entitlements | GET /subscriptions/entitlements | adult | A (max_members, max_families, history_days; 0 = unlimited; no client constants) | Subscription.swift:refresh | SubscriptionView, RootView (on sign-in) | T:testLimitsAreExactlyWhatTheServerSays, testNoMemberLimitInTheAnswerMeansNoClientPreCheck; C | `message` text; plan stays "Loading plan..." on failure |
| 84 | post_subscriptions_verify | POST /subscriptions/verify | adult | U (501 NOT_CONFIGURED; yaml 204, app expects body) | Subscription.swift:verifyOnServer | SubscriptionView purchase / restore | C 501; no store products exist yet | message "not available"; plan never upgraded locally |
| 85 | post_webhooks_apple | POST /webhooks/apple | none | NR (server to server) + U (501) | none | none | C 501 | n/a |
| 86 | post_webhooks_google | POST /webhooks/google | none | NR + U (501) | none | none | C 501 | n/a |

**Counts (86 operations, each once by primary status):** Available (integrated) **57**, Documented but unavailable **3** (#8 forgot, #9 reset, #84 verify; webhooks #85/#86 also answer 501 but are counted Not required), Not integrated yet **21** (#10, 11, 13, 19, 20, 22, 33, 41, 44, 45, 53, 54, 57, 59, 60, 61, 62, 69, 72, 81, 82), Not required **5** (#1-3, 85, 86). Caveats inside the 57: Contract mismatch on #4, 23, 26, 46, 68, 83 (and #8, #82 in their rows); Implemented-but-undocumented fields on #21, 58; Missing backend functionality on #49, 51.

## 2. Per app screen / store (Intents-equivalent actions)

| Area (store) | Action | Endpoint(s) | Works live? |
|---|---|---|---|
| Auth (AuthStore) | Register | POST /auth/register | yes |
| | Sign in (phone/email + password) | POST /auth/login, then GET /families (FamilyResolver) | yes |
| | Sign in with pairing code (member device) | POST /pairing/preview, POST /pairing/redeem | yes |
| | Forgot password | POST /auth/password/forgot | no, 501 shown as "not available" |
| | Sign out | POST /auth/logout | yes |
| | Refresh token | POST /auth/refresh | yes |
| Setup (SetupStore) | Create family + first invitation | POST /families, POST /families/{fid}/invitations | yes (free plan: 1 family) |
| | Join with code (preview, redeem) | POST /invitations/preview, /invitations/redeem | yes |
| | Renew / revoke invitation | DELETE /invitations/{iid} (+POST new) | yes |
| Family overview (FamilyStore) | Dashboard, switch family | GET /families, /families/{fid}, /overview, /members | yes |
| | Remind from dashboard | POST /families/{fid}/members/{mid}/remind | yes |
| Members (MembersStore) | List adults + managed | GET /adults, /members | yes |
| | Add / edit / remove managed member | POST/PATCH/DELETE /members | yes (free: 2 managed, then 403) |
| | Change adult role | POST /families/{fid}/transfer (only to organizer) | partial: no endpoint for caregiver<->viewer |
| | Pair device, revoke devices | POST .../pairing, GET /devices, DELETE /devices/{did} | yes |
| | Invite adult | POST /invitations (caregiver only) | partial: viewer never created |
| | Leave family | POST /leave | yes |
| Schedules (SchedulesStore) | List, create, edit, delete | GET/POST /routines, PATCH/DELETE /routines/{rid} | yes (UTC storage, device-zone display) |
| | Pause / resume / stop | POST /pause, /resume, PATCH enabled | yes (no future pause, no skip-next) |
| | Templates, occurrences | GET /routine-templates, /occurrences | not wired |
| Activity / Inbox (ActivityStore) | Feed, read marks | GET /events, POST /events/read | yes |
| | Notification inbox, read, read all | GET /notifications, POST read, read-all | yes |
| | Acknowledge SOS | POST /emergency/requests/{rid}/acknowledge | yes |
| | Helper request screen (helper-info, acknowledge); resolve, cancel | helper-info, resolve, cancel | partly (resolve/cancel: no UI) |
| Check-in (CheckInViewModel, HTTPCheckInRepository) | Show next, confirm, outbox retry | GET /member/occurrences/next, /{oid}, POST /member/checkins (Idempotency-Key) | yes |
| | Confirm from widget tap | same POST via RootView.sendWidgetConfirm | yes (app must open; widget never calls API) |
| SOS (HelpModel, SOSAPI) | Help button on member Home | POST /emergency/requests, GET /emergency/requests/{rid} | yes |
| | Help button in Settings > Emergency | none | no (ActivityStore.sendSos always fails live) |
| | Policy, consent, nearby helpers, accept helper role | emergency-policy, sos-consent, emergency-contacts, /redeem | yes (consent list from members.all) |
| Settings (SettingsStore) | Notification pref "stay connected" | GET/PATCH /notification-preferences | yes |
| | Export data, delete account | POST /me/data-export, DELETE /me | yes |
| | Edit name / phone | none (local only) | no |
| | Local emergency contacts (call list) | none (UserDefaults) | local by design (server has no phone field for emergency contacts); starts empty |
| Subscription (SubscriptionStore) | Show plan, limits | GET /subscriptions/entitlements | yes |
| | Buy, restore | StoreKit then POST /subscriptions/verify | no, 501 and no App Store products |
| Widgets (WidgetPublisher) | W01..W05 data | none (App Group written by app) | app-side only; /widgets/* unused |
| Push | Register APNs token | POST /devices/push-token | no caller, no APNs |

## 3. Missing backend functionality (needed by app/spec, absent in contract or server)

| Gap | Evidence |
|---|---|
| Future-dated pause and "skip next" | `SchedulesAPI.pause` takes only `until`; `SchedulesStore.skipNext` live posts a notice |
| Change routine `type` after creation | C: PATCH `{"type":"meal"}` returned `type:"custom"` |
| `repeatEveryMin`, `notifyAdmins` per routine | not in Routine schema |
| List past invitations | no GET invitations (app keeps the last in memory) |
| Change an adult's role (caregiver, viewer) | only POST /transfer to organizer |
| Guardian role | yaml enum organizer/caregiver/viewer; app `UserRole.guardian` never sent |
| Unscheduled quick report (`quickConfirmed`) | no endpoint; event kind absent from /events enum |
| Password reset, purchase verification | 501 NOT_CONFIGURED |
