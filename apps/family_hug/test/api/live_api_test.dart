// End-to-end against a REAL running server (the Go backend). Skipped unless FH_LIVE_API is set:
//   FH_LIVE_API=http://127.0.0.1:8787 flutter test apps/family_hug/test/api/live_api_test.dart --reporter expanded
// Takes about 1-2 minutes: it waits for a routine occurrence to open (server-side time, not faked).
import 'dart:io';

import 'package:core/core.dart';
import 'package:family_hug/features/auth/data/http_auth_repository.dart';
import 'package:family_hug/features/auth/domain/auth.dart';
import 'package:family_hug/features/checkin/data/http_checkin_repository.dart';
import 'package:family_hug/features/checkin/domain/occurrence.dart';
import 'package:family_hug/features/family/data/http_family_repository.dart';
import 'package:family_hug/features/activity/data/http_activity_repository.dart';
import 'package:family_hug/features/family_setup/data/http_family_setup_repository.dart';
import 'package:family_hug/features/family_setup/domain/family_setup.dart';
import 'package:family_hug/features/sos/data/sos_settings_api.dart';
import 'package:family_hug/features/subscription/data/http_entitlements_repository.dart';
import 'package:family_hug/features/sos/domain/sos_status.dart';
import 'package:family_hug/shared/api/push_registrar.dart';
import 'package:native_services/native_services.dart';
import 'package:family_hug/features/activity/domain/activity.dart';
import 'package:family_hug/features/schedules/data/http_schedules_repository.dart';
import 'package:family_hug/features/schedules/domain/schedules.dart';
import 'package:family_hug/features/family/domain/family.dart';
import 'package:family_hug/features/members/data/http_members_repository.dart';
import 'package:family_hug/features/members/domain/members.dart';
import 'package:family_hug/features/pairing/pairing.dart';
import 'package:family_hug/features/pairing/pairing_api.dart';
import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/sos/data/http_sos_repository.dart';
import 'package:family_hug/shared/api/api_client.dart';
import 'package:family_hug/shared/api/family_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tokens implements TokenStore {
  @override
  String? access;
  @override
  String? refresh;
  @override
  Future<void> save(String a, String r) async {
    access = a;
    refresh = r;
  }

  @override
  Future<void> clear() async => access = refresh = null;
}

T ok<T>(Result<T> r) => switch (r) {
  Ok(:final value) => value,
  Err(:final failure) => throw TestFailure('expected Ok, got $failure'),
};

