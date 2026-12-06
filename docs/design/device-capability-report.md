# Device capability report (2026-12-05)

Measured on this Mac, not assumed.

| Item | Value |
|---|---|
| Flutter / Dart | 3.38.5 stable (engine c108a94d7a, 2025-12-11) / 3.10.4 |
| Xcode / iOS SDK | 27.2 (27B52) / iphonesimulator 27.2 |
| iOS simulator runtimes | 27.1, 27.2, 27.2-iPhone19-4 |
| Simulators used | iPhone Duo (iOS 27.1), iPhone 18 Pro, iPad Pro 13 (M5) |
| Android | adb 1.0.41; platforms android-34/35/36; Galaxy S9 SM-G960N, Android 10 (USB). No foldable device or emulator checked. |
| Git | branch `develop`, nothing committed |

## What the iPhone Duo simulator reports to Flutter (Navigation showcase, `/dev/nav`)
- View 951x669 logical, inner landscape, flat.
- `MediaQuery.displayFeatures`: empty. No hinge, fold or cutout.
- Safe insets: left 0, top 0, **right 84**, bottom 34.
- Hardware navigation edge: not exposed by any Flutter API.

## Consequences
- With no hinge reported, an open Duo is just a 951x669 landscape window: it gets the tablet layout (rail on the left, list and detail panes). That is the intended design (ADR 0007).
- Hinge, partial-fold and camera-region avoidance are covered by synthetic unit tests only (`test/adaptive_geometry_test.dart`, `test/fold_test.dart`).
- Not tested: real Duo hardware, any Android foldable, Split View on Duo, SDK 27.1 "optimised build" behaviour, TalkBack/VoiceOver, frame timings.
