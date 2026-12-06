# Family Hug for Apple Watch (watchOS 10+)

SwiftUI companion. Contract: `docs/watch-protocol.md` (v1). The phone owns every rule; the watch shows the latest state and asks the phone to act.

## Files

| File | Target | Purpose |
|---|---|---|
| `FamilyHugWatchApp.swift` | app | `@main` App |
| `ContentView.swift` | app | state machine, signed-out screen, `StaleBadge`, privacy mask |
| `CheckInView.swift`, `HelpView.swift` (+ `CallButton`), `FamilyOverviewView.swift` | app | screens |
| `PhoneLink.swift` | app | `WCSession` delegate, requests, App Group write |
| `WatchState.swift`, `Theme.swift`, `Strings.swift` | app **and** widget | model, tokens, vi/en text |
| `Complications.swift` | widget (also fine in app) | accessoryCircular/Rectangular/Inline; `@main` only under `#if WIDGET_EXTENSION` |
| `check.sh` | - | type-check both targets against the watchOS simulator SDK |

## Add the target in Xcode

1. Open `ios/Runner.xcworkspace`. File > New > Target > **watchOS > Watch App**, choose **Watch App for Existing iOS App**, companion = Runner.
2. Product name `FamilyHugWatch`, bundle id `vn.familyhug.familyHug.watchkitapp`, deployment target **watchOS 10.0**.
3. Delete the generated Swift files and add the files above (app target: all except `Complications.swift` is optional; it is harmless there).
4. Info.plist of the watch app: `WKCompanionAppBundleIdentifier` = `vn.familyhug.familyHug` (Xcode sets it for existing-app watch apps; verify). Do not add `WKRunsIndependentlyOfCompanionApp` (v1 is not standalone).
5. File > New > Target > **Widget Extension** (watchOS), name `FamilyHugWatchWidgets`, no configuration intent. Add `Complications.swift`, `WatchState.swift`, `Theme.swift`, `Strings.swift`. Build Settings > Active Compilation Conditions: add `WIDGET_EXTENSION` for this target only. Delete generated sources.
6. Signing & Capabilities: add **App Groups** `group.vn.familyhug.shared` to the watch app **and** the widget extension.
7. Phone side (Flutter/iOS Runner) must call `updateApplicationContext(["json": ...])` and answer `sendMessage` with reply `["json": ...]`; see the protocol doc.

## Test

1. Xcode > Window > Devices and Simulators > Simulators: create an iPhone + Apple Watch **pair** (or use an existing pair).
2. Run the Runner scheme on the iPhone simulator, then the watch scheme on the paired watch simulator.
3. Reachability: kill the phone app to see "Phone not reachable"; check-in then goes to `transferUserInfo` ("Waiting for connection"), SOS shows "Could not send. Call directly." plus the Call button.
4. Run `./check.sh` for a compile check without Xcode.

## State table (check-in button; same size and place in every state)

| State | Label (vi / en) | Colour | Icon | Tappable |
|---|---|---|---|---|
| pending | `actionLabel` or Tôi vẫn khỏe / I'm OK | primary #005B55 | heart.fill | yes |
| sending | Đang gửi… / Sending… | primary | spinner | no |
| confirmed | Đã xác nhận / Confirmed | success #28764F | checkmark | no |
| alreadyConfirmed | Đã xác nhận / Confirmed | success | checkmark | no |
| queued | Chờ kết nối / Waiting for connection | warning #F6C85F, dark text | clock.arrow.circlepath | no |
| failed | Thử lại / Try again | emergency #C92D2D | arrow.clockwise | yes |
| notDue | Chưa đến giờ / Not due yet | muted grey | clock | no |
| expired | Không còn cần nữa / No longer needed | muted grey | xmark | no |

SOS button (always red): idle `Cần giúp / Need help` (exclamationmark.triangle.fill), sending, sent `Đã gửi / Sent` (checkmark), failed `Thử lại` + "Could not send. Call directly." + Call button. SOS is never queued.

Rules in code: success only after a phone reply of `confirmed`/`alreadyConfirmed`/`sent`; state older than 15 min shows a stale badge; `signedIn=false` wipes the cached state and complication data; `locked=true` hides question/names/phone when the display is dimmed (always-on). Complications never show names.
