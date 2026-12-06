# Family Hug for Wear OS (native companion)

Compose for Wear OS companion for the Flutter phone app. Contract: `docs/watch-protocol.md` (v1). The phone owns the
account and every rule; the watch shows the latest state and asks the phone to act. Wear OS 4+ (minSdk 30, ARM64 only).

**Build status: `./gradlew :app:compileDebugKotlin` equivalent and `:app:assembleDebug` succeed** (Gradle 8.14, AGP 8.7.3,
Kotlin 2.0.21, JBR 17, compileSdk 35). It has **not been run on a watch or emulator**, no UI test exists, and the Wear
Data Layer round trip with a real phone app is **untested**. There is no Gradle wrapper in this folder: generate one with
`gradle wrapper --gradle-version 8.14` or open the folder in Android Studio.

## Setup

1. Open `native/wearos` in Android Studio (JDK 17). The module is standalone; it is not part of the Flutter Gradle build.
2. `applicationId` is `vn.familyhug.family_hug`, **the same as the phone app, and the APK must be signed with the same
   key**. Otherwise the Data Layer does not route items and messages between the two apps.
3. Install the phone app first, then the watch APK. `minSdk 30`, `abiFilters arm64-v8a`.

## Files

| File | Role |
|---|---|
| `PhoneLink.kt` | Data Layer: state in (`DataClient`), requests out (`MessageClient`), reply correlation, `StateListenerService` |
| `WatchModel.kt` | Defensive `org.json` parsing, stale rule, tile/complication summary |
| `MainActivity.kt`, `Screens.kt` | Compose UI: pager with `CheckInScreen`, `HelpScreen`, `CallButton`, `FamilyOverviewScreen`, signed-out/no-data screen, stale badge |
| `Strings.kt` | Vietnamese and English by `lang` (falls back to the device language before the first state) |
| `Tile.kt`, `Complication.kt` | Tile and SHORT_TEXT / LONG_TEXT complication: check-in state + update time, no names, no question |

## Data Layer contract (phone side must implement this)

- **State**: phone writes a `PutDataMapRequest` at path `/state` with string key `json` (the protocol's state object),
  `setUrgent()`. The watch's `StateListenerService` receives `DATA_CHANGED` (works with the UI closed), caches only the
  newest JSON in private SharedPreferences while `signedIn`, ignores updates older than the current `updatedAt`, and
  wipes everything on `signedIn:false` or when the item is deleted.
- **Requests**: the watch calls `MessageClient.sendMessage(phoneNodeId, path, bytes)` on `/checkin`, `/sos`, `/refresh`
  with the JSON from the protocol (UTF-8). The phone node is the nearby connected node.
- **Replies**: `MessageClient` has no reply channel (`sendMessage` only returns a request id). Therefore the phone must
  answer **on path `/reply`, to the node that sent the request (`MessageEvent.getSourceNodeId()`), with the protocol's
  reply JSON plus `"requestId"` echoed**: `{"v":1,"requestId":"<same>","ok":true,"state":"confirmed","at":"..."}`.
  The watch keeps a `requestId -> CompletableDeferred` map and waits **10 s**; no matching reply means "no answer".
  `requestId` in replies is an addition to the protocol text and should be added to `docs/watch-protocol.md`.
- **Retry rules**: check-in: one retry after 3 s with the same `requestId` (UI shows "Waiting for connection" while it
  runs; the phone de-duplicates on `occurrenceId` + `requestId`), then "Try again". SOS: single attempt, no retry, no queue.
- Light haptic only after a `confirmed` / `sent` reply.

## Behaviour notes

- One tap, no dialog. The 104 dp round button never changes size or position (`ScalingLazyColumn` auto-centres it; the
  question slot above has a fixed height). Second tap while sending is ignored. Failed shows "Try again" on the same button.
- States: pending, sending, confirmed, queued, failed, alreadyConfirmed, notDue, expired, each with colour + icon + text
  (never colour alone) and a status line under the button marked as a polite live region.
- Stale after 15 min (or unparsable time): yellow badge with the update time; the badge uses dark ink text.
- Privacy: with `locked: true` and the watch in ambient mode the question, next question, family name and the call
  name/button are hidden. Complications and the tile never carry names or questions.
- Call: `ACTION_DIAL` with a `tel:` URI (digits, `+ * #` only). It opens the dialer; the UI never says a call connected.
  The Call button appears after an SOS failure.
- Accessibility: sp text sizes (font scale respected, button label wraps to 2 lines), content descriptions on the buttons,
  live regions on status text, chips are 48 dp or more. Reduced motion: the UI has no decorative animation (sending is a
  static icon); only the pager/indicator animate during user swipes.
- The theme sets `windowSwipeToDismiss=false` so the pager owns horizontal swipes; exit with the hardware button.
- No analytics, no network, nothing logged, `allowBackup=false`.

## Not done / known gaps

- Strings marked "(new)" in `Strings.kt` and the short complication words ("Xong/Done", "Lỗi/Error", ...) are proposals;
  the six wordings from the brief are used verbatim. Have a native Vietnamese reviewer check them.
- No tile or complication preview image, no rotary-crown scrolling wiring, no R8 rules, no unit tests for `parseState`.
- Phone-side Android receiver (`WearableListenerService` for `/checkin`, `/sos`, `/refresh` and the `/state` writer)
  is outside this folder.
