import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../../activity/presentation/activity_controller.dart';
import '../../family/presentation/family_controller.dart';
import '../../family_setup/presentation/setup_screens.dart' show modeTitle;
import '../../members/domain/members.dart';
import '../../members/presentation/members_controller.dart';
import '../../members/presentation/members_screens.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../../subscription/presentation/upgrade_screen.dart' show entitlementsProvider;
import '../../../shared/tr.dart';
import '../domain/settings.dart';
import 'settings_controller.dart';

/// L01 Profile hub (tab). Everything personal is one row away.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final isAdmin = s.role.seesFamily;
    final family = ref.watch(familyControllerProvider).value?.name ?? '';
    return PageScaffold(
      title: 'Cá nhân',
      children: [
        AppCard(
          tint: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
          child: Row(
            children: [
              AppAvatar(name: s.displayName, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.displayName,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (family.isNotEmpty) Text(family),
                    const Gap(6),
                    StatusChip(
                      label: s.role.title,
                      tone: StatusTone.info,
                      icon: AppIcon.shield,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('Của tôi'),
        SettingRow(
          title: 'Chỉnh sửa hồ sơ',
          icon: AppIcon.edit,
          onTap: () => context.push('/profile/edit'),
        ),
        const Gap(8),
        SettingRow(
          title: 'Kiểu giao diện',
          subtitle: modeTitle(s.mode),
          icon: AppIcon.sliders,
          onTap: () => context.push('/settings/mode'),
        ),
        const Gap(8),
        SettingRow(
          title: 'Trợ năng',
          subtitle: 'Cỡ chữ, rung, chuyển động',
          icon: AppIcon.eye,
          onTap: () => context.push('/settings/accessibility'),
        ),
        const Gap(8),
        SettingRow(
          title: 'Cài đặt thông báo',
          icon: AppIcon.bell,
          onTap: () => context.push('/settings/notifications'),
        ),
        const Gap(8),
        SettingRow(
          title: 'Liên hệ khẩn cấp',
          icon: AppIcon.phone,
          onTap: () => context.push('/settings/contacts'),
        ),
        const Gap(8),
        if (ref.watch(apiEnabledProvider)) ...[
          SettingRow(
            title: 'Gói của bạn',
            subtitle: ref.watch(entitlementsProvider).whenOrNull(data: (e) => e.title),
            icon: AppIcon.sparkles,
            onTap: () => context.push('/settings/upgrade'),
          ),
          const Gap(8),
          // Server mode only: these need the server to deliver alerts to people outside the family.
          if (s.role.canChangeRoles) ...[
            SettingRow(
              title: 'Người hỗ trợ gần',
              subtitle: 'Báo hàng xóm khi người thân chưa phản hồi',
              icon: AppIcon.shield,
              onTap: () => context.push('/settings/sos-escalation'),
            ),
            const Gap(8),
          ],
          SettingRow(
            title: 'Tôi là người hỗ trợ gần',
            subtitle: 'Nhận vai trò bằng mã của một gia đình',
            icon: AppIcon.users,
            onTap: () => context.push('/settings/sos-helper'),
          ),
          const Gap(8),
        ],
        SettingRow(
          title: 'Trợ giúp khẩn cấp',
          subtitle: 'Gọi 115, gọi người thân, gửi yêu cầu giúp đỡ',
          icon: AppIcon.sos,
          onTap: () => context.push('/emergency'),
        ),
        const Gap(8),
        SettingRow(
          title: 'Quyền riêng tư',
          icon: AppIcon.lock,
          onTap: () => context.push('/settings/privacy'),
        ),
        const Gap(8),
        SettingRow(
          title: 'Lịch sử',
          icon: AppIcon.clock,
          onTap: () => context.push('/history'),
        ),
        if (isAdmin) ...[
          const SectionTitle('Quản lý gia đình'),
          SettingRow(
            title: 'Thành viên và phân quyền',
            icon: AppIcon.users,
            onTap: () => context.push('/admin/members'),
          ),
          const Gap(8),
          SettingRow(
            title: 'Chuyển gia đình',
            icon: AppIcon.swap,
            onTap: () => context.push('/admin/switch'),
          ),
          if (s.role.canAddMembers) ...[
            const Gap(8),
            SettingRow(
              title: 'Mời thành viên',
              icon: AppIcon.share,
              onTap: () => context.push('/admin/invite'),
            ),
          ],
        ],
        const Gap(20),
        SettingRow(
          title: 'Đăng xuất',
          icon: AppIcon.logout,
          destructive: true,
          onTap: () => ref.read(sessionProvider.notifier).signOut(),
        ),
      ],
    );
  }
}

/// L02 Edit profile. Saves for real (session + settings are persisted).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditState();
}

class _EditState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(sessionProvider).displayName;
    _phone.text = ref.read(settingsControllerProvider).phone;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? get _phoneError =>
      _phone.text.trim().isEmpty ? null : MemberRules.phone(_phone.text);

  void _save() {
    setState(() => _tried = true);
    if (MemberRules.name(_name.text) != null || _phoneError != null) return;
    ref.read(sessionProvider.notifier).setName(_name.text.trim());
    ref.read(settingsControllerProvider.notifier).setPhone(_phone.text.trim());
    popOr(context, '/profile');
    toast(context, 'Đã lưu hồ sơ');
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Chỉnh sửa hồ sơ',
    bottom: AppButton(label: 'Lưu', onPressed: _save),
    children: [
      Center(
        child: AppAvatar(name: _name.text.isEmpty ? '?' : _name.text, size: 88),
      ),
      const Gap(16),
      AppTextField(
        label: 'Tên gọi',
        controller: _name,
        onChanged: (_) => setState(() {}),
        error: _tried ? MemberRules.name(_name.text) : null,
      ),
      const Gap(),
      AppTextField(
        label: 'Số điện thoại (không bắt buộc)',
        controller: _phone,
        keyboard: TextInputType.phone,
        maxLength: 10,
        error: _tried ? _phoneError : null,
      ),
    ],
  );
}

/// L03 Accessibility. Text size applies to the whole app immediately.
class AccessibilityScreen extends ConsumerWidget {
  const AccessibilityScreen({super.key});
  static const _labels = ['Mặc định', 'Lớn', 'Rất lớn', 'Lớn nhất'];
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(settingsControllerProvider);
    final ctl = ref.read(settingsControllerProvider.notifier);
    return PageScaffold(
      title: 'Trợ năng',
      children: [
        Text('Giao diện', style: Theme.of(context).textTheme.headlineMedium),
        const Gap(8),
        Wrap(
          spacing: 8,
          children: [
            for (final (m, label) in [
              (ThemeMode.system, 'Theo máy'),
              (ThemeMode.light, 'Sáng'),
              (ThemeMode.dark, 'Tối'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: st.appearance == m,
                onSelected: (_) => ctl.setAppearance(m),
              ),
          ],
        ),
        const Gap(16),
        Text('Ngôn ngữ', style: Theme.of(context).textTheme.headlineMedium),
        const Gap(8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Tiếng Việt'),
              selected: st.lang == AppLang.vi,
              onSelected: (_) => ctl.setLang(AppLang.vi),
            ),
            ChoiceChip(
              label: const Text('English'),
              selected: st.lang == AppLang.en,
              onSelected: (_) => ctl.setLang(AppLang.en),
            ),
          ],
        ),
        const Gap(16),
        Text('Cỡ chữ', style: Theme.of(context).textTheme.headlineMedium),
        const Gap(8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < AppSettings.textScales.length; i++)
              ChoiceChip(
                label: Text(_labels[i]),
                selected: st.textScale == AppSettings.textScales[i],
                onSelected: (_) => ctl.setTextScale(AppSettings.textScales[i]),
              ),
          ],
        ),
        const Gap(12),
        const AppCard(
          child: Text(
            'Chữ xem trước: Hôm nay bà có khỏe không?',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const Gap(16),
        ToggleRow(
          title: 'Rung khi hoàn tất',
          subtitle: 'Rung nhẹ sau khi xác nhận hoặc gửi Cần giúp',
          value: st.haptics,
          onChanged: ctl.setHaptics,
        ),
        const Gap(8),
        ToggleRow(
          title: 'Giảm chuyển động',
          subtitle: 'Tắt hiệu ứng chuyển cảnh',
          value: st.reduceMotion,
          onChanged: ctl.setReduceMotion,
        ),
        const Gap(8),
        SettingRow(
          title: 'Kiểu giao diện',
          subtitle: 'Tiêu chuẩn, Người lớn tuổi, Trẻ em',
          icon: AppIcon.sliders,
          onTap: () => context.push('/settings/mode'),
        ),
      ],
    );
  }
}

