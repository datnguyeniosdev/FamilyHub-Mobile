import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:native_services/native_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/activity/data/http_activity_repository.dart';
import '../features/activity/data/in_memory_activity_repository.dart';
import '../features/activity/domain/activity.dart';
import '../features/auth/data/http_auth_repository.dart';
import '../features/auth/data/in_memory_auth_repository.dart';
import '../features/auth/domain/auth.dart';
import '../features/checkin/data/http_checkin_repository.dart';
import '../features/checkin/data/in_memory_checkin_repository.dart';
import '../features/checkin/data/prefs_confirmation_outbox.dart';
import '../features/checkin/domain/confirm_occurrence.dart';
import '../features/checkin/domain/ports.dart';
import '../features/family/data/http_family_repository.dart';
import '../features/family/data/in_memory_family_repository.dart';
import '../features/family/domain/family.dart';
import '../features/family_setup/data/http_family_setup_repository.dart';
import '../features/family_setup/data/in_memory_family_setup_repository.dart';
import '../features/family_setup/domain/family_setup.dart';
import '../features/members/data/http_members_repository.dart';
import '../features/members/data/in_memory_members_repository.dart';
import '../features/members/domain/members.dart';
import '../features/schedules/data/http_schedules_repository.dart';
import '../features/schedules/data/in_memory_schedules_repository.dart';
import '../features/schedules/domain/schedules.dart';
import '../features/sos/data/http_sos_repository.dart';
import '../features/subscription/data/http_entitlements_repository.dart';
import '../features/subscription/domain/entitlements.dart';
import '../features/sos/data/sos_settings_api.dart';
import '../features/sos/data/in_memory_sos_repository.dart';
import '../features/sos/domain/send_sos.dart';
import '../shared/api/api_client.dart';
import '../shared/api/family_resolver.dart';
import '../shared/api/push_registrar.dart';
import '../shared/push/local_sos_presenter.dart';
import '../shared/push/sos_thread.dart';
import '../shared/phone_dialer.dart';
import '../shared/roster.dart';

/// Composition root. Swap adapters here; features only see ports.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('override in main()'),
);
final clockProvider = Provider<Clock>((ref) => const SystemClock());

/// Server base URL, e.g. `--dart-define=FH_API_BASE_URL=http://127.0.0.1:8787` (Android emulator: http://10.0.2.2:8787).
/// Empty (default) keeps the in-memory demo adapters, so tests and offline demos behave exactly as before.
const apiBaseUrl = String.fromEnvironment('FH_API_BASE_URL');
final apiEnabledProvider = Provider<bool>((ref) => apiBaseUrl.isNotEmpty);
final tokenStoreProvider = Provider<TokenStore>(
  (ref) => PrefsTokenStore(ref.watch(sharedPreferencesProvider)),
);
final familyResolverProvider = Provider<FamilyResolver>(
  (ref) => FamilyResolver(ref.watch(apiClientProvider)),
);

/// Replace with the FCM adapter once the Firebase project files exist (see PushTokenSource).
final pushTokenSourceProvider = Provider<PushTokenSource>(
  (ref) => const NoPushTokenSource(),
);
/// Remote data messages (FCM). Replace with the FCM adapter once the Firebase project files exist.
final pushMessageSourceProvider = Provider<PushMessageSource>((ref) => const NoPushMessageSource());

/// The local notification service doubles as the SOS notification port (null if a test replaced it with something else).
final sosNotificationPortProvider = Provider<SosNotificationPort?>((ref) {
  final n = ref.watch(notificationServiceProvider);
  return n is SosNotificationPort ? n as SosNotificationPort : null;
});

/// Applies the `seq` rule and draws the result. Feed it every remote SOS data message.
final remoteSosHandlerProvider = Provider<RemoteSosHandler?>((ref) {
  final port = ref.watch(sosNotificationPortProvider);
  if (port == null) return null;
  return RemoteSosHandler(SosThreadTracker(PrefsSeqStore(ref.watch(sharedPreferencesProvider))), LocalSosPresenter(port));
});

