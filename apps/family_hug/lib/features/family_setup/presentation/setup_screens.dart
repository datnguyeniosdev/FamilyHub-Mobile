import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../../family/presentation/family_controller.dart';
import '../../members/domain/members.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../domain/family_setup.dart';
import 'setup_controller.dart';

/// C01 Create or join.
class SetupStartScreen extends ConsumerWidget {
  const SetupStartScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => PageScaffold(
    title: 'Gia đình của bạn',
    showBack: false,
    children: [
      Text(
        'Bạn muốn bắt đầu thế nào?',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const Gap(16),
      ChoiceCard(
        title: 'Tạo gia đình mới',
        subtitle: 'Bạn sẽ là quản trị viên và mời người thân',
        icon: AppIcon.plus,
        selected: false,
        onTap: () => context.push('/family/setup/create'),
      ),
      const Gap(),
      ChoiceCard(
        title: 'Tham gia bằng mã',
        subtitle: 'Người thân đã gửi mã hoặc mã QR cho bạn',
        icon: AppIcon.qr,
        selected: false,
        onTap: () => context.push('/family/setup/join'),
      ),
      if (ref.watch(apiEnabledProvider)) ...[
        const Gap(),
        ChoiceCard(
          title: 'Tôi là người hỗ trợ gần',
          subtitle: 'Một gia đình nhờ bạn nhận cảnh báo khi người thân chưa phản hồi',
          icon: AppIcon.shield,
          selected: false,
          onTap: () => context.push('/settings/sos-helper'),
        ),
      ],
      const Gap(24),
      AppTextLink(
        'Đăng xuất',
        onPressed: () => ref.read(sessionProvider.notifier).signOut(),
      ),
    ],
  );
}

/// C02 Create family.
class CreateFamilyScreen extends ConsumerStatefulWidget {
  const CreateFamilyScreen({super.key});
  @override
  ConsumerState<CreateFamilyScreen> createState() => _CreateState();
}

class _CreateState extends ConsumerState<CreateFamilyScreen> {
  final _name = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (FamilySetupRules.familyName(_name.text) != null) return;
    if (await ref.read(setupControllerProvider.notifier).create(_name.text) &&
        mounted) {
      context.push('/family/setup/invite');
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(setupControllerProvider);
    return PageScaffold(
      title: 'Tạo gia đình',
      bottom: AppButton(
        label: 'Tạo gia đình',
        loading: st.busy,
        onPressed: _submit,
      ),
      children: [
        AppTextField(
          label: 'Tên gia đình',
          hint: 'Ví dụ: Gia đình Nguyễn',
          controller: _name,
          maxLength: 40,
          error: _tried ? FamilySetupRules.familyName(_name.text) : st.error,
          onSubmitted: (_) => _submit(),
        ),
        const Gap(8),
        Text(
          'Bạn có thể đổi tên sau trong phần Cài đặt.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

/// C03 Invite members: code, QR, copy/share, expiry, revoke.
class InviteScreen extends ConsumerWidget {
  const InviteScreen({this.onboarding = true, super.key});

  /// False when an existing admin invites more people: no "continue to personal setup".
  final bool onboarding;

  String _left(DateTime exp, DateTime now) {
    final h = exp.difference(now).inHours;
    return h <= 0 ? 'Đã hết hạn' : 'Hết hạn sau $h giờ';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(setupControllerProvider);
    final i = st.invite;
    final ctl = ref.read(setupControllerProvider.notifier);
    if (i == null) {
      return const PageScaffold(
        title: 'Mời thành viên',
        children: [
          EmptyState(
            title: 'Chưa có lời mời',
            message: 'Hãy tạo gia đình trước.',
          ),
        ],
      );
    }
    final dead =
        i.revoked || i.expiresAt.isBefore(ref.read(clockProvider).now());
    Future<void> copy(String what) async {
      await Clipboard.setData(ClipboardData(text: what));
      if (context.mounted) toast(context, 'Đã sao chép');
    }

    return PageScaffold(
      title: 'Mời thành viên',
      bottom: onboarding
          ? AppButton(
              label: 'Tiếp tục',
              onPressed: () => context.push('/family/setup/profile'),
            )
          : null,
      children: [
        AppCard(
          child: Column(
            children: [
              Text(
                i.familyName,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const Gap(12),
              Opacity(
                opacity: dead ? 0.25 : 1,
                child: QrImageView(
                  data: i.link,
                  size: 180,
                  semanticsLabel: 'Mã QR mời vào ${i.familyName}',
                ),
              ),
              const Gap(8),
              SelectableText(
                i.code,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                ),
              ),
              const Gap(4),
              StatusChip(
                label: i.revoked
                    ? 'Đã thu hồi'
                    : _left(i.expiresAt, ref.read(clockProvider).now()),
                tone: dead ? StatusTone.late : StatusTone.info,
                icon: dead ? AppIcon.alert : AppIcon.clock,
              ),
            ],
          ),
        ),
        const Gap(),
        if (dead)
          AppButton(label: 'Tạo mã mới', onPressed: ctl.renew)
        else ...[
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Sao chép mã',
                  icon: AppIcon.copy,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => copy(i.code),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Chia sẻ',
                  icon: AppIcon.share,
                  onPressed: () => copy(
                    'Vào ${i.familyName} trên Family Hug: ${i.link} (mã ${i.code})',
                  ),
                ),
              ),
            ],
          ),
          const Gap(),
          SettingRow(
            title: 'Thu hồi mã này',
            subtitle: 'Người chưa tham gia sẽ không dùng được nữa',
            icon: AppIcon.trash,
            destructive: true,
            onTap: ctl.revoke,
          ),
        ],
      ],
    );
  }
}

/// C04 Join by code: wrong/expired errors inline, then preview the group and ask for consent.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key});
  @override
  ConsumerState<JoinScreen> createState() => _JoinState();
}

class _JoinState extends ConsumerState<JoinScreen> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(setupControllerProvider);
    final p = st.preview;
    return PageScaffold(
      title: 'Tham gia gia đình',
      bottom: p == null
          ? AppButton(
              label: 'Kiểm tra mã',
              loading: st.busy,
              onPressed: () =>
                  ref.read(setupControllerProvider.notifier).lookup(_code.text),
            )
          : AppButton(
              label: 'Đồng ý tham gia',
              onPressed: () => context.push('/family/setup/profile'),
            ),
      children: [
        if (p == null) ...[
          AppTextField(
            label: 'Mã mời',
            hint: 'Ví dụ: NGUYEN24',
            controller: _code,
            error: st.error,
            onSubmitted: (_) =>
                ref.read(setupControllerProvider.notifier).lookup(_code.text),
          ),
          const Gap(),
          Text(
            'Hoặc quét mã QR bằng camera điện thoại rồi mở liên kết.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ] else ...[
          AppCard(
            tint: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
            child: Row(
              children: [
                AppAvatar(name: p.name, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Text(
                        '${p.memberCount} thành viên · Quản trị: ${p.adminName}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Gap(),
          const AppCard(
            child: Text(
              'Khi tham gia, quản trị viên có thể thấy bạn đã xác nhận hay chưa, và có thể gọi hoặc nhắc bạn. Bạn có thể rời nhóm bất cứ lúc nào.',
            ),
          ),
        ],
      ],
    );
  }
}

/// C05 Personal setup: display name and style. Saves for real, then lands on the matching Home.
class PersonalSetupScreen extends ConsumerStatefulWidget {
  const PersonalSetupScreen({super.key});
  @override
  ConsumerState<PersonalSetupScreen> createState() => _PersonalState();
}

class _PersonalState extends ConsumerState<PersonalSetupScreen> {
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(sessionProvider).displayName;
  }

  AppThemeMode _mode = AppThemeMode.standard;
  bool _tried = false;
  bool _stayConnected = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_name.text.trim().length < 2) return;
    final joining = ref.read(setupControllerProvider).joining;
    var role = joining ? UserRole.member : UserRole.admin;
    if (joining && ref.read(apiEnabledProvider)) {
      // Server: the code is used up now and the family decides the role.
      final joined = await ref.read(setupControllerProvider.notifier).join();
      if (joined == null || !mounted) return;
      role = joined;
    }
    if (_stayConnected && !joining) {
      // Spec F09: the adult picks the notification style at onboarding. Saved on the roster entry.
      final repo = ref.read(membersRepositoryProvider);
      final family = ref.read(selectedFamilyProvider);
      final me = ref.read(sessionProvider).userId;
      unawaited(_saveStay(repo, family, me));
    }
    ref.read(sessionProvider.notifier)
      ..setName(_name.text.trim())
      ..setMode(_mode)
      ..joinFamily(role: role);
  }

  static Future<void> _saveStay(
    MembersRepository repo,
    String family,
    String me,
  ) async {
    final all = (await repo.all(family)).valueOrNull ?? const <Member>[];
    final m = all.where((x) => x.id == me).firstOrNull;
    if (m != null) {
      await repo.save(m.copyWith(prefs: m.prefs.copyWith(confirmations: true)));
    }
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Thiết lập cá nhân',
    bottom: AppButton(label: 'Hoàn tất', onPressed: _save),
    children: [
      AppTextField(
        label: 'Tên gọi',
        controller: _name,
        error: _tried && _name.text.trim().length < 2
            ? 'Nhập tên gọi (ít nhất 2 ký tự)'
            : null,
      ),
      const SectionTitle('Kiểu giao diện'),
      for (final m in AppThemeMode.values) ...[
        ChoiceCard(
          title: modeTitle(m),
          subtitle: modeHint(m),
          icon: modeIcon(m),
          selected: _mode == m,
          onTap: () => setState(() => _mode = m),
        ),
        const Gap(10),
      ],
      if (!(ref.watch(setupControllerProvider).joining)) ...[
        const SectionTitle('Bạn muốn nhận thông báo thế nào?'),
        ChoiceCard(
          title: 'Peace of Mind',
          subtitle: 'Chỉ báo khi cần chú ý và khi có SOS (khuyên dùng)',
          icon: AppIcon.shield,
          selected: !_stayConnected,
          onTap: () => setState(() => _stayConnected = false),
        ),
        const Gap(10),
        ChoiceCard(
          title: 'Stay Connected',
          subtitle: 'Báo thêm mỗi khi có người xác nhận',
          icon: AppIcon.heart,
          selected: _stayConnected,
          onTap: () => setState(() => _stayConnected = true),
        ),
      ],
    ],
  );
}

String modeTitle(AppThemeMode m) => switch (m) {
  AppThemeMode.standard => 'Tiêu chuẩn',
  AppThemeMode.senior => 'Người lớn tuổi',
  AppThemeMode.kids => 'Trẻ em',
};
String modeHint(AppThemeMode m) => switch (m) {
  AppThemeMode.standard => 'Đầy đủ chức năng, thanh điều hướng phía dưới',
  AppThemeMode.senior => 'Chữ rất lớn, một nút tròn to ở giữa màn hình',
  AppThemeMode.kids => 'Màu tươi, nút lớn, ít chữ',
};
AppIcon modeIcon(AppThemeMode m) => switch (m) {
  AppThemeMode.standard => AppIcon.user,
  AppThemeMode.senior => AppIcon.eye,
  AppThemeMode.kids => AppIcon.smile,
};

/// Invite for an existing family (admin, from Profile): creates a code on first open.
class ExistingFamilyInviteScreen extends ConsumerStatefulWidget {
  const ExistingFamilyInviteScreen({super.key});
  @override
  ConsumerState<ExistingFamilyInviteScreen> createState() =>
      _ExistingInviteState();
}

class _ExistingInviteState extends ConsumerState<ExistingFamilyInviteScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final name = ref.read(familyControllerProvider).value?.name ?? 'Gia đình';
      if (ref.read(setupControllerProvider).invite?.familyName != name) {
        await ref.read(setupControllerProvider.notifier).create(name);
      }
    });
  }

  @override
  Widget build(BuildContext context) => const InviteScreen(onboarding: false);
}
