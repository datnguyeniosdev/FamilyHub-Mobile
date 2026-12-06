# Family Hug mobile

Flutter app for iOS and Android. One app for every user: the **role** (Admin, Member) sets permissions and Home, the **theme mode** (Standard, Senior, Kids) only restyles it.

## Layout

```
mobile/
  apps/family_hug/            composition root: DI, router, features (clean architecture)
    lib/app/                  providers (DI), router, bootstrap, app widget
    lib/features/<name>/      domain/  data/  presentation/
    lib/shared/               strings, thin OS helpers
  packages/
    core/                     pure Dart: Result, Failure, UseCase, Clock, Logger
    design_system/            tokens, 3 themes, components, SVG icons (no domain, no network)
    native_services/          ports + adapters: notifications, home widgets, Bluetooth
  native/                     sources for native extensions (WidgetKit, Notification Service, Glance)
  docs/adr/                   architecture decisions
```

Dependency rule: `presentation -> domain <- data`. `domain` imports only `core`. Features never import plugins, only ports from `native_services`. `design_system` knows nothing about features.

## Commands

```bash
flutter pub get                       # one lockfile for the whole workspace
flutter analyze && flutter test apps/family_hug packages/design_system packages/core
flutter run -d <device>
flutter build apk --release --target-platform android-arm64
flutter build ios --release           # ARM64 only (see ADR 0006)
```

## What exists

- F01 one-tap check-in with all 7 states, idempotent retry, offline outbox, server-time only.
- SOS in one tap, updates in place (ready, sending, sent, failed).
- Role and theme based Home (E01, E02, E03 and an admin stub).
- Notification, widget and Bluetooth ports with plugin adapters.
- 48-screen catalog with status in `docs/screens.md`.

## What is NOT done

- Backend is partly wired (`docs/backend.md`, `--dart-define=FH_API_BASE_URL=...`): auth, check-in, SOS, family overview. The rest still uses `InMemory*` repositories (`lib/app/providers.dart`).
- No auth, family, schedule, history, settings features yet (see `docs/screens.md`).
- Native extensions are source templates in `native/`; the Xcode targets and Gradle wiring must be added (see `native/README.md`).
- Remote push (FCM/APNs), real BLE hardware UUIDs, dark mode and 3D portrait art are open decisions.

## Rules

Read [docs/rules.md](docs/rules.md) before changing a screen: actions change state in place, they do not navigate.