/// L04 My notification settings (same form the admin uses for others, G02).
class MyNotificationsScreen extends ConsumerWidget {
  const MyNotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).userId;
    final m = ref
        .watch(membersControllerProvider)
        .value
        ?.where((x) => x.id == me)
        .firstOrNull;
    return PageScaffold(
      title: 'Cài đặt thông báo',
      children: [
        if (m == null)
          const EmptyState(title: 'Đang tải…')
        else
          NotificationPrefsSection(
            prefs: m.prefs,
            onChanged: (p) =>
                ref.read(membersControllerProvider.notifier).setPrefs(m.id, p),
          ),
        const Gap(16),
        AppButton(
          label: 'Bật thông báo trên máy này',
          icon: AppIcon.bell,
          variant: AppButtonVariant.secondary,
          onPressed: () async {
            bool ok;
            try {
              ok = await ref
                  .read(notificationServiceProvider)
                  .requestPermission();
            } on Object {
              ok = false;
            }
            if (context.mounted) {
              toast(
                context,
                ok
                    ? 'Đã bật thông báo'
                    : 'Chưa được cấp quyền. Mở Cài đặt của máy để bật.',
              );
            }
          },
        ),
      ],
    );
  }
}

/// L05 Emergency contacts: first one is primary and is what the Home call buttons dial.
class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});
  @override
  ConsumerState<ContactsScreen> createState() => _ContactsState();
}

