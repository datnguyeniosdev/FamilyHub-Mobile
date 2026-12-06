import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/adaptive.dart';
import '../../../shared/page.dart';
import '../../family_setup/presentation/setup_screens.dart'
    show modeHint, modeIcon, modeTitle;
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../domain/members.dart';
import 'members_controller.dart';

String roleTitle(UserRole r) => r.title;

Widget _loading(
  WidgetRef ref,
  AsyncValue<List<Member>> v,
  Widget Function(List<Member>) data,
) => v.when(
  loading: () => const Center(child: CircularProgressIndicator()),
  error: (_, _) => Center(
    child: AppButton(
      label: 'Thử lại',
      onPressed: () => ref.invalidate(membersControllerProvider),
    ),
  ),
  data: data,
);

/// Notification switches for one person. Used by admin (G02) for any member and by L04 for yourself.
class NotificationPrefsSection extends StatelessWidget {
  const NotificationPrefsSection({
    required this.prefs,
    required this.onChanged,
    super.key,
  });
  final NotificationPrefs prefs;
  final ValueChanged<NotificationPrefs> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ChoiceCard(
        title: 'Peace of Mind',
        subtitle: 'Chỉ báo khi cần chú ý và khi có SOS (khuyên dùng)',
        icon: AppIcon.shield,
        selected: !prefs.confirmations,
        onTap: () => onChanged(prefs.copyWith(confirmations: false)),
      ),
      const Gap(8),
      ChoiceCard(
        title: 'Stay Connected',
        subtitle:
            'Báo thêm mỗi khi có người xác nhận. Bảng tổng quan luôn cập nhật.',
        icon: AppIcon.heart,
        selected: prefs.confirmations,
        onTap: () => onChanged(prefs.copyWith(confirmations: true)),
      ),
      const Gap(12),
      ToggleRow(
        title: 'Nhắc xác nhận',
        subtitle: 'Báo khi đến giờ xác nhận',
        value: prefs.reminders,
        onChanged: (v) => onChanged(prefs.copyWith(reminders: v)),
      ),
      const Gap(8),
      ToggleRow(
        title: 'Cảnh báo quá hạn',
        subtitle: 'Báo khi có người chưa xác nhận đúng giờ',
        value: prefs.overdueAlerts,
        onChanged: (v) => onChanged(prefs.copyWith(overdueAlerts: v)),
      ),
      const Gap(8),
      const ToggleRow(
        title: 'Cảnh báo Cần giúp (SOS)',
        subtitle: 'Luôn bật để không bỏ lỡ khẩn cấp',
        value: true,
        onChanged: null,
        locked: true,
      ),
      const Gap(8),
      ToggleRow(
        title: 'Âm thanh và rung',
        value: prefs.sound,
        onChanged: (v) => onChanged(prefs.copyWith(sound: v)),
      ),
      const Gap(8),
      ToggleRow(
        title: 'Giờ yên tĩnh 22:00 - 06:00',
        subtitle: 'Tắt nhắc và quá hạn, SOS vẫn báo',
        value: prefs.quietHours,
        onChanged: (v) => onChanged(prefs.copyWith(quietHours: v)),
      ),
    ],
  );
}

/// One tap picks the style. Used by G05 (any person) and C05.
class ModePicker extends StatelessWidget {
  const ModePicker({required this.current, required this.onSelect, super.key});
  final AppThemeMode current;
  final ValueChanged<AppThemeMode> onSelect;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final m in AppThemeMode.values) ...[
        ChoiceCard(
          title: modeTitle(m),
          subtitle: modeHint(m),
          icon: modeIcon(m),
          selected: current == m,
          onTap: () => onSelect(m),
        ),
        const Gap(10),
      ],
    ],
  );
}

class _SelectedMember extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String id) => state = id;
}

/// Which member the right pane shows on a tablet.
final selectedMemberProvider = NotifierProvider<_SelectedMember, String?>(
  _SelectedMember.new,
);

