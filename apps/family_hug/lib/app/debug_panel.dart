import 'package:design_system/design_system.dart' show AppThemeMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/session/domain/session.dart';
import '../features/session/session_controller.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../shared/tr.dart';

/// Debug-only switcher for style, role, appearance and language. Shown only in debug builds
/// (see app.dart); it never ships in release. It changes the same settings a user would.
class DebugPanel extends ConsumerStatefulWidget {
  const DebugPanel({super.key});
  @override
  ConsumerState<DebugPanel> createState() => _DebugPanelState();
}

class _DebugPanelState extends ConsumerState<DebugPanel> {
  bool _open = false;
  Offset? _pos; // set on first build: right edge, away from headers

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    final st = ref.watch(settingsControllerProvider);
    final session = ref.read(sessionProvider.notifier);
    final settings = ref.read(settingsControllerProvider.notifier);
    final size = MediaQuery.sizeOf(context);
    _pos ??= Offset(size.width - 56, size.height * 0.55);

    Widget group<T>(
      String title,
      List<(T, String)> items,
      T current,
      ValueChanged<T> onPick,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final (v, label) in items)
              ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: v == current,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onPick(v),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );

    return Positioned(
      left: _open ? 16 : _pos!.dx.clamp(0, size.width - 56),
      top: _pos!.dy.clamp(0, size.height - 56),
      child: Material(
        type: MaterialType.transparency,
        child: _open
            ? Container(
                width: (size.width - 32).clamp(0, 340),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xF2202020),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Theme(
                  data: ThemeData.dark(useMaterial3: true),
                  child: DefaultTextStyle(
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'DEBUG',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() => _open = false),
                              icon: const Icon(Icons.close, size: 20),
                            ),
                          ],
                        ),
                        group<AppThemeMode>(
                          'Style (mode)',
                          const [
                            (AppThemeMode.standard, 'Standard'),
                            (AppThemeMode.senior, 'Senior'),
                            (AppThemeMode.kids, 'Kids'),
                          ],
                          s.mode,
                          session.setMode,
                        ),
                        group<UserRole>(
                          'Role',
                          [for (final r in UserRole.values) (r, r.name)],
                          s.role,
                          session.setRole,
                        ),
                        group<ThemeMode>(
                          'Appearance',
                          const [
                            (ThemeMode.system, 'System'),
                            (ThemeMode.light, 'Light'),
                            (ThemeMode.dark, 'Dark'),
                          ],
                          st.appearance,
                          settings.setAppearance,
                        ),
                        group<AppLang>(
                          'Language',
                          const [(AppLang.vi, 'VI'), (AppLang.en, 'EN')],
                          st.lang,
                          settings.setLang,
                        ),
                        group<double>(
                          'Text scale',
                          [
                            for (final v in [1.0, 1.3, 1.5]) (v, 'x$v'),
                          ],
                          st.textScale,
                          settings.setTextScale,
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : GestureDetector(
                onPanUpdate: (d) => setState(() => _pos = _pos! + d.delta),
                child: FloatingActionButton.small(
                  heroTag: 'debug-panel',
                  backgroundColor: const Color(0xCC202020),
                  foregroundColor: Colors.white,
                  onPressed: () => setState(() => _open = true),
                  child: const Icon(Icons.bug_report_outlined),
                ),
              ),
      ),
    );
  }
}
