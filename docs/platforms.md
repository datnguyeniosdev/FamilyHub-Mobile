# Platforms: what runs where, and why

Decision in one line: **one Flutter UI for everything with a normal screen (phone, tablet, web, desktop), and thin
native companions for the two watches.** Flutter cannot run on watchOS and its Wear OS support is not production grade,
so the watches are native (SwiftUI, Compose for Wear OS) and talk to the phone through a small, versioned protocol.

| Platform | Tech | State | Verified here |
|---|---|---|---|
| iPhone | Flutter | ready | build + simulator + tests |
| iPad (portrait, landscape, split view) | same Flutter app, adaptive layout | ready | build + simulator + 396 layout tests |
| Android phone | Flutter | ready | `flutter build apk --debug` |
| Android tablet / foldable | same Flutter app, adaptive layout | ready | layout tests (800x1280, 673x841) |
| Web | Flutter web | builds, demo data only | `flutter build web` |
| macOS | Flutter desktop | builds, demo data only | `flutter build macos --debug` |
| Apple Watch (watchOS 10+) | SwiftUI companion | source + type-check, **not yet an Xcode target** | `native/watchos/check.sh` (0 errors) |
| Wear OS 3+ (target 4+) | Compose for Wear OS companion | source, **compiles** | `gradle :app:assembleDebug` |
| Windows / Linux | Flutter desktop | not enabled | - |

## Architecture rules (the "system" considerations)

1. **The phone owns the truth.** Account, repository, rules (idempotency, outbox, SOS policy, notification policy) live
   in the Flutter app. Watches only *show the last state* and *ask*. There is no second implementation of any rule.
2. **Three layers per platform, same ports.** `core` (Result/Failure/UseCase) -> features (domain/data/presentation)
   -> `native_services` / `watch_bridge` (ports + platform adapters). A new platform swaps adapters, not features.
3. **Window size classes, not device checks.** `WindowClass` (compact <600, medium 600-839, expanded >=840) uses the
   width the app really has, so iPad Split View, Stage Manager, Android multi-window and foldables just work.
   - compact: bottom bar (Standard) or no bar (Senior/Kids).
   - medium/expanded, Standard: navigation rail (icons + labels), content column max 680.
   - expanded: routines and members are master-detail (list left, detail right) with no extra route.
   - Senior/Kids on a tablet: no bars, one centred column (max 560) so the big button stays reachable.
4. **Style is a look, role is a permission** (unchanged) - on every platform.
5. **Watch protocol is versioned and honest** (`docs/watch-protocol.md`): one tap in place; success only from a phone
   reply; SOS is never queued or replayed; check-in may be retried with the same `requestId`; stale after 15 minutes;
   wipe on sign-out; sensitive text hidden when the user chose "hide on lock screen".
6. **Fail soft.** Watch, widgets, notifications and Bluetooth are started in `bootstrap.dart`; if one is missing the
   app still works.
7. **Privacy by platform.** Web/macOS store prefs in local storage; before a real backend the auth token must move to
   Keychain / Keystore / secure storage (open decision). Watch keeps only the latest state.

## Data flow (watch)

```
Flutter app (phone)                          Watch
  providers change  --publishState-->  application context / DataItem  --> UI + complication/tile
  confirm / SOS use cases  <--request--  sendMessage / MessageClient     <-- one tap
          |  reply (state, time)  ------------------------------------>  shows result
```

Code map: `lib/features/watch/` (state builder + request handler), `packages/watch_bridge/` (transport plugin,
iOS WatchConnectivity, Android Data Layer, fake for tests), `native/watchos/`, `native/wearos/`.

## How to run / test each platform

```bash
# phones, tablets (pick a device in the simulator / emulator)
flutter run -d "iPad Pro 13-inch (M5)"        # iPad
flutter run -d <android-tablet-emulator>      # Android tablet
flutter run -d chrome                         # web
flutter run -d macos                          # desktop
flutter test                                  # everything, including tablet layout matrix
native/watchos/check.sh                       # Swift type-check against the watchOS SDK
cd native/wearos && gradle :app:assembleDebug # Wear OS (needs JDK 17 and the Android SDK)
```

The debug button (bug icon) switches style, role, theme, language and text size on any platform in debug builds.

## What is NOT done (and why)

- **watchOS is not an Xcode target yet.** Adding a Watch App target + App Group is an Xcode step with signing; steps are
  in `native/watchos/README.md`. I tried to script it with the `xcodeproj` gem, but the Runner project uses Swift Package
  Manager references that this gem cannot read, so the target must be added by hand in Xcode (about 5 minutes). Until then the watch code is type-checked only, never run on a watch simulator.
- **Wear OS never ran on a watch/emulator.** It compiles; the Data Layer round trip and the tile/complication are
  untested. Its `applicationId` must equal the phone's (`vn.familyhug.family_hug`) and share the signing key.
- **No standalone watch** (no phone nearby): v1 is companion only. Needs a backend and watch-side auth.
- **Web/macOS** use demo data; no push, widgets, Bluetooth, dialer (tel: links open nothing on desktop).
  macOS needs `com.apple.security.network.client` once a backend exists.
- **Android tablet** verified by layout tests only, not on an emulator.
- **Spec status:** Watch/Wear OS and tablet/web are P2 in the V3 master spec; they were built on request and still need
  the PO's approval of scope, usability tests with real users, and legal review (children on a wrist, SOS from a watch).
