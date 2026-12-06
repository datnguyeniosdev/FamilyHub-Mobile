# API contract discrepancies (yaml vs real server) and unconfirmed app assumptions

Audit 2026-12-06. Every item was reproduced with curl against `http://127.0.0.1:8787/v1` using throwaway accounts (phone `09xxxxxxxx`, password `familyhug1`); tokens redacted. The mock account 0907000111 was not touched.
Reference = `docs/api/openapi.yaml` (local copy). Severity: **H** breaks or misleads users, **M** wrong data or wasted calls, **L** doc only.

## D1. Base URL: 8788 vs 8787 (H for docs, fixed in app)
| Evidence | Result |
|---|---|
| `GET http://127.0.0.1:8788/v1/health/live` | 404 |
| `GET http://127.0.0.1:8788/openapi.yaml` | 200 (Swagger page and yaml only) |
| `GET http://127.0.0.1:8787/v1/health/live` | 200 `{"status":"ok"}` |
| yaml `servers[0].url` | `http://127.0.0.1:8787/v1` (correct) |
| App `APIConfig.baseURL` (APIClient.swift:85-90) | default `http://127.0.0.1:8787`, `/v1` appended per request; override `-fhApi` or UserDefaults `fh.apiBase` |

Anything that says "API on 8788" is wrong; 8788 is documentation only. The shipped default is a loopback address: a Release build needs a real HTTPS base URL (see Release_Readiness_Report).

## D0. The local yaml is stale against what 8788 serves now (L)
`diff <(curl -s http://127.0.0.1:8788/openapi.yaml) docs/api/openapi.yaml` is not empty. The live yaml adds: `Error.error.details` (PLAN_LIMIT_REACHED `{limit, max, used, plan}`), `Entitlements.max_members`, `families_used`, `members_used`, `plans{free,family_plus}`, and text on POST /families and POST /members about the plan limit. Action: re-copy the yaml (not done here, docs-only audit; I did not overwrite the file).

