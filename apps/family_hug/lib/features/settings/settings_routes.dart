import 'package:go_router/go_router.dart';

import '../sos/presentation/sos_settings_screens.dart';
import '../subscription/presentation/upgrade_screen.dart';
import 'presentation/settings_screens.dart';

/// /profile (tab root) lives in the shell.
final settingsRoutes = <RouteBase>[
  GoRoute(path: '/profile/edit', builder: (_, _) => const EditProfileScreen()),
  GoRoute(
    path: '/settings/accessibility',
    builder: (_, _) => const AccessibilityScreen(),
  ),
  GoRoute(
    path: '/settings/notifications',
    builder: (_, _) => const MyNotificationsScreen(),
  ),
  GoRoute(
    path: '/settings/contacts',
    builder: (_, _) => const ContactsScreen(),
  ),
  GoRoute(
    path: '/settings/transfer',
    builder: (_, _) => const TransferOwnerScreen(),
  ),
  GoRoute(path: '/settings/privacy', builder: (_, _) => const PrivacyScreen()),
  GoRoute(
    path: '/settings/sos-escalation',
    builder: (_, _) => const SosEscalationScreen(),
  ),
  GoRoute(
    path: '/settings/sos-helper',
    builder: (_, _) => const SosHelperScreen(),
  ),
  GoRoute(
    path: '/helper/request/:id',
    builder: (_, s) => HelperRequestScreen(requestId: s.pathParameters['id']!),
  ),
  GoRoute(path: '/settings/upgrade', builder: (_, _) => const UpgradeScreen()),
];
