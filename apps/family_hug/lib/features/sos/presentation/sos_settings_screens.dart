import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../../members/domain/members.dart';
import '../../members/presentation/members_controller.dart';
import '../../session/domain/session.dart';
import '../data/sos_settings_api.dart';
import 'sos_settings_controller.dart';

const _intervals = {
  120: '2 phút',
  180: '3 phút',
  300: '5 phút',
  600: '10 phút',
};

/// Organizer: when the family does not answer an SOS, optionally tell the nearby helpers they chose.
/// Off by default. Needs each person's (or guardian's) consent and helpers who accepted. Never uses GPS.
class SosEscalationScreen extends ConsumerStatefulWidget {
  const SosEscalationScreen({super.key});
  @override
  ConsumerState<SosEscalationScreen> createState() => _SosEscalationState();
}

class _SosEscalationState extends ConsumerState<SosEscalationScreen> {
  final _label = TextEditingController();
  final _name = TextEditingController();
  bool? _on;
  int? _seconds;
  bool _loaded = false;
  bool _saved = false;
  String? _error;
  SosContact? _fresh; // helper just added: shows the one-time code

  @override
  void dispose() {
    _label.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final err = await ref
        .read(sosSettingsControllerProvider.notifier)
        .save(
          escalate: _on ?? false,
          seconds: _seconds ?? 180,
          label: _label.text,
        );
    if (!mounted) return;
    setState(() {
      _error = err;
      _saved = err == null;
    });
  }

