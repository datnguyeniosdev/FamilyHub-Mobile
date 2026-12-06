import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;

import '../../shared/adaptive.dart';

/// Sign-in and onboarding on a wide window (open Duo, foldable, tablet): the form on one side, a preview of the app
/// on the other. The form keeps a readable width instead of stretching, and its edges stay clear of the rounded corners
/// and the hinge. On a phone it is just [child].
class AuthSplit extends StatelessWidget {
  const AuthSplit({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (!SplitView.fits(box)) return child;
      final mq = MediaQuery.of(context);
      // Corners of the Duo and foldables are very round: keep back button and fields off the edge.
      final inset = mq.padding.copyWith(
        left: mq.padding.left < 24 ? 24 : mq.padding.left,
        top: mq.padding.top < 12 ? 12 : mq.padding.top,
      );
      return SplitView(
        masterWidth: box.maxWidth / 2,
        master: MediaQuery(
          data: mq.copyWith(padding: inset),
          // Tight width (not just a maximum) so Spacer/Column screens fill their column instead of shrinking to text.
          child: LayoutBuilder(
            builder: (_, c) => Center(
              child: SizedBox(
                width: c.maxWidth < 520 ? c.maxWidth : 520,
                child: child,
              ),
            ),
          ),
        ),
        detail: const _Preview(),
      );
    },
  );
}

/// What the app does, as three small scenes that change by themselves. Swipe to move; nothing here is an action.
class _Preview extends StatefulWidget {
  const _Preview();
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  static const _titles = [
    (
      'Cả nhà trong một nhóm',
      'Mời bố mẹ, ông bà và con. Mỗi người một kiểu giao diện hợp với mình.',
    ),
    (
      'Một chạm là xong',
      'Chạm một lần để báo "Tôi vẫn khỏe". Không cần mở thêm màn nào.',
    ),
    (
      'Cần giúp, chạm một lần',
      'Nút Cần giúp gửi ngay tới cả nhà. Không hỏi lại, không chờ xác nhận.',
    ),
  ];
  final _ctl = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_ctl.hasClients) return;
      _ctl.animateToPage(
        (_page + 1) % _titles.length,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _ctl,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (var i = 0; i < _titles.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Phone(child: [_family, _checkIn, _help][i](context)),
                        const SizedBox(height: 24),
                        Text(
                          _titles[i].$1,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _titles[i].$2,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var d = 0; d < _titles.length; d++)
                Container(
                  margin: const EdgeInsets.all(4),
                  width: d == _page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: d == _page
                        ? AppColors.primaryLight
                        : AppColors.mutedTint,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}

Widget _avatar(String initials, Color bg, Color fg, {double size = 44}) =>
    Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
      child: Text(
        initials,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );

/// A phone-shaped frame holding a scene. Drawn with plain widgets so it follows the theme and needs no image files.
class _Phone extends StatelessWidget {
  const _Phone({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: 200,
    height: 300,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFF0E1A18),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: AppColors.primaryLight, width: 2),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: ColoredBox(color: const Color(0xFFF3F7F4), child: child),
    ),
  );
}

Widget _family(BuildContext context) => Padding(
  padding: const EdgeInsets.all(14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Gia đình Hà',
        style: TextStyle(
          color: Color(0xFF16302C),
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
      const SizedBox(height: 12),
      for (final m in const [
        (
          'Bà',
          'B',
          Color(0xFFFADBCB),
          Color(0xFF8F4325),
          'Đã báo khỏe',
          Color(0xFF28764F),
        ),
        (
          'Ông',
          'Ô',
          Color(0xFFD1E8F8),
          Color(0xFF1D5A85),
          'Đã uống thuốc',
          Color(0xFF28764F),
        ),
        (
          'Bé Na',
          'N',
          Color(0xFFFBEBBE),
          Color(0xFF6B4E00),
          'Chờ báo',
          Color(0xFF6B4E00),
        ),
        (
          'Mẹ',
          'M',
          Color(0xFFDCEBDD),
          Color(0xFF1B5638),
          'Đã báo khỏe',
          Color(0xFF28764F),
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              _avatar(m.$2, m.$3, m.$4, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.$1,
                      style: const TextStyle(
                        color: Color(0xFF16302C),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    Text(m.$5, style: TextStyle(color: m.$6, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  ),
);

Widget _checkIn(BuildContext context) => Column(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    const Text(
      'Chào Bà!',
      style: TextStyle(
        color: Color(0xFF16302C),
        fontWeight: FontWeight.w700,
        fontSize: 16,
      ),
    ),
    const SizedBox(height: 4),
    const Text(
      'Hôm nay bà khỏe không?',
      style: TextStyle(color: Color(0xFF3F5A55), fontSize: 12),
    ),
    const SizedBox(height: 18),
    Container(
      width: 120,
      height: 120,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary,
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite_border, color: Colors.white, size: 40),
          SizedBox(height: 4),
          Text(
            'Tôi khỏe',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    const Text(
      'Cả nhà sẽ biết ngay',
      style: TextStyle(color: Color(0xFF3F5A55), fontSize: 11),
    ),
  ],
);

Widget _help(BuildContext context) => Padding(
  padding: const EdgeInsets.all(14),
  child: Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 100,
        height: 100,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.emergency,
        ),
        child: const Text(
          'Cần giúp',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Đã báo cả nhà',
        style: TextStyle(
          color: AppColors.emergencyDeep,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _avatar(
            'M',
            const Color(0xFFDCEBDD),
            const Color(0xFF1B5638),
            size: 30,
          ),
          const SizedBox(width: 6),
          _avatar(
            'H',
            const Color(0xFFD1E8F8),
            const Color(0xFF1D5A85),
            size: 30,
          ),
          const SizedBox(width: 6),
          _avatar(
            'C',
            const Color(0xFFFBEBBE),
            const Color(0xFF6B4E00),
            size: 30,
          ),
        ],
      ),
    ],
  ),
);
