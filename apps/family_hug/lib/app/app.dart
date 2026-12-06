import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/session/session_controller.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../shared/tr.dart';
import 'bootstrap.dart';
import 'debug_panel.dart';
import 'router.dart';

class FamilyHugApp extends ConsumerWidget {
  const FamilyHugApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(bootstrapProvider);
    final mode = ref.watch(sessionProvider.select((s) => s.mode));
    return MaterialApp.router(
      title: 'Family Hug',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(mode),
      darkTheme: buildAppTheme(mode, brightness: Brightness.dark),
      themeMode: ref.watch(
        settingsControllerProvider.select((s) => s.appearance),
      ),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final st = ref.watch(settingsControllerProvider);
        installTranslator();
        Tr.lang = st.lang;
        final mq = MediaQuery.of(context);
        // Text size and reduced motion are the user's own choice, layered on top of the OS settings.
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(
              mq.textScaler.scale(1) * st.textScale,
            ),
            disableAnimations: mq.disableAnimations || st.reduceMotion,
          ),
          // New key per language so every screen rebuilds and re-translates at once.
          child: KeyedSubtree(
            key: ValueKey(st.lang),
            // Debug builds only: quick switch of style, role, theme, language.
            child: kDebugMode && !const bool.fromEnvironment('FH_HIDE_DEBUG')
                ? Stack(
                    fit: StackFit.expand,
                    children: [child!, const DebugPanel()],
                  )
                : child!,
          ),
        );
      },
    );
  }
}
