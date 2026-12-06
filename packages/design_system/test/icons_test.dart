import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dir = Directory('assets/icons');
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.svg'))
      .toList();

  test(
    'every AppIcon has a file and every file has an AppIcon (no dead or missing assets)',
    () {
      final enumFiles = AppIcon.values
          .map((i) => i.asset.split('/').last)
          .toSet();
      final onDisk = files.map((f) => f.uri.pathSegments.last).toSet();
      expect(enumFiles.difference(onDisk), isEmpty, reason: 'missing files');
      expect(onDisk.difference(enumFiles), isEmpty, reason: 'orphan files');
    },
  );

  test(
    'one icon family: stroke 1.75, round caps and joins, 24 grid, no raster, no baked shadow',
    () {
      for (final f in files) {
        final s = f.readAsStringSync();
        final n = f.uri.pathSegments.last;
        expect(s, contains('viewBox="0 0 24 24"'), reason: n);
        expect(s, contains('stroke-width="1.75"'), reason: n);
        expect(s, contains('stroke-linecap="round"'), reason: n);
        expect(s, contains('stroke-linejoin="round"'), reason: n);
        expect(s, isNot(contains('<image')), reason: n);
        expect(s, isNot(contains('filter')), reason: n);
      }
    },
  );

  test(
    'semantic registry only points at real glyphs and unknown ids get the fallback',
    () {
      expect(
        semanticIcons.values.toSet().difference(AppIcon.values.toSet()),
        isEmpty,
      );
      expect(semanticIcon('routine.arrivedWork'), AppIcon.briefcase);
      expect(semanticIcon('routine.goodNight'), AppIcon.moon);
      expect(semanticIcon('routine.unknown-from-server'), AppIcon.sparkles);
    },
  );

  test('routines have distinct glyphs (no two routines share one)', () {
    final routine = semanticIcons.entries
        .where((e) => e.key.startsWith('routine.'))
        .toList();
    final glyphs = routine.map((e) => e.value).toList();
    // callMe/needHelp are actions, the rest are routine templates.
    expect(
      glyphs.toSet().length,
      glyphs.length,
      reason: routine.map((e) => '${e.key}=${e.value}').join(', '),
    );
  });
}