class _ContactsState extends ConsumerState<ContactsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _tried = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _add() {
    setState(() {
      _tried = true;
      _error = null;
    });
    if (MemberRules.name(_name.text) != null ||
        MemberRules.phone(_phone.text) != null) {
      return;
    }
    final err = ref
        .read(settingsControllerProvider.notifier)
        .addContact(
          EmergencyContact(name: _name.text.trim(), phone: _phone.text.trim()),
        );
    setState(() => _error = err);
    if (err == null) {
      _name.clear();
      _phone.clear();
      setState(() => _tried = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(settingsControllerProvider);
    final ctl = ref.read(settingsControllerProvider.notifier);
    return PageScaffold(
      title: 'Liên hệ khẩn cấp',
      children: [
        Text(
          'Số đầu tiên là số chính: nút Gọi ở màn hình chính sẽ gọi số này.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const Gap(12),
        if (st.contacts.isEmpty)
          const AppCard(
            child: Text(
              'Chưa có liên hệ nào. Thêm ít nhất một người để nút Gọi hoạt động.',
            ),
          ),
        for (var i = 0; i < st.contacts.length; i++) ...[
          SettingRow(
            title: st.contacts[i].name,
            subtitle: '${st.contacts[i].phone}${i == 0 ? ' · Số chính' : ''}',
            avatarName: st.contacts[i].name,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (i > 0)
                  AppNavigationButton(
                    role: NavigationButtonRole.makePrimary,
                    style: NavigationButtonStyle.plain,
                    onPressed: () => ctl.makePrimary(st.contacts[i]),
                  ),
                AppNavigationButton(
                  role: NavigationButtonRole.delete,
                  style: NavigationButtonStyle.plain,
                  onPressed: () {
                    final c = st.contacts[i];
                    ctl.removeContact(c);
                    toast(
                      context,
                      'Đã xóa ${c.name}',
                      undo: () => ctl.insertContact(i, c),
                    );
                  },
                ),
              ],
            ),
          ),
          const Gap(8),
        ],
        const SectionTitle('Thêm liên hệ'),
        AppTextField(
          label: 'Tên',
          controller: _name,
          error: _tried ? MemberRules.name(_name.text) : null,
        ),
        const Gap(),
        AppTextField(
          label: 'Số điện thoại',
          controller: _phone,
          keyboard: TextInputType.phone,
          maxLength: 10,
          error: (_tried ? MemberRules.phone(_phone.text) : null) ?? _error,
        ),
        const Gap(),
        AppButton(label: 'Thêm liên hệ', icon: AppIcon.plus, onPressed: _add),
      ],
    );
  }
}

