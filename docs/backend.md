# Backend integration
The app talks to the Go server in `~/Working/Github/FamilyHub-Server` (API contract: `docs/api/openapi.yaml` there; full mapping table: `docs/api/Mobile_Integration.md` there).

**Switch:** `--dart-define=FH_API_BASE_URL=http://127.0.0.1:8787` (Android emulator `http://10.0.2.2:8787`). Not set = in-memory demo adapters (all existing tests use these).
**Where:** `lib/shared/api/api_client.dart` (HTTP, bearer, single-flight refresh, error code -> `Failure`), adapters `features/*/data/http_*_repository.dart`, selection in `lib/app/providers.dart`.
**Wired:** sign-in/register (email or phone), check-in, SOS, family overview + remind, pairing (member + admin), members, schedules, activity. **Still in-memory:** family setup (create/join by code), push (see the server doc).
**Rules kept:** success only after the server accepts; confirm uses the occurrence id as Idempotency-Key (retries are the same request); times shown come from the server.
**Test:** `flutter test apps/family_hug/test/api` (fake server) and, with the server running (`scripts/dev.sh start`), `FH_LIVE_API=http://127.0.0.1:8787 flutter test apps/family_hug/test/api/live_api_test.dart`.
Password minimum is 8 characters on both sides. Demo server logins (after `scripts/dev.sh seed`): ha@/cham@/xem@familyhug.vn, password `familyhug-demo`.

**Push (FCM):** `packages/fcm_push` implements `PushTokenSource` + `PushMessageSource` and a background handler; it is NOT wired into the app until Firebase is configured (README in that package). Until then `NoPushTokenSource` / `NoPushMessageSource` are used and local reminders keep working. The SOS reducer/presenter (`SosThreadTracker`, `RemoteSosHandler`, `LocalSosPresenter`) live in `native_services`.