/// G01 Member list (admin).
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, box) {
      // Tablet landscape: list and the person's settings side by side.
      final split = SplitView.fits(box);
      final sel = ref.watch(selectedMemberProvider);
      final list = SafeArea(
        child: _loading(ref, ref.watch(membersControllerProvider), (list) {
          if (list.isEmpty) {
            return const EmptyState(
              title: 'Chưa có thành viên',
              message: 'Mời người thân để bắt đầu.',
              icon: AppIcon.users,
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [
              for (final m in list) ...[
                SettingRow(
                  selected: split && sel == m.id,
                  title: m.name,
                  subtitle: '${roleTitle(m.role)} · ${modeTitle(m.mode)}',
                  avatarName: m.name,
                  trailing: const AppIconView(AppIcon.chevronRight, size: 22),
                  onTap: () => split
                      ? ref.read(selectedMemberProvider.notifier).set(m.id)
                      : context.push('/admin/members/${m.id}'),
                ),
                const Gap(10),
              ],
            ],
          );
        }),
      );
      return ScreenFrame(
        title: 'Thành viên',
        root: true,
        actions: [
          // G01: switch family from the header (spec V3.1).
          AppNavigationButton(
            role: NavigationButtonRole.switchFamily,
            onPressed: () => context.push('/admin/switch'),
          ),
        ],
        bottom: !ref.watch(sessionProvider).role.canAddMembers
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: AppButton(
                    label: 'Thêm thành viên',
                    icon: AppIcon.plus,
                    onPressed: () => context.push('/admin/members/add'),
                  ),
                ),
              ),
        body: split
            ? SplitView(
                master: list,
                detail: sel == null
                    ? const EmptyState(
                        title: 'Chọn một thành viên',
                        message: 'Chi tiết hiện ở đây.',
                        icon: AppIcon.users,
                      )
                    : MemberSettingsScreen(
                        key: ValueKey(sel),
                        id: sel,
                        embedded: true,
                      ),
              )
            : list,
      );
    },
  );
}

/// G02 Member detail: call, role (G04), style (G05) and that person's notification preferences.
class MemberSettingsScreen extends ConsumerWidget {
  const MemberSettingsScreen({
    required this.id,
    this.embedded = false,
    super.key,
  });
  final String id;

  /// Inside the right pane: no Back.
  final bool embedded;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ScreenFrame(
    title: 'Chi tiết thành viên',
    showBack: !embedded,
    body: ContentSafeArea(
      child: _loading(ref, ref.watch(membersControllerProvider), (list) {
        final m = list.where((x) => x.id == id).firstOrNull;
        if (m == null) {
          return const EmptyState(title: 'Không tìm thấy thành viên');
        }
        final ctl = ref.read(membersControllerProvider.notifier);
        final isMe = m.id == ref.read(sessionProvider).userId;
        final role = ref.watch(sessionProvider).role;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            AppCard(
              tint: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
              child: Row(
                children: [
                  AppAvatar(name: m.name, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text(m.phone),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Gap(),
            AppButton(
              label: 'Gọi ${m.name}',
              icon: AppIcon.phone,
              onPressed: () => ref.read(dialerProvider).dial(m.phone),
            ),
            const SectionTitle('Quyền và giao diện'),
            if (role.canAddMembers && !isMe)
              SettingRow(
                title: 'Mã đăng nhập',
                subtitle: 'Một mã dùng một lần, không cần mật khẩu',
                icon: AppIcon.shield,
                onTap: () => context.push('/admin/members/${m.id}/pair'),
              ),
            SettingRow(
              title: 'Phân quyền',
              subtitle: roleTitle(m.role),
              icon: AppIcon.shield,
              onTap: role.canChangeRoles
                  ? () => context.push('/admin/members/${m.id}/role')
                  : null,
            ),
            // Personal settings are never changed behind someone's back: only the organizer
            // or a guardian edits another person's style and notifications (spec F14).
            if (role.canAddMembers || isMe) ...[
              const Gap(10),
              SettingRow(
                title: 'Kiểu giao diện',
                subtitle: modeTitle(m.mode),
                icon: modeIcon(m.mode),
                onTap: () => context.push('/admin/members/${m.id}/mode'),
              ),
              const SectionTitle('Thông báo cho người này'),
              NotificationPrefsSection(
                prefs: m.prefs,
                onChanged: (p) => ctl.setPrefs(m.id, p),
              ),
            ],
            const Gap(20),
            if (!isMe && role.canRemoveMembers)
              SettingRow(
                title: 'Xóa khỏi gia đình',
                icon: AppIcon.trash,
                destructive: true,
                onTap: () async {
                  final err = await ctl.remove(m.id);
                  if (!context.mounted) return;
                  if (err != null) {
                    toast(context, err);
                  } else {
                    popOr(context, '/admin/members');
                    toast(context, 'Đã xóa ${m.name}');
                  }
                },
              ),
          ],
        );
      }),
    ),
  );
}

/// G03 Add member.
class AddMemberScreen extends ConsumerStatefulWidget {
  const AddMemberScreen({super.key});
  @override
  ConsumerState<AddMemberScreen> createState() => _AddState();
}

class _AddState extends ConsumerState<AddMemberScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  UserRole _role = UserRole.member;
  AppThemeMode _mode = AppThemeMode.standard;
  bool _tried = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? _limit;

  Future<void> _save() async {
    setState(() {
      _tried = true;
      _limit = null;
    });
    if (MemberRules.name(_name.text) != null ||
        MemberRules.phone(_phone.text) != null ||
        _busy) {
      return;
    }
    setState(() => _busy = true);
    final err = await ref
        .read(membersControllerProvider.notifier)
        .add(name: _name.text, phone: _phone.text, role: _role, mode: _mode);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      if (ref.read(membersControllerProvider.notifier).lastPlanLimit != null) {
        setState(() => _limit = err); // in place: a banner with the upgrade, not a vanishing toast
      } else {
        toast(context, err);
      }
    } else {
      popOr(context, '/admin/members');
      toast(context, 'Đã thêm ${_name.text.trim()}');
    }
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Thêm thành viên',
    bottom: AppButton(label: 'Thêm', loading: _busy, onPressed: _save),
    children: [
      if (_limit != null) ...[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_limit!),
              const Gap(8),
              AppButton(label: 'Xem gói Family Plus', variant: AppButtonVariant.secondary, onPressed: () => context.push('/settings/upgrade')),
            ],
          ),
        ),
        const Gap(),
      ],
      AppTextField(
        label: 'Tên gọi',
        controller: _name,
        error: _tried ? MemberRules.name(_name.text) : null,
        textInputAction: TextInputAction.next,
      ),
      const Gap(),
      AppTextField(
        label: 'Số điện thoại',
        controller: _phone,
        keyboard: TextInputType.phone,
        maxLength: 10,
        error: _tried ? MemberRules.phone(_phone.text) : null,
      ),
      const SectionTitle('Vai trò'),
      for (final r in UserRole.values) ...[
        ChoiceCard(
          title: roleTitle(r),
          subtitle: _roleHint(r),
          icon: AppIcon.shield,
          selected: _role == r,
          onTap: () => setState(() => _role = r),
        ),
        const Gap(10),
      ],
      const SectionTitle('Kiểu giao diện'),
      ModePicker(current: _mode, onSelect: (m) => setState(() => _mode = m)),
    ],
  );
}