  Future<void> _add() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Nhập tên người hỗ trợ.');
      return;
    }
    final (err, c) = await ref
        .read(sosSettingsControllerProvider.notifier)
        .addContact(_name.text);
    if (!mounted) return;
    setState(() {
      _error = err;
      _fresh = c;
      if (err == null) _name.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(apiEnabledProvider)) {
      return const PageScaffold(
        title: 'Người hỗ trợ gần',
        children: [
          EmptyState(
            title: 'Cần kết nối máy chủ',
            message:
                'Tính năng này chỉ hoạt động khi ứng dụng đã kết nối với máy chủ Family Hug.',
          ),
        ],
      );
    }
    final st = ref.watch(sosSettingsControllerProvider);
    final members =
        (ref.watch(membersControllerProvider).value ?? const <Member>[])
            .where((m) => m.role == UserRole.member)
            .toList();
    return PageScaffold(
      title: 'Người hỗ trợ gần',
      children: [
        Text(
          'Nếu người thân không nhận tin sau 3 lần gửi, Family Hug có thể báo người hỗ trợ gần mà bạn chỉ định (hàng xóm, bạn bè). '
          'Không dùng vị trí GPS. Chỉ gửi khi người được chăm sóc hoặc người giám hộ đã đồng ý, và tắt được bất cứ lúc nào. '
          'Đây không phải dịch vụ cấp cứu: hãy gọi 115 khi cần.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const Gap(12),
        st.when(
          loading: () => const EmptyState(title: 'Đang tải…'),
          error: (e, _) => const EmptyState(
            title: 'Chưa tải được',
            message:
                'Kiểm tra mạng rồi thử lại. Chỉ chủ nhóm xem được phần này.',
          ),
          data: (d) {
            if (!_loaded) {
              _loaded = true;
              _on = d.policy.escalateToNearby;
              _seconds = d.policy.intervalSeconds;
              _label.text = d.policy.locationLabel ?? '';
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ToggleRow(
                  title: 'Báo người hỗ trợ gần',
                  subtitle:
                      'Chỉ khi người thân chưa nhận tin sau lần gửi thứ 3',
                  value: _on ?? false,
                  onChanged: (v) => setState(() {
                    _on = v;
                    _saved = false;
                  }),
                ),
                if (_on ?? false) ...[
                  const SectionTitle('Chờ giữa các lần gửi'),
                  AppSegmentedControl<int>(
                    segments: _intervals,
                    value: _intervals.containsKey(_seconds) ? _seconds! : 180,
                    onChanged: (v) => setState(() {
                      _seconds = v;
                      _saved = false;
                    }),
                  ),
                  const Gap(),
                  AppTextField(
                    label: 'Địa chỉ cho người hỗ trợ (tùy chọn)',
                    hint: 'Ví dụ: 12 Nguyễn Trãi, tầng 3',
                    controller: _label,
                    maxLength: 200,
                    onChanged: (_) => setState(() => _saved = false),
                  ),
                  const Gap(8),
                  Text(
                    'Địa chỉ chỉ hiện cho người hỗ trợ đã nhận vai trò, sau khi họ mở cảnh báo.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const Gap(),
                // In place: the button itself reports the result.
                AppButton(
                  label: _saved ? 'Đã lưu' : 'Lưu',
                  icon: _saved ? AppIcon.check : null,
                  onPressed: _save,
                ),
                const SectionTitle('Đồng ý của từng người'),
                Text(
                  'Mỗi người (hoặc người giám hộ) phải đồng ý thì mới được báo người hỗ trợ gần.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const Gap(8),
                if (members.isEmpty)
                  const AppCard(
                    child: Text('Chưa có thành viên cần chăm sóc.'),
                  ),
                for (final m in members) ...[
                  ToggleRow(
                    title: m.name,
                    subtitle: d.policy.consentedMemberIds.contains(m.id)
                        ? 'Đã đồng ý'
                        : 'Chưa đồng ý',
                    value: d.policy.consentedMemberIds.contains(m.id),
                    onChanged: (v) async {
                      final err = await ref
                          .read(sosSettingsControllerProvider.notifier)
                          .setConsent(m.id, v);
                      if (mounted && err != null) setState(() => _error = err);
                    },
                  ),
                  const Gap(8),
                ],
                const SectionTitle('Người hỗ trợ'),
                if (d.contacts.isEmpty)
                  const AppCard(
                    child: Text(
                      'Chưa có ai. Thêm người sống gần nhà để họ nhận cảnh báo khi cần.',
                    ),
                  ),
                for (final c in d.contacts) ...[
                  SettingRow(
                    title: c.name,
                    subtitle: c.status == 'accepted'
                        ? 'Đã nhận vai trò'
                        : 'Chờ họ nhận vai trò',
                    avatarName: c.name,
                    trailing: AppNavigationButton(
                      role: NavigationButtonRole.delete,
                      style: NavigationButtonStyle.plain,
                      onPressed: () async {
                        final err = await ref
                            .read(sosSettingsControllerProvider.notifier)
                            .revoke(c.id);
                        if (mounted) setState(() => _error = err);
                      },
                    ),
                  ),
                  const Gap(8),
                ],
                AppTextField(label: 'Tên người hỗ trợ', controller: _name),
                const Gap(),
                AppButton(
                  label: 'Thêm người hỗ trợ',
                  icon: AppIcon.plus,
                  variant: AppButtonVariant.secondary,
                  onPressed: _add,
                ),
                if (_fresh?.code != null) ...[
                  const Gap(),
                  AppCard(
                    child: Column(
                      children: [
                        Text(
                          'Mã cho ${_fresh!.name}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const Gap(4),
                        SelectableText(
                          _fresh!.code!,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 6,
                          ),
                        ),
                        const Gap(4),
                        Text(
                          'Đưa mã này cho người đó. Họ nhập mã ở Cá nhân > Tôi là người hỗ trợ gần. Mã dùng một lần, hết hạn sau 7 ngày.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const Gap(8),
                        AppButton(
                          label: 'Sao chép mã',
                          variant: AppButtonVariant.secondary,
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _fresh!.code!),
                            );
                            if (context.mounted) toast(context, 'Đã sao chép');
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        if (_error != null) ...[
          const Gap(),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}

/// Any signed-in adult: accept the "nearby helper" role with the code a family gave you.
class SosHelperScreen extends ConsumerStatefulWidget {
  const SosHelperScreen({super.key});
  @override
  ConsumerState<SosHelperScreen> createState() => _SosHelperState();
}

class _SosHelperState extends ConsumerState<SosHelperScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(sosSettingsApiProvider).acceptRole(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = r.isOk;
      if (!r.isOk)
        _error =
            'Mã không dùng được (sai, hết hạn hoặc đã dùng). Nhờ chủ nhóm tạo mã mới.';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(apiEnabledProvider)) {
      return const PageScaffold(
        title: 'Tôi là người hỗ trợ gần',
        children: [EmptyState(title: 'Cần kết nối máy chủ')],
      );
    }
    return PageScaffold(
      title: 'Tôi là người hỗ trợ gần',
      children: [
        Text(
          'Nếu một gia đình nhờ bạn là người hỗ trợ gần, nhập mã họ đưa. Bạn chỉ nhận cảnh báo khẩn cấp khi người thân của họ chưa phản hồi, '
          'và chỉ thấy tên người cần giúp cùng địa chỉ họ ghi. Bạn không thấy thông tin nào khác của gia đình và rời vai trò được bất cứ lúc nào. '
          'Đây không phải dịch vụ cấp cứu: hãy gọi 115 nếu thấy nguy hiểm.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const Gap(12),
        AppTextField(
          label: 'Mã 8 ký tự',
          controller: _code,
          maxLength: 8,
          error: _error,
        ),
        const Gap(),
        AppButton(
          label: _done
              ? 'Đã nhận vai trò'
              : (_busy ? 'Đang kiểm tra…' : 'Nhận vai trò'),
          icon: _done ? AppIcon.check : null,
          onPressed: _done ? null : _accept,
        ),
      ],
    );
  }
}

/// A nearby helper opened an SOS alert: who needs help and where, and one button to say "I received it".
/// Everything happens on this screen. It never claims that help is on the way, and 115 stays one tap away.
class HelperRequestScreen extends ConsumerStatefulWidget {
  const HelperRequestScreen({required this.requestId, super.key});
  final String requestId;
  @override
  ConsumerState<HelperRequestScreen> createState() => _HelperRequestState();
}

class _HelperRequestState extends ConsumerState<HelperRequestScreen> {
  HelperInfo? _info;
  bool _loading = true;
  bool _gone = false;
  bool _busy = false;
  bool _acked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ref.read(sosSettingsApiProvider).helperInfo(widget.requestId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (r) {
        case Ok(:final value):
          _info = value;
          _acked = value.state == 'acknowledged';
        case Err():
          _gone = true; // not (or no longer) addressed to this person
      }
    });
  }

  Future<void> _ack() async {
    if (_busy || _acked) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(sosSettingsApiProvider).acknowledge(widget.requestId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _acked = r.isOk;
      if (!r.isOk) _error = 'Chưa gửi được xác nhận. Kiểm tra mạng rồi thử lại.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final dial = ref.read(dialerProvider);
    final i = _info;
    final closed = i != null && (i.state == 'cancelled' || i.state == 'resolved');
    return PageScaffold(
      title: 'Có người cần giúp',
      closeInstead: true,
      children: [
        if (_loading)
          const EmptyState(title: 'Đang tải…')
        else if (_gone || i == null)
          const EmptyState(title: 'Yêu cầu này không còn dành cho bạn', message: 'Có thể đã được xử lý hoặc hủy.')
        else ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.memberName, style: Theme.of(context).textTheme.headlineMedium),
                const Gap(4),
                Text(closed ? (i.state == 'cancelled' ? 'Yêu cầu đã được hủy. Không cần giúp nữa.' : 'Yêu cầu đã được xử lý xong.') : 'đang cần giúp'),
                if (i.locationLabel != null && i.locationLabel!.isNotEmpty) ...[
                  const Gap(10),
                  Text('Địa chỉ gia đình ghi', style: Theme.of(context).textTheme.bodyMedium),
                  Text(i.locationLabel!, style: Theme.of(context).textTheme.bodyLarge),
                ],
              ],
            ),
          ),
          const Gap(),
          if (!closed)
            AppButton(
              label: _acked ? 'Đã xác nhận' : (_busy ? 'Đang gửi…' : 'Tôi đã nhận tin'),
              icon: _acked ? AppIcon.check : null,
              onPressed: _acked ? null : _ack,
            ),
          if (_acked) ...[
            const Gap(8),
            Text('Gia đình đã biết có người nhận tin. Việc xác nhận không có nghĩa là bạn phải đến.', style: Theme.of(context).textTheme.bodyMedium),
          ],
          if (_error != null) ...[const Gap(8), Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
        ],
        const SectionTitle('Nếu thấy nguy hiểm'),
        AppButton(label: 'Gọi 115', icon: AppIcon.phone, variant: AppButtonVariant.danger, onPressed: () => dial.dial('115')),
        const Gap(8),
        Text(
          'Family Hug không phải dịch vụ cấp cứu và không gọi giúp ai. Bạn chỉ nhận tin khi người thân của họ chưa phản hồi.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}
