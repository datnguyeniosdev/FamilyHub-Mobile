import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/providers.dart';
import '../../shared/page.dart';
import '../members/domain/members.dart';
import '../members/presentation/members_controller.dart';
import '../family/presentation/family_controller.dart';
import 'pairing.dart';
import 'pairing_providers.dart';

/// Admin: a one-time sign-in code for one person. Make a new one or sign the person out, in place.
class PairCodeScreen extends ConsumerStatefulWidget {
  const PairCodeScreen({required this.memberId, super.key});
  final String memberId;
  @override
  ConsumerState<PairCodeScreen> createState() => _PairCodeState();
}

class _PairCodeState extends ConsumerState<PairCodeScreen> {
  PairCode? _code;
  bool _revoked = false;
  bool _busy = false;
  String? _problem;
  bool?
  _apiHasDevice; // server mode: null = unknown (not an admin, or not loaded yet)

  bool get _api => ref.read(apiEnabledProvider);

  @override
  void initState() {
    super.initState();
    if (_api) _loadDevice();
  }

  Future<void> _loadDevice() async {
    final r = await ref
        .read(pairingApiProvider)
        .hasDevice(ref.read(selectedFamilyProvider), widget.memberId);
    if (mounted)
      setState(() => _apiHasDevice = r.isOk ? (r as Ok<bool>).value : null);
  }

  Future<void> _make(Member m) async {
    if (!_api) {
      setState(() {
        _revoked = false;
        _code = ref
            .read(pairingRepositoryProvider)
            .issue(memberId: m.id, name: m.name, role: m.role, mode: m.mode);
      });
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final r = await ref
        .read(pairingApiProvider)
        .issue(ref.read(selectedFamilyProvider), m);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _revoked = false;
      switch (r) {
        case Ok(:final value):
          _code = value;
        case Err():
          _problem = 'Không tạo được mã. Kiểm tra mạng rồi thử lại.';
      }
    });
  }

  Future<void> _revoke(Member m, PairingRepository repo) async {
    if (!_api) {
      setState(() {
        repo.revoke(m.id);
        _code = null;
        _revoked = true;
      });
      return;
    }
    final r = await ref
        .read(pairingApiProvider)
        .revokeMember(ref.read(selectedFamilyProvider), m.id);
    if (!mounted) return;
    setState(() {
      if (r.isOk) {
        _code = null;
        _revoked = true;
        _apiHasDevice = false;
      } else {
        _problem = 'Không đăng xuất được. Kiểm tra mạng rồi thử lại.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(membersControllerProvider).value ?? const <Member>[];
    final m = list.where((x) => x.id == widget.memberId).firstOrNull;
    if (m == null) {
      return const PageScaffold(
        title: 'Mã đăng nhập',
        children: [EmptyState(title: 'Không tìm thấy thành viên')],
      );
    }
    final repo = ref.watch(pairingRepositoryProvider);
    final now = ref.read(clockProvider).now();
    final c = _code;
    final live = c != null && c.expiresAt.isAfter(now);
    final mins = live ? (c.expiresAt.difference(now).inSeconds / 60).ceil() : 0;
    return PageScaffold(
      title: 'Mã đăng nhập',
      children: [
        Text(
          'Đăng nhập cho ${m.name}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const Gap(4),
        Text(
          'Mở Family Hug trên máy của ${m.name}, chọn "Đăng nhập bằng mã" rồi nhập số này. Không cần email hay mật khẩu.',
        ),
        const Gap(),
        if (c == null)
          AppButton(label: 'Tạo mã đăng nhập', onPressed: () => _make(m))
        else
          AppCard(
            child: Column(
              children: [
                Opacity(
                  opacity: live ? 1 : 0.25,
                  child: QrImageView(
                    data: c.link,
                    size: 180,
                    semanticsLabel: 'Mã QR đăng nhập cho ${m.name}',
                  ),
                ),
                const Gap(8),
                SelectableText(
                  c.code,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 6,
                  ),
                ),
                const Gap(4),
                StatusChip(
                  label: live ? 'Còn $mins phút · dùng một lần' : 'Đã hết hạn',
                  tone: live ? StatusTone.info : StatusTone.late,
                  icon: live ? AppIcon.clock : AppIcon.alert,
                ),
              ],
            ),
          ),
        if (c != null) ...[
          const Gap(),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: live ? 'Sao chép mã' : 'Tạo mã mới',
                  variant: live
                      ? AppButtonVariant.secondary
                      : AppButtonVariant.primary,
                  onPressed: live
                      ? () async {
                          await Clipboard.setData(ClipboardData(text: c.code));
                          if (context.mounted) toast(context, 'Đã sao chép');
                        }
                      : () => _make(m),
                ),
              ),
            ],
          ),
        ],
        const SectionTitle('Thiết bị'),
        AppCard(
          child: Text(
            _revoked
                ? '${m.name} đã bị đăng xuất khỏi mọi máy.'
                : (_api ? (_apiHasDevice ?? false) : repo.hasDevice(m.id))
                ? '${m.name} đang đăng nhập trên 1 máy. Mỗi tài khoản chỉ dùng được một máy: đăng nhập máy mới sẽ đăng xuất máy cũ.'
                : '${m.name} chưa đăng nhập trên máy nào.',
          ),
        ),
        if (_problem != null) ...[const Gap(), Text(_problem!)],
        if (_api ? (_apiHasDevice ?? false) : repo.hasDevice(m.id)) ...[
          const Gap(),
          AppButton(
            label: 'Đăng xuất máy của ${m.name}',
            variant: AppButtonVariant.secondary,
            onPressed: () => _revoke(m, repo),
          ),
        ],
      ],
    );
  }
}

