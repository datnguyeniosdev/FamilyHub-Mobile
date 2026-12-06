# Watch protocol v1 (phone <-> Apple Watch / Wear OS)

The watch is a **companion**: the phone owns the account, the repository and every business rule. The watch shows the
latest state the phone sent and asks the phone to act. It never talks to a server and never decides anything.

All payloads are one JSON object, UTF-8, versioned with `"v": 1`. Unknown keys are ignored, a missing `"v"` or
`"v" != 1` is rejected. Times are ISO-8601 UTC strings. Keys are camelCase.

## Phone -> watch: state (latest wins)

Transport: iOS `WCSession.updateApplicationContext` (key `json`), Android Data Layer `DataClient` item at path
`/state` (string key `json`). Only the newest state matters, so lost or reordered updates are harmless.

```json
{
  "v": 1,
  "updatedAt": "2026-12-04T09:00:00Z",
  "signedIn": true,
  "lang": "vi",
  "locked": true,
  "seesFamily": false,
  "checkIn": {
    "occurrenceId": "oc-demo",
    "question": "Hôm nay bà có khỏe không?",
    "actionLabel": "Tôi vẫn khỏe",
    "state": "pending",
    "confirmedAt": null,
    "dueLabel": null
  },
  "family": {
    "name": "Gia đình Nguyễn",
    "confirmed": 2,
    "pending": 2,
    "overdue": 1,
    "total": 5,
    "worst": { "name": "Bé Bin", "overdueMinutes": 130 }
  },
  "call": { "name": "Hà", "phone": "0901234569" },
  "next": { "time": "13:00", "question": "Con đã đến trường chưa?" }
}
```

- `checkIn` is null when there is no request. `state` is one of
  `pending | sending | confirmed | queued | failed | alreadyConfirmed | notDue | expired`.
- `family` is null unless `seesFamily` is true (caregiver side roles). Counts are check-ins, not people.
  `total = confirmed + pending + overdue`. `worst` is the most overdue person (null when nobody is overdue); the watch
  shows ONE line: a bar split confirmed / waiting / overdue, "2/5", "1 overdue" and the worst name with how long.
  The bar is never colour alone: each part also has a count and an icon.
- `call` is null when no emergency contact exists.
- `locked: true` means "hide question, names and phone while the watch is locked / on a glance". It mirrors the
  user's "hide lock-screen content" setting. When `signedIn` is false the watch shows only "Open Family Hug on iPhone".
- Logout or account deletion sends `signedIn: false` and **no other personal data**; the watch must wipe its cache.
- The watch must show how old the state is (`updatedAt`) and mark it **stale** after 15 minutes. It must never present
  stale data as live.

## Watch -> phone: requests

Transport: iOS `WCSession.sendMessage` with reply handler (key `json`); Android `MessageClient.sendMessage` to the
phone node at the path below, reply bytes come back through the same API. The phone replies within 10 s.

| Action | iOS key `action` / Android path | Request | Reply |
|---|---|---|---|
| Confirm | `checkin` / `/checkin` | `{"v":1,"action":"checkin","requestId":"uuid","occurrenceId":"oc-demo"}` | `{"v":1,"ok":true,"state":"confirmed","at":"..."}` |
| Help (SOS) | `sos` / `/sos` | `{"v":1,"action":"sos","requestId":"uuid"}` | `{"v":1,"ok":true,"state":"sent","at":"..."}` |
| Refresh | `refresh` / `/refresh` | `{"v":1,"action":"refresh","requestId":"uuid"}` | `{"v":1,"ok":true}` and a new state is published |

**Android reply correlation.** The Data Layer has no built-in reply, so the phone answers on path `/reply` to the
sender node with the same JSON **plus `"requestId"` echoed**; the watch matches replies by `requestId` and times out
after 10 s. The platform plugin (`packages/watch_bridge`) injects the `requestId` for you. On iOS the reply handler of
`sendMessage` is used and `requestId` is not needed in the reply.

**Check-in retries.** A retry (same `requestId`) never confirms twice: the phone answers from the occurrence's current
state. SOS has no retry from the watch. If the phone did not answer an SOS in 8 s it replies `failed` with
`reason: "timeout"`; the phone may still finish sending that one request (it is single-flight and de-duplicated), but
the watch tells the user to call directly, never "sent".

Reply `state` for `checkin`: `confirmed | alreadyConfirmed | queued | failed | expired | notDue`.
Reply `state` for `sos`: `sent | failed`. On failure add `"reason": "network" | "timeout" | "signedOut" | "unknown"`.

Rules the watch must follow:

1. **One tap, in place.** Confirm and Help are single taps with no confirm dialog (product decision). The button keeps its
   place and size; label, colour and icon change. A second tap while sending is ignored.
2. **Honest states.** "Sending..." until the phone replies. `confirmed` only when the reply says `confirmed` or
   `alreadyConfirmed`. If the phone is not reachable the watch says "Phone not reachable" and shows what to do; it never
   shows success. For `checkin` only, the watch may hand the request to the system queue (iOS `transferUserInfo`,
   Android a retry with the same `requestId`) and show "Waiting for connection" (the phone de-duplicates on
   `occurrenceId` + `requestId`). **SOS is never queued**: an old SOS must not be sent later (spec F11). If the phone
   is unreachable the watch shows "Could not send. Call directly." and offers the call button.
3. **Call.** The watch dials `call.phone` itself (watchOS `tel:` URL, Wear OS `ACTION_DIAL` through the phone or a
   cellular watch). It never claims the call connected.
4. **Haptics.** A light success haptic only after a `confirmed` / `sent` reply.
5. **Accessibility.** VoiceOver / TalkBack announce state changes once; Dynamic Type / font scale supported; Reduce
   Motion respected.
6. **Privacy.** Nothing sensitive is logged. No data is stored beyond the latest state. No analytics.

## Capabilities by platform

| | Apple Watch (watchOS 10+) | Wear OS 4+ |
|---|---|---|
| UI | SwiftUI | Jetpack Compose for Wear OS |
| State in | `WCSession` application context | Data Layer `DataClient` |
| Requests out | `sendMessage` / `transferUserInfo` | `MessageClient` |
| Glanceable | complication (accessoryCircular/Rectangular/Inline) + Smart Stack widget | Tile + complication |
| Standalone (no phone) | not in v1 | not in v1 |
