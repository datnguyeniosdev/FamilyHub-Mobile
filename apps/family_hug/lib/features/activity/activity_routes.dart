import 'package:go_router/go_router.dart';

import 'presentation/activity_screens.dart';

/// /inbox (tab root) lives in the shell; these are pushed over it.
final activityRoutes = <RouteBase>[
  GoRoute(
    path: '/inbox/overdue',
    builder: (_, _) => const OverdueAlertScreen(),
  ),
  GoRoute(
    path: '/inbox/:id',
    builder: (_, s) => NotificationDetailScreen(id: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/sos/incoming/:id',
    builder: (_, s) => SosIncomingScreen(id: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/history/member/:id',
    builder: (_, s) => MemberHistoryScreen(id: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/history/event/:id',
    builder: (_, s) => EventDetailScreen(id: s.pathParameters['id']!),
  ),
];