void main() {
  livePlanLimits();
  liveFamilySetup();
  liveSosEscalation();
  final base = Platform.environment['FH_LIVE_API'];
  test(
    'mobile <-> server: sign-in, pairing, check-in, caregiver view, remind, SOS',
    () async {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final phone = '09${(stamp % 100000000).toString().padLeft(8, '0')}';
      const pw = 'mobile-live-1';

      // --- adult signs up with a phone number (as the form allows)
      final adultApi = ApiClient(baseUrl: base!, tokens: _Tokens());
      final auth = HttpAuthRepository(adultApi);
      final me = ok(await auth.register('Mẹ Hà', phone, pw));
      expect(
        (me.name, me.hasFamily, me.role),
        ('Mẹ Hà', false, UserRole.admin),
      );
      expect(
        await auth.login(phone, 'wrong-password'),
        isA<Err<AuthUser>>().having(
          (e) => e.failure,
          'failure',
          isA<PermissionFailure>(),
        ),
      );
      final again = ok(await auth.login(phone, pw));
      expect(again.name, 'Mẹ Hà');

      // --- adult sets up a family, a member (with a phone) and a routine opening in ~1 minute
      final fam =
          (await adultApi.post('/families', body: {'name': 'Nhà Live'}))!['id']
              as String;
      // members + pairing through the app's own repositories (the selected family is the demo slug 'nguyen': resolved to the real one)
      final resolver = FamilyResolver(adultApi);
      final members = HttpMembersRepository(adultApi, resolver);
      expect(
        await members.add(
          'nguyen',
          name: 'Con',
          phone: '0911111111',
          role: UserRole.caregiver,
          mode: AppThemeMode.standard,
        ),
        isA<Err<Member>>().having(
          (e) => e.failure,
          'failure',
          isA<ValidationFailure>(),
        ),
        reason: 'adults join by invitation',
      );
      final grandma = ok(
        await members.add(
          'nguyen',
          name: 'Bà',
          phone: '0987654321',
          role: UserRole.member,
          mode: AppThemeMode.senior,
        ),
      );
      final mem = grandma.id;
      final roster = ok(await members.all('nguyen'));
      expect(roster.map((m) => (m.name, m.role)).toList(), [
        ('Mẹ Hà', UserRole.admin),
        ('Bà', UserRole.member),
      ]);
      ok(
        await members.save(
          Member(
            id: mem,
            name: 'Bà Lan',
            phone: '0987654321',
            role: UserRole.member,
            mode: AppThemeMode.senior,
          ),
        ),
      );
      expect(ok(await members.all('nguyen')).last.name, 'Bà Lan');

      final opens = DateTime.now().toUtc().add(const Duration(minutes: 1));
      await adultApi.post(
        '/families/$fam/routines',
        body: {
          'member_id': mem,
          'type': 'medication',
          'timezone': 'UTC',
          'grace_minutes': 30,
          'local_time':
              '${opens.hour.toString().padLeft(2, '0')}:${opens.minute.toString().padLeft(2, '0')}',
        },
      );
      final adultPairing = PairingApi(adultApi, resolver);
      expect(ok(await adultPairing.hasDevice('nguyen', mem)), false);
      final code = ok(await adultPairing.issue('nguyen', grandma));
      expect(code.code, hasLength(8));
      expect(code.link, 'familyhug://pair/${code.qrToken}');

      // --- the member's phone previews (not consumed), then pairs and gets a device-bound session
      final memberApi = ApiClient(baseUrl: base, tokens: _Tokens());
      final memberPairing = PairingApi(memberApi, FamilyResolver(memberApi));
      final seen = ok(await memberPairing.preview(code.code));
      expect((seen.name, seen.mode), ('Bà Lan', AppThemeMode.senior));
      ok(await memberPairing.preview(code.code)); // still usable
      final signedIn = ok(await memberPairing.redeem(code.code));
      expect(
        (signedIn.name, signedIn.role, signedIn.memberId),
        ('Bà Lan', UserRole.member, mem),
      );
      expect(
        await memberPairing.redeem(code.code),
        isA<Err<PairCode>>(),
        reason: 'single use',
      );
      expect(await memberPairing.sessionAlive(), isTrue);
      expect(ok(await adultPairing.hasDevice('nguyen', mem)), true);
      final occurrences =
          (await memberApi.get('/member/occurrences'))!['occurrences'] as List;
      expect(occurrences, isNotEmpty);
      final occId = (occurrences.first as Map<String, dynamic>)['id'] as String;

      final checkin = HttpCheckInRepository(memberApi);
      final early = ok(await checkin.fetch(occId));
      expect(early.status, OccurrenceStatus.notDue);
      expect(early.question, 'Bạn đã uống thuốc chưa?');
      expect(early.recipients, ['Mẹ Hà']);
      expect(
        await checkin.confirm(occId),
        isA<Err<DateTime>>().having(
          (e) => e.failure,
          'failure',
          isA<ValidationFailure>(),
        ),
        reason: 'not due yet',
      );

      // --- wait for the server-side window to open (no device clock involved)
      for (
        var i = 0;
        i < 40 &&
            ok(await checkin.fetch(occId)).status != OccurrenceStatus.pending;
        i++
      ) {
        await Future<void>.delayed(const Duration(seconds: 5));
      }
      expect(ok(await checkin.fetch(occId)).status, OccurrenceStatus.pending);

      final t1 = ok(await checkin.confirm(occId));
      final t2 = ok(await checkin.confirm(occId)); // retry / duplicate
      expect(t2, t1, reason: 'same logical confirmation, same server time');
      expect(ok(await checkin.fetch(occId)).status, OccurrenceStatus.confirmed);

      // --- caregiver dashboard sees it, can remind
      final family = HttpFamilyRepository(
        adultApi,
        const SystemClock(),
        FamilyResolver(adultApi),
      );
      final refs = ok(await family.families());
      expect((refs.single.roleLabel, refs.single.memberCount), ('Chủ nhóm', 1));
      final ov = ok(await family.overview(fam));
      expect(ov.name, 'Nhà Live');
      expect(ov.members.single.name, 'Bà Lan');
      expect(ov.members.single.phone, '0987654321');
      expect(ov.members.single.status, MemberStatus.confirmed);
      expect(ov.members.single.confirmedAt!.toUtc(), t1.toUtc());
      final r1 = ok(await family.remind(fam, mem));
      expect(
        ok(await family.remind(fam, mem)),
        r1,
        reason: 'repeat taps in the window are one reminder',
      );

      // --- SOS: accepted by the server, repeated taps collapse onto one open request
      final sos = HttpSosRepository(memberApi);
      final s1 = ok(await sos.send());
      final s2 = ok(await sos.send());
      expect(s2.id, s1.id);
      expect(ok(await family.overview(fam)).sosToday, 1);

      // --- schedules through the app's repository (one server routine per person)
      final schedules = HttpSchedulesRepository(
        adultApi,
        resolver,
        const SystemClock(),
      );
      final meal = ok(
        await schedules.save(
          Schedule(
            id: '',
            familyId: 'nguyen',
            memberIds: [mem],
            kind: CheckKind.meal,
            minutes: 12 * 60,
            weekdays: {1, 2, 3, 4, 5},
            rules: const ReminderRules(overdueAfterMin: 60),
          ),
        ),
      );
      expect(
        (meal.kind, meal.minutes, meal.rules.overdueAfterMin),
        (CheckKind.meal, 720, 60),
      );
      expect(meal.weekdays, {1, 2, 3, 4, 5});
      expect(ok(await schedules.all('nguyen')), hasLength(2));
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final paused = ok(
        await schedules.save(
          meal.copyWith(
            minutes: 13 * 60,
            pausedUntil: DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
          ),
        ),
      );
      expect((paused.minutes, paused.isPaused(DateTime.now())), (780, true));
      final resumed = ok(
        await schedules.save(
          Schedule(
            id: paused.id,
            familyId: paused.familyId,
            memberIds: paused.memberIds,
            kind: paused.kind,
            minutes: paused.minutes,
            weekdays: paused.weekdays,
            rules: paused.rules,
          ),
        ),
      );
      expect(
        (resumed.isPaused(DateTime.now()), resumed.pausedUntil),
        (false, null),
      );
      ok(await schedules.delete(meal.id));
      expect(ok(await schedules.all('nguyen')), hasLength(1));

      // --- activity feed: derived by the server, acknowledgement and read marks per account
      final activity = HttpActivityRepository(adultApi, resolver);
      final feed = ok(await activity.all('nguyen'));
      final kinds = feed.map((e) => e.kind).toSet();
      expect(
        kinds,
        containsAll([EventKind.confirmed, EventKind.sosSent, EventKind.joined]),
      );
      final sosEvent = feed.firstWhere((e) => e.kind == EventKind.sosSent);
      expect(sosEvent.acks, isEmpty);
      final acked = ok(await activity.acknowledge(sosEvent.id, ''));
      expect(acked.acks, hasLength(1));
      ok(await activity.markRead([sosEvent.id]));
      expect(
        ok(
          await activity.all('nguyen'),
        ).firstWhere((e) => e.id == sosEvent.id).read,
        isTrue,
      );

      // --- revoking the device (organizer) ends the member's access immediately
      ok(await adultPairing.revokeMember('nguyen', mem));
      expect(await memberPairing.sessionAlive(), isFalse);
      expect(
        await checkin.fetch(occId),
        isA<Err<Occurrence>>().having(
          (e) => e.failure,
          'failure',
          isA<PermissionFailure>(),
        ),
      );
      ok(await members.remove(mem));
      expect(ok(await members.all('nguyen')).length, 1);
    },
    skip: base == null ? 'set FH_LIVE_API to run against a real server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

class _Source implements PushTokenSource {
  @override
  Future<String?> current() async =>
      'fcm-live-${DateTime.now().microsecondsSinceEpoch}-0123456789';
  @override
  Stream<String> get changes => const Stream.empty();
}

void liveFamilySetup() {
  final base = Platform.environment['FH_LIVE_API'];
  test(
    'family setup by code and push token registration against the real server',
    () async {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      const pw = 'mobile-live-2';
      final ownerApi = ApiClient(baseUrl: base!, tokens: _Tokens());
      final joinerApi = ApiClient(baseUrl: base, tokens: _Tokens());
      await HttpAuthRepository(
        ownerApi,
      ).register('Chủ nhóm', 'owner$stamp@live.test', pw);
      await HttpAuthRepository(
        joinerApi,
      ).register('Người thân', 'joiner$stamp@live.test', pw);
      final owner = HttpFamilySetupRepository(
        ownerApi,
        FamilyResolver(ownerApi),
      );
      final joiner = HttpFamilySetupRepository(
        joinerApi,
        FamilyResolver(joinerApi),
      );

      final invite = ok(await owner.createFamily('Gia đình Live'));
      expect(
        (
          invite.familyName,
          invite.code.length,
          invite.id != null,
          invite.revoked,
        ),
        ('Gia đình Live', 8, true, false),
      );
      final preview = ok(await joiner.preview(invite.code.toLowerCase()));
      expect(
        (preview.name, preview.adminName, preview.memberCount),
        ('Gia đình Live', 'Chủ nhóm', 1),
      );

      final renewed = ok(await owner.renew(invite));
      expect(renewed.code, isNot(invite.code));
      expect(
        await joiner.preview(invite.code),
        isA<Err<FamilyPreview>>(),
        reason: 'old code dies on renew',
      );
      final role = ok(await joiner.join(renewed.code));
      expect(role, UserRole.caregiver);
      expect(
        await joiner.join(renewed.code),
        isA<Err<UserRole>>(),
        reason: 'single use',
      );
      final joinerFamilies =
          (await joinerApi.get('/families'))!['families'] as List;
      expect(joinerFamilies, hasLength(1));

      final extra = ok(await owner.renew(renewed));
      ok(await owner.revoke(extra));
      expect(await joiner.preview(extra.code), isA<Err<FamilyPreview>>());

      // push token: adult registers; the same token moving to another account rebinds
      final reg = PushRegistrar(ownerApi, _Source(), platform: () => 'android');
      expect(await reg.sync(), isTrue);
    },
    skip: base == null ? 'set FH_LIVE_API to run against a real server' : false,
    timeout: const Timeout(Duration(minutes: 1)),
  );
}

void liveSosEscalation() {
  final base = Platform.environment['FH_LIVE_API'];
  test(
    'SOS escalation settings, nearby helper role and honest status against the real server',
    () async {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      const pw = 'mobile-live-3';
      final ownerApi = ApiClient(baseUrl: base!, tokens: _Tokens());
      final helperApi = ApiClient(baseUrl: base, tokens: _Tokens());
      await HttpAuthRepository(
        ownerApi,
      ).register('Chủ nhóm', 'sosowner$stamp@live.test', pw);
      await HttpAuthRepository(
        helperApi,
      ).register('Cô hàng xóm', 'soshelper$stamp@live.test', pw);
      final resolver = FamilyResolver(ownerApi);
      await ownerApi.post('/families', body: {'name': 'Nhà SOS'});
      final members = HttpMembersRepository(ownerApi, resolver);
      final grandma = ok(
        await members.add(
          'x',
          name: 'Bà',
          phone: '0987654321',
          role: UserRole.member,
          mode: AppThemeMode.senior,
        ),
      );
      final pairing = PairingApi(ownerApi, resolver);
      final code = ok(await pairing.issue('x', grandma));
      final memberApi = ApiClient(baseUrl: base, tokens: _Tokens());
      ok(
        await PairingApi(
          memberApi,
          FamilyResolver(memberApi),
        ).redeem(code.code),
      );

      final settings = SosSettingsApi(ownerApi, resolver);
      final p0 = ok(await settings.policy('x'));
      expect(
        (p0.intervalSeconds, p0.escalateToNearby),
        (180, false),
        reason: 'escalation is off by default',
      );
      expect(
        await settings.setPolicy(
          'x',
          const SosPolicy(intervalSeconds: 30, escalateToNearby: true),
        ),
        isA<Err<SosPolicy>>().having(
          (e) => e.failure,
          'f',
          isA<ValidationFailure>(),
        ),
      );
      final p1 = ok(
        await settings.setPolicy(
          'x',
          const SosPolicy(
            intervalSeconds: 240,
            escalateToNearby: true,
            locationLabel: '12 Nguyễn Trãi',
          ),
        ),
      );
      expect(
        (p1.intervalSeconds, p1.escalateToNearby, p1.locationLabel),
        (240, true, '12 Nguyễn Trãi'),
      );
      ok(await settings.setConsent('x', grandma.id, agreed: true));
      expect(
        ok(await settings.policy('x')).consentedMemberIds,
        [grandma.id],
        reason: 'the screen shows who consented from the server',
      );

      final contact = ok(await settings.addContact('x', 'Cô Lan'));
      expect((contact.status, contact.code!.length), ('invited', 8));
      final helper = SosSettingsApi(helperApi, FamilyResolver(helperApi));
      ok(await helper.acceptRole(contact.code!.toLowerCase()));
      expect(
        await helper.acceptRole(contact.code!),
        isA<Err<void>>(),
        reason: 'single use',
      );
      expect(ok(await settings.contacts('x')).single.status, 'accepted');
      expect(
        await helper.policy('x'),
        isA<Err<SosPolicy>>(),
        reason: 'a helper does not see family settings',
      );

      // member presses SOS: first stage, honest label; the helper is NOT involved yet
      final sos = HttpSosRepository(memberApi);
      final receipt = ok(await sos.send());
      final st = ok(await sos.status(receipt.id));
      expect(
        (st.state, st.tier, st.attempt, st.unanswered, st.label),
        ('active', 1, 1, false, 'Đã gửi cho người thân'),
      );
      expect(
        await helper.helperInfo(receipt.id),
        isA<Err<HelperInfo>>().having(
          (e) => e.failure,
          'f',
          isA<NotFoundFailure>(),
        ),
      );
      expect(await helper.acknowledge(receipt.id), isA<Err<void>>());

      // the organizer acknowledges: the member sees "somebody received it", nothing about help arriving
      ok(await settings.acknowledge(receipt.id));
      expect(ok(await sos.status(receipt.id)).label, 'Có người đã nhận tin');

      // withdrawing consent and revoking the helper are possible at any time
      ok(await settings.setConsent('x', grandma.id, agreed: false));
      expect(ok(await settings.policy('x')).consentedMemberIds, isEmpty);
      ok(await settings.revokeContact(contact.id));
      expect(ok(await settings.contacts('x')), isEmpty);
    },
    skip: base == null ? 'set FH_LIVE_API to run against a real server' : false,
    timeout: const Timeout(Duration(minutes: 1)),
  );
}

void livePlanLimits() {
  final base = Platform.environment['FH_LIVE_API'];
  test(
    'free plan: 1 family and 2 members, refused with details the app understands; usage is reported',
    () async {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final email = 'plan$stamp@live.test';
      final api = ApiClient(baseUrl: base!, tokens: _Tokens());
      await HttpAuthRepository(api).register('Chủ gói', email, 'mobile-live-4');
      final resolver = FamilyResolver(api);
      final setup = HttpFamilySetupRepository(api, resolver);
      ok(await setup.createFamily('Nhà một'));
      expect(await setup.createFamily('Nhà hai'), isA<Err<FamilyInvite>>().having((e) => e.failure, 'f', isA<PlanLimitFailure>().having((f) => (f.limit, f.max), 'limit', ('families', 1))));

      final members = HttpMembersRepository(api, resolver);
      ok(await members.add('x', name: 'Bà', phone: '0900000001', role: UserRole.member, mode: AppThemeMode.senior));
      ok(await members.add('x', name: 'Ông', phone: '0900000002', role: UserRole.member, mode: AppThemeMode.senior));
      final third = await members.add('x', name: 'Bé', phone: '0900000003', role: UserRole.member, mode: AppThemeMode.kids);
      expect(third, isA<Err<Member>>().having((e) => e.failure, 'f', isA<PlanLimitFailure>().having((f) => (f.limit, f.max, f.used), 'details', ('members', 2, 2))));

      final e = ok(await HttpEntitlementsRepository(api).current());
      expect((e.plan, e.familiesUsed, e.limits.maxFamilies, e.membersUsed, e.limits.maxMembers), ('free', 1, 1, 2, 2));
      expect(e.plans['family_plus']!.maxMembers, greaterThan(2));
      // safety stays free: the check-in/SOS endpoints are not gated (covered by the server tests); print the account for the manual upgrade step
      // ignore: avoid_print
      print('LIVE_PLAN_ACCOUNT=$email');
    },
    skip: base == null ? 'set FH_LIVE_API to run against a real server' : false,
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