/// L06 Privacy: lock-screen content, read receipts, leave family, delete account.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action,
  ) => showAppConfirm(
    context,
    title: title,
    message: body,
    confirmLabel: action,
    destructive: true,
  );

  /// Only the caller's own data: profile, contacts and their own history (right to export).
  static String _export(WidgetRef ref) {
    final s = ref.read(sessionProvider);
    final st = ref.read(settingsControllerProvider);
    final events = ref.read(visibleActivityProvider).value ?? const [];
    return const JsonEncoder.withIndent('  ').convert({
      'profile': {'name': s.displayName, 'phone': st.phone},
      'emergencyContacts': [for (final c in st.contacts) c.toJson()],
      'history': [
        for (final e in events)
          if (e.memberId == s.userId)
            {
              'kind': e.kind.name,
              'at': e.at.toIso8601String(),
              if (e.note != null) 'note': e.note,
            },
      ],
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(settingsControllerProvider);
    final ctl = ref.read(settingsControllerProvider.notifier);
    return PageScaffold(
      title: 'Quyền riêng tư',
      children: [
        ToggleRow(
          title: 'Ẩn nội dung trên màn hình khóa',
          subtitle: 'Thông báo chỉ hiện "Family Hug" cho đến khi bạn mở khóa',
          value: st.hideLockScreenContent,
          onChanged: ctl.setHideLock,
        ),
        const Gap(8),
        ToggleRow(
          title: 'Cho người nhà biết tôi đã đọc tin',
          subtitle: 'Tin Cần giúp luôn gửi xác nhận đã nhận',
          value: st.shareReadReceipts,
          onChanged: ctl.setReceipts,
        ),
        const SectionTitle('Dữ liệu'),
        if (ref.watch(sessionProvider).role == UserRole.admin) ...[
          SettingRow(
            title: 'Chuyển quyền quản trị',
            subtitle: 'Giao quản trị gia đình cho người khác',
            icon: AppIcon.swap,
            onTap: () => context.push('/settings/transfer'),
          ),
          const Gap(8),
        ],
        SettingRow(
          title: 'Xuất dữ liệu của tôi',
          subtitle: 'Sao chép hồ sơ và lịch sử của bạn (JSON)',
          icon: AppIcon.copy,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: _export(ref)));
            if (context.mounted) toast(context, 'Đã sao chép dữ liệu của bạn');
          },
        ),
        const Gap(8),
        SettingRow(
          title: 'Rời gia đình',
          subtitle: 'Bạn sẽ không còn thấy thông tin của gia đình này',
          icon: AppIcon.logout,
          destructive: true,
          onTap: () async {
            // Spec F02: the last organizer must hand over before leaving.
            final all = ref.read(membersControllerProvider).value ?? const [];
            final me = all
                .where((m) => m.id == ref.read(sessionProvider).userId)
                .firstOrNull;
            if (me != null && !MemberRules.canLoseAdmin(all, me)) {
              toast(
                context,
                'Hãy chuyển quyền quản trị cho người khác trước khi rời.',
              );
              return;
            }
            if (!await _confirm(
              context,
              'Rời gia đình?',
              'Bạn sẽ không nhận thông báo của gia đình này nữa. Bạn có thể tham gia lại bằng mã mời.',
              'Rời gia đình',
            )) {
              return;
            }
            ref.read(sessionProvider.notifier).leaveFamily();
          },
        ),
        const Gap(8),
        SettingRow(
          title: 'Xóa tài khoản',
          subtitle: 'Xóa hồ sơ và cài đặt trên máy này. Không thể hoàn tác.',
          icon: AppIcon.trash,
          destructive: true,
          onTap: () async {
            if (!await _confirm(
              context,
              'Xóa tài khoản?',
              'Hồ sơ và cài đặt của bạn sẽ bị xóa. Việc này không thể hoàn tác.',
              'Xóa tài khoản',
            )) {
              return;
            }
            ctl.reset();
            ref.read(sessionProvider.notifier).deleteAccount();
          },
        ),
      ],
    );
  }
}

/// Hand the family over to someone else. The new admin is set first so the family is never without one.
class TransferOwnerScreen extends ConsumerWidget {
  const TransferOwnerScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).userId;
    final others = [
      for (final m
          in ref.watch(membersControllerProvider).value ?? const <Member>[])
        if (m.id != me) m,
    ];
    return PageScaffold(
      title: 'Chuyển quyền quản trị',
      children: [
        const Text(
          'Chọn người sẽ làm quản trị viên. Bạn sẽ trở thành thành viên thường.',
        ),
        const Gap(),
        if (others.isEmpty)
          const EmptyState(
            title: 'Chưa có ai để chuyển',
            message: 'Hãy mời người thân tham gia trước.',
            icon: AppIcon.users,
          ),
        for (final m in others) ...[
          SettingRow(
            title: m.name,
            subtitle: roleTitle(m.role),
            avatarName: m.name,
            onTap: () async {
              final ok = await showAppConfirm(
                context,
                title: 'Chuyển quyền cho ${m.name}?',
                message:
                    'Bạn sẽ không còn quản lý gia đình. Chỉ quản trị viên mới đổi lại được.',
                confirmLabel: 'Chuyển quyền',
              );
              if (!ok) return;
              final ctl = ref.read(membersControllerProvider.notifier);
              await ctl.setRole(m.id, UserRole.admin);
              await ctl.setRole(me, UserRole.member);
            },
          ),
          const Gap(8),
        ],
      ],
    );
  }
}