final pushRegistrarProvider = Provider<PushRegistrar>((ref) {
  final r = PushRegistrar(
    ref.watch(apiClientProvider),
    ref.watch(pushTokenSourceProvider),
  );
  ref.onDispose(r.dispose);
  return r;
});
final sosSettingsApiProvider = Provider<SosSettingsApi>(
  (ref) => SosSettingsApi(
    ref.watch(apiClientProvider),
    ref.watch(familyResolverProvider),
  ),
);
final entitlementsRepositoryProvider = Provider<EntitlementsRepository>(
  (ref) => ref.watch(apiEnabledProvider) ? HttpEntitlementsRepository(ref.watch(apiClientProvider)) : const DemoEntitlementsRepository(),
);

/// Replace with the store adapter (in_app_purchase + server verification) once the product catalog exists.
final purchaseGatewayProvider = Provider<PurchaseGateway>((ref) => const UnavailablePurchaseGateway());
final apiClientProvider = Provider<ApiClient>(
  (ref) =>
      ApiClient(baseUrl: apiBaseUrl, tokens: ref.watch(tokenStoreProvider)),
);
final loggerProvider = Provider<AppLogger>((ref) => const ConsoleLogger());

final checkInRepositoryProvider = Provider<CheckInRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpCheckInRepository(ref.watch(apiClientProvider))
      : InMemoryCheckInRepository(ref.watch(clockProvider)),
);
final outboxProvider = Provider<ConfirmationOutbox>(
  (ref) => PrefsConfirmationOutbox(ref.watch(sharedPreferencesProvider)),
);
final confirmOccurrenceProvider = Provider<ConfirmOccurrence>(
  (ref) => ConfirmOccurrence(
    ref.watch(checkInRepositoryProvider),
    ref.watch(outboxProvider),
  ),
);
final syncOutboxProvider = Provider<SyncOutbox>(
  (ref) => SyncOutbox(
    ref.watch(checkInRepositoryProvider),
    ref.watch(outboxProvider),
  ),
);

final sosRepositoryProvider = Provider<SosRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpSosRepository(ref.watch(apiClientProvider))
      : InMemorySosRepository(ref.watch(clockProvider)),
);
final sendSosProvider = Provider<SendSos>(
  (ref) => SendSos(ref.watch(sosRepositoryProvider)),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService(),
);
final widgetPublisherProvider = Provider<WidgetPublisher>(
  (ref) => const HomeWidgetPublisher(),
);
final dialerProvider = Provider<PhoneDialer>(
  (ref) => const UrlLauncherDialer(),
);

final rosterProvider = Provider<Roster>((ref) => Roster());
final membersRepositoryProvider = Provider<MembersRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpMembersRepository(
          ref.watch(apiClientProvider),
          ref.watch(familyResolverProvider),
        )
      : InMemoryMembersRepository(ref.watch(rosterProvider)),
);
final familyRepositoryProvider = Provider<FamilyRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpFamilyRepository(
          ref.watch(apiClientProvider),
          ref.watch(clockProvider),
          ref.watch(familyResolverProvider),
        )
      : InMemoryFamilyRepository(
          ref.watch(clockProvider),
          ref.watch(rosterProvider),
        ),
);
final remindMemberProvider = Provider<RemindMember>(
  (ref) => RemindMember(ref.watch(familyRepositoryProvider)),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpAuthRepository(ref.watch(apiClientProvider))
      : InMemoryAuthRepository(),
);
final familySetupRepositoryProvider = Provider<FamilySetupRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpFamilySetupRepository(
          ref.watch(apiClientProvider),
          ref.watch(familyResolverProvider),
        )
      : InMemoryFamilySetupRepository(ref.watch(clockProvider)),
);
final schedulesRepositoryProvider = Provider<SchedulesRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpSchedulesRepository(
          ref.watch(apiClientProvider),
          ref.watch(familyResolverProvider),
          ref.watch(clockProvider),
        )
      : InMemorySchedulesRepository(),
);
final activityRepositoryProvider = Provider<ActivityRepository>(
  (ref) => ref.watch(apiEnabledProvider)
      ? HttpActivityRepository(
          ref.watch(apiClientProvider),
          ref.watch(familyResolverProvider),
        )
      : InMemoryActivityRepository(ref.watch(clockProvider)),
);

/// Writing to the widget App Group without the entitlement makes iOS abort the app (a native exception Dart cannot catch).
/// So widget publishing stays off until the App Group capability exists: build with --dart-define=FH_WIDGETS=true (see native/README.md).
final widgetsEnabledProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('FH_WIDGETS'),
);