String _roleHint(UserRole r) => r.hint;

/// G04 Permissions for one member. One tap changes the role; the last admin cannot be demoted.
class RoleScreen extends ConsumerWidget {
  const RoleScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(membersControllerProvider).value ?? const <Member>[];
    final m = list.where((x) => x.id == id).firstOrNull;
    return PageScaffold(
      title: 'Phân quyền',
      children: [
        if (m == null)
          const EmptyState(title: 'Không tìm thấy thành viên')
        else ...[
          Text(
            'Vai trò của ${m.name}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const Gap(12),
          for (final r in UserRole.values) ...[
            ChoiceCard(
              title: roleTitle(r),
              subtitle: _roleHint(r),
              icon: AppIcon.shield,
              selected: m.role == r,
              onTap: () async {
                final err = await ref
                    .read(membersControllerProvider.notifier)
                    .setRole(m.id, r);
                if (context.mounted && err != null) toast(context, err);
              },
            ),
            const Gap(10),
          ],
          const Gap(),
          const AppCard(
            child: Text(
              'Quản trị viên có thể thấy trạng thái xác nhận của mọi người. Gia đình luôn cần ít nhất một quản trị viên.',
            ),
          ),
        ],
      ],
    );
  }
}

/// G05 Style picker. [memberId] null means "me": applies instantly to this device.
class ModeScreen extends ConsumerWidget {
  const ModeScreen({this.memberId, super.key});
  final String? memberId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final other = memberId != null && memberId != s.userId;
    final m = other
        ? ref
              .watch(membersControllerProvider)
              .value
              ?.where((x) => x.id == memberId)
              .firstOrNull
        : null;
    final current = other ? (m?.mode ?? AppThemeMode.standard) : s.mode;
    return PageScaffold(
      title: 'Kiểu giao diện',
      children: [
        Text(
          other
              ? 'Chọn kiểu hợp với ${m?.name ?? 'người này'}. Người đó có thể tự đổi lại trong Cá nhân.'
              : 'Chọn kiểu hợp với bạn. Đổi ngay, không cần khởi động lại.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const Gap(16),
        ModePicker(
          current: current,
          onSelect: (mode) {
            if (other) {
              ref
                  .read(membersControllerProvider.notifier)
                  .setMode(memberId!, mode);
            } else {
              ref.read(sessionProvider.notifier).setMode(mode);
            }
          },
        ),
      ],
    );
  }
}
