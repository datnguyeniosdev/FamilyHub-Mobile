import 'package:design_system/design_system.dart' as ds;

import 'en.dart';

enum AppLang { vi, en }

/// Current UI language. Set once by the app shell; read by [tr] through the design-system hook.
abstract final class Tr {
  static AppLang lang = AppLang.vi;
}

final _templates = [
  for (final e in enTemplates.entries)
    (
      RegExp(
        '^${RegExp.escape(e.key).replaceAll(RegExp.escape('{}'), '(.+?)')}\$',
        dotAll: true,
      ),
      e.value,
    ),
]..sort((a, b) => b.$1.pattern.length.compareTo(a.$1.pattern.length));

/// Translates one visible string. Vietnamese stays as written. Unknown text falls back to Vietnamese.
String tr(String vi) {
  if (Tr.lang == AppLang.vi || vi.isEmpty) return vi;
  final exact = enExact[vi];
  if (exact != null) return exact;
  for (final (re, en) in _templates) {
    final m = re.firstMatch(vi);
    if (m == null) continue;
    var i = 0;
    return en.replaceAllMapped(RegExp(r'\{\}'), (_) => tr(m.group(++i) ?? ''));
  }
  // "08:00 · Con đã đến trường chưa?" style lines: translate each part.
  if (vi.contains(' · ')) return vi.split(' · ').map(tr).join(' · ');
  if (vi.contains('. ')) return vi.split('. ').map(tr).join('. ');
  return vi;
}

/// Call once at startup so shared widgets translate too.
void installTranslator() => ds.translate = tr;
