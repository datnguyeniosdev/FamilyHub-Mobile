import 'package:go_router/go_router.dart';

import 'presentation/schedules_screens.dart';

/// Tab root is registered in the shell; these are pushed over it. `new` must come before `:id`.
final schedulesRoutes = <RouteBase>[
  GoRoute(
    path: '/schedules/new',
    builder: (_, _) => const ScheduleEditorScreen(),
  ),
  GoRoute(
    path: '/schedules/:id/edit',
    builder: (_, s) => ScheduleEditorScreen(editId: s.pathParameters['id']),
  ),
  GoRoute(
    path: '/schedules/:id',
    builder: (_, s) => ScheduleDetailScreen(id: s.pathParameters['id']!),
  ),
];
