# State management: Riverpod 3

Status: accepted

## Decision
flutter_riverpod with Notifier/AsyncNotifier; providers form the composition root.

## Why
Compile-safe DI, easy overrides in tests, no BuildContext needed in background callbacks (notification actions). Alternative considered: Bloc (more boilerplate for this size).