## D2. Response shapes
| # | Op | yaml | Server (evidence) | Sev | App handling |
|---|---|---|---|---|---|
| 1 | POST /auth/register | 201 `{account_id, tokens:{access_token,refresh_token,expires_in,session_id}}` | 201 `{"access_token":"<jwt>","refresh_token":"<t>","expires_in":900,"session_id":"3651fe5f-...","user":{"id":"213e9647-...","display_name":"Audit One","has_family":false,"role":""}}` (flat, like AuthReply, no `account_id`) | M | `AuthAPI.store` accepts `tokens` or flat (AuthAPI.swift: "flat today") |
| 2 | POST /auth/password/forgot, /reset, POST /webhooks/*, POST /subscriptions/verify | 204 | 501 `{"error":{"code":"NOT_CONFIGURED",...}}` (`"This feature is not configured on this server."`) | M | forgot: "not available" text; verify: plan never upgrades |
| 3 | POST /invitations/preview, /invitations/redeem, /pairing/*, /emergency-contacts/redeem failure | only 400/401/429 declared | **422** `PAIRING_INVALID` ("invalid, expired or already used"); `/pairing/redeem` with missing `notice_version` is 400 | M | mapped via `APICode.pairingInvalid` |
| 4 | POST /emergency/requests | 200 `EmergencyRequest` | 200; repeat returns the same id with `"duplicate":true`; a **different** `client_event_id` also collapses onto the open request (`duplicate:true`) | L | `HelpModel` keeps one request |
| 5 | POST /emergency/requests/{rid}/cancel on a closed request | not documented | 409 `{"error":{"code":"EMERGENCY_CLOSED","message":"This request is already closed."}}` | M | code missing from `APICode` (shows generic "server error EMERGENCY_CLOSED") |
| 6 | GET /member/occurrences/{oid} | 200 with no schema | adds `recipients:["Audit Uno","Audit Three"]` (display names) not in Occurrence | L | app relies on it (`CheckInAPI.fetch`) |
| 7 | GET /families/{fid}/overview | members: member_id, display_name, last_checkin_at, overdue, next | adds `phone` (string or null); `next` carries `state` | L | app reads `phone` |
| 8 | GET /families/{fid}/events | `member_id: uuid` | for `kind:"sosAcknowledged"` the `member_id` is the **adult account id** (`213e9647-...`), not a member id; kinds seen: confirmed, sosSent, sosAcknowledged, joined (`overdue` not produced in my run) | M | `ActivityStore.name()` finds no roster entry, shows generic "member" for the acknowledger |
| 9 | GET /me | `{id,email,display_name}` | same, but no `role`/`has_family` (those only on login) | L | role comes from login reply |
| 10 | GET /widgets/caregiver/overview, POST /me/data-export | `{}` untyped | `{"families":[{"family_id","name","members":[]}]}`; export `{account[],exported_at,memberships[],notification_preferences[],notifications[],sessions[],subscription[]}` | L | export shown as raw JSON |
| 11 | POST /families/{fid}/invitations | role caregiver or viewer | `organizer`, `guardian`, `{}` all 400 VALIDATION_FAILED; expiry is 7 days (`expires_at` +7d) | L | app only sends `caregiver`; demo assumes 48 h |
| 12 | POST /families/{fid}/members/{mid}/pairing | "15-minute single-use" | `expires_at` = now+15 min | L | demo store uses 5 min (`MembersStore.pairTTL`) |

## D3. Nullable fields and formats
| Field | Evidence | Note |
|---|---|---|
| `Member.phone` | `"phone":null` for a member created without phone; string otherwise | app uses `?? ""` |
| `Routine.title` | `null` unless `custom`; `custom` without `title` -> 400 | app always sends title for custom |
| `next_before` | `""` (empty string) when no more pages, an ISO timestamp otherwise (never null) | app treats empty as nil (`ActivityAPI.notifications`) |
| `location_label`, `acknowledged_at`, `unanswered_at` ... | null | handled |
| `email` | `null` for phone accounts | fine |
| Date format | `2026-12-06T18:19:35.929374+07:00`: ISO 8601, **microseconds**, offset +07:00 (server host zone, not UTC) | `SrvDate`/`APIDate`/`ServerDate` parse with and without fractions; `Subscription.apply` uses plain `ISO8601DateFormatter()` and **fails on fractions** (expires_at would be nil) |
| `paused_until` | request `until:"2026-12-20T00:00:00Z"` returns `"2026-12-20T07:00:00+07:00"` (same instant) | ok |
| Weekdays | `repeat_days` 1..7 (ISO), `0` -> 400; empty array -> 400 | app uses 1..7 |
| `local_time` | `"9:00"` accepted and normalized to `"09:00"` | ok |

## D4. Roles
| Where | yaml | Server | App |
|---|---|---|---|
| Role enum | organizer, caregiver, viewer (and `""` for no family) | login after redeem: `"role":"viewer"`; new account `""` | `ServerRole.userRole`: caregiver, viewer; **anything else (organizer, "", unknown) -> admin**; `guardian` exists only in the app (`UserRole.guardian`, demo login giamho@) and is never sent (`ServerRole.wire` returns nil) |
| Permissions proven | | viewer: POST members 403, POST remind 403. caregiver: POST remind 200; POST members, PATCH member, POST pairing, GET devices, POST invitations, PUT emergency-policy, PATCH family, POST transfer all 403. organizer: all | `UserRole.canAddMembers` = admin or guardian; guardian would be shown buttons the server refuses (only organizer may) |
| Member (device) token | x-auth member | GET /me and GET /families -> 403 FORBIDDEN; POST /emergency/requests with an adult token -> 403 | member session never calls adult endpoints (ok) |
| Managed member | `Member` has no role | `MembersStore` hard-codes `role: .member` for managed people | ok |

## D5. Plan, limits, history_days, PLAN_LIMIT_REACHED
`GET /subscriptions/entitlements` (free organizer with 1 family, 0 managed members; a later call with 3 adults + 1 managed member returned `members_used:1`, so only managed members count):
`{"plan":"free","status":"active","expires_at":null,"max_families":1,"max_members":2,"history_days":30,"plans":{"family_plus":{"max_families":5,"max_members":20,"history_days":0},"free":{"max_families":1,"max_members":2,"history_days":30}},"custom_limits":[],"families_used":1,"members_used":0}`

| Item | yaml (local) | Server | App constant (Subscription.swift) | Sev |
|---|---|---|---|---|
| free history_days | `Entitlements.history_days`, "free: 30 days" in /activity text | 30 | `PlanLimits.free.historyDays = 7` until server answers; then server value | M (wrong text before load / when it fails) |
| family_plus max_families | n/a | 5 | 3 | M |
| family_plus max_members | n/a (not in local yaml) | 20 | 15 | M |
| family_plus history_days | n/a | **0** (probably "unlimited"; unconfirmed) | `apply` copies it: UI would say "history kept 0 days" | H once Plus exists |
| free max_members | not in local yaml | 2 managed members per family; adults do not count (`members_used:1` with 3 adults + 1 managed) | 2 and the text "you plus 2 more" | ok |
| `max_members` | missing from `Entitlements` in local yaml | present | app ignores the field and uses a client constant | M |
| PLAN_LIMIT_REACHED | 403, no body detail | 403 `{"error":{"code":"PLAN_LIMIT_REACHED","details":{"limit":"members","max":2,"plan":"free","used":2},...}}` and `limit:"families"` on 2nd family | popup text is generic (`error_your_current_plans_limit`) or `"%@ plan allows up to %lld"` from the constant; ignores `details` | M |
| client enforcement | | | `SubscriptionStore.canAddMember/remaining` are not used by any screen (only tests); the server answers are what block | L |
| webhooks / verify | | 501 | purchase flow cannot upgrade; no App Store products | H for launch |

## D6. DELETE /me
yaml: 204, body `{password}`, "anonymizes, revokes, archives sole-organizer families". Server: wrong password -> **401 INVALID_CREDENTIALS** (not UNAUTHORIZED; `APIClient` only refreshes on UNAUTHORIZED, so no refresh loop); correct -> 204; afterwards the access token is 401, the same phone can **register again** (new account id) and `POST /auth/login` with the old credentials returns 401 INVALID_CREDENTIALS. Matches the app (`SettingsAPI.deleteAccount`); tested by `testLivePrefsExportPushAndDelete`.

## D7. Missing fields the app never sends (data silently wrong)
| Field | Evidence | Effect |
|---|---|---|
| `timezone` on routine and member | `grep timezone` in the app: 0 hits. Created member `"timezone":"UTC"`, routine `"timezone":"UTC"`; routine `local_time:"10:00"` produced `scheduled_at:"2026-12-07T17:00:00+07:00"` (7 hours off for Vietnam). Server accepts `timezone` on routine create (`Asia/Ho_Chi_Minh` ok) and member PATCH | **H**: every reminder fires 7 h late for Vietnamese users |
| `language` on member | PATCH accepted `"language":"en"`; app never sends | L |
| `client_occurred_at` on check-in | optional in yaml | L |
| `source` values `ios_widget`, `notification`, `watch` | app always `app` | L |
| `grace_minutes` default | omitted -> 30 though `/routine-templates` says 60 for daily_checkin | L |

## D8. Idempotency headers and keys
| Op | yaml | Server (evidence) |
|---|---|---|
| POST /member/checkins | header `Idempotency-Key` (+ body `client_event_id` uuid) | header missing -> 400 VALIDATION_FAILED. Same key + same body -> same 200 body. Different key + already confirmed -> 200 with `"duplicate":true`. Same key + different body -> **422 IDEMPOTENCY_KEY_REUSED**. `client_event_id:"notuuid"` -> 400; `source:"bogus"` -> 400 |
| POST /emergency/requests | `client_event_id` only, no header | confirmed (header not needed) |
| Others | none | none |
App: `HTTPCheckInRepository.post` sends both with the occurrence id (a UUID), so the check-in is safe to retry; `APICode.idempotencyKeyReused` exists.

## D9. Pagination
| Endpoint | yaml | Server | App |
|---|---|---|---|
| /activity, /events, /notifications, /routines/{rid}/occurrences, /member/checkins | `before` (cursor, timestamp) + `limit`; response `next_before` | `limit=1000` and `limit=0` both return 200 (clamped, bound unknown); `before=garbage` -> 400; end of data -> `next_before:""`; occurrences newest first | events: fixed `limit=200`, **never follows `next_before`** (history beyond 200 events is invisible); notifications: `limit=50`, `before` supported in `ActivityAPI` but the screen loads one page |
| /emergency/requests | `open` query | returns `{"requests":[...]}` | unused |
| Lists without pagination | /families, /members, /routines, /adults, /devices | plain arrays under a key | ok |

## D10. Other server behaviours worth knowing
| Behaviour | Evidence |
|---|---|
| Remind is deduped | two POSTs returned the identical `sent_at` `2026-12-06T18:19:49.106397+07:00` |
| helper-info is 404 for the organizer and for an accepted helper while the request is at tier 1 | C: 404 NOT_FOUND both times; only reachable after escalation (not exercised) |
| Free plan: 2 managed members, 1 family | 3rd member -> 403 PLAN_LIMIT_REACHED; 2nd family -> 403 |
| Leaving as the only organizer | 409 LAST_ORGANIZER |
| Push token | `abc123` -> 400; `abcdefghij` -> 204 (min length between 7 and 10); member and adult tokens both accepted |
| Deleting a family | 204; GET afterwards 404 (app has no UI) |
| Sessions | deleting your own session makes the token 401 immediately |
| Rate limits (429) | declared; never triggered in this audit (not probed) |

## What the app assumes that the server does not confirm
| Assumption (file) | Status |
|---|---|
| Free plan `members: 2`, `families: 1` (Subscription.swift:16) | matches `max_members:2` / `max_families:1` today, but it is a hard-coded copy, not read from `max_members` |
| Plus plan 15 members / 3 families / 365 days (Subscription.swift:17) | **contradicted**: 20 / 5 / 0 |
| Free `historyDays: 7` | contradicted: 30 |
| `guardian` role semantics (Session.swift:12-14) | server has no guardian |
| Invitation role always `caregiver` | viewer invitations impossible from the app |
| Invitation TTL 48 h, pairing code TTL 5 min in demo (MembersStore.swift:85-86) | server: 7 days and 15 min |
| Server returns a pending member's role for adults via `/adults` only | true; managed members have none |
| `SosState`, `tier`, `attempt` fields | present and matching |
| `notice_version` `"2026-12"` accepted for SOS consent, pairing | accepted; the server does not validate the value |
| Check-in outbox retries use the same occurrence id | proven server-side (replay-safe) |
| Widget confirm: app sends it on next activation | server `member-or-widget` credential unused |