/// Member: type the 6 digits, see who you are signing in as, one tap.
class CodeLoginScreen extends ConsumerStatefulWidget {
  const CodeLoginScreen({super.key});
  @override
  ConsumerState<CodeLoginScreen> createState() => _CodeLoginState();
}

class _CodeLoginState extends ConsumerState<CodeLoginScreen> {
  final _ctl = TextEditingController();
  PairCode? _who;
  String? _error;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  bool get _api => ref.read(apiEnabledProvider);

  /// Server mode: the manual code has 8 characters; a scanned QR token is longer. Check it without using it up.
  Future<void> _previewApi(String v) async {
    final t = v.trim();
    if (t.length < 8) {
      setState(() {
        _who = null;
        _error = null;
      });
      return;
    }
    final r = await ref.read(pairingApiProvider).preview(t);
    if (!mounted || _ctl.text.trim() != t) return; // a newer edit won
    setState(() {
      switch (r) {
        case Ok(:final value):
          _who = value;
          _error = null;
        case Err(:final failure):
          _who = null;
          _error = pairRefusal(failure);
      }
    });
  }

  void _changed(String v) {
    if (_api) {
      _previewApi(v);
      return;
    }
    if (v.length < 6) {
      setState(() {
        _who = null;
        _error = null;
      });
      return;
    }
    switch (ref.read(pairingRepositoryProvider).peek(v)) {
      case Ok(:final value):
        setState(() {
          _who = value;
          _error = null;
        });
      case Err(:final failure):
        setState(() {
          _who = null;
          _error = pairRefusal(failure);
        });
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const QrScanScreen()));
    if (code == null || !mounted) return;
    _ctl.text = code;
    _changed(code);
  }

  @override
  Widget build(BuildContext context) {
    final w = _who;
    return PageScaffold(
      title: 'Đăng nhập bằng mã',
      bottom: w == null
          ? null
          : AppButton(
              label: 'Đăng nhập là ${w.name}',
              onPressed: () async {
                final err = _api
                    ? await signInWithCodeApi(ref, _ctl.text)
                    : signInWithCode(ref, _ctl.text);
                if (err != null && mounted) setState(() => _error = err);
              },
            ),
      children: [
        Text(
          _api
              ? 'Nhập 8 ký tự người quản lý gia đình đã đưa cho bạn, hoặc quét mã QR. Khi đăng nhập, bạn đồng ý để người quản lý xem trạng thái xác nhận của bạn.'
              : 'Nhập 6 số người quản lý gia đình đã đưa cho bạn, hoặc quét mã QR.',
        ),
        const Gap(),
        AppTextField(
          label: _api ? 'Mã 8 ký tự' : 'Mã 6 số',
          controller: _ctl,
          keyboard: _api ? TextInputType.text : TextInputType.number,
          maxLength: _api ? 64 : 6,
          error: _error,
          onChanged: _changed,
          suffix: AppNavigationButton(
            role: NavigationButtonRole.scanCode,
            style: NavigationButtonStyle.plain,
            onPressed: _scan,
          ),
        ),
        if (w != null) ...[
          const Gap(),
          AppCard(
            child: Row(
              children: [
                AppAvatar(name: w.name, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    w.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ],
            ),
          ),
          const Gap(8),
          const Text('Không phải bạn? Hỏi người quản lý tạo mã khác.'),
        ],
      ],
    );
  }
}

/// Member: full-screen camera, only a close button. Pops with the 6-digit code; anything else is ignored.
class QrScanScreen extends ConsumerStatefulWidget {
  const QrScanScreen({super.key});
  @override
  ConsumerState<QrScanScreen> createState() => _QrScanState();
}

class _QrScanState extends ConsumerState<QrScanScreen> {
  bool _done = false;
  bool _noCamera = false;
  bool _foreign = false;

  void _raw(String raw) {
    if (_done) return;
    final code = parsePairCode(raw);
    if (code == null) {
      if (!_foreign) setState(() => _foreign = true);
      return;
    }
    _done = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    const ink = Colors.white;
    final note = _noCamera
        ? 'Chưa mở được camera. Cho phép camera trong Cài đặt của máy, hoặc đóng và nhập 6 số.'
        : _foreign
        ? 'Đây không phải mã đăng nhập của Family Hug.'
        : null;
    return Scaffold(
      backgroundColor: const Color(0xFF101C19),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!_noCamera)
            ref.read(qrCameraBuilderProvider)(
              _raw,
              () => setState(() => _noCamera = true),
            ),
          // Aim frame: where to put the code.
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: ink.withValues(alpha: 0.9), width: 3),
              ),
            ),
          ),
          if (note != null)
            Align(
              alignment: const Alignment(0, 0.7),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  note,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          // The only control: close.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: Alignment.topLeft,
                child: IconButton.filled(
                  tooltip: translate('Đóng'),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const AppIconView(AppIcon.x, color: ink),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
