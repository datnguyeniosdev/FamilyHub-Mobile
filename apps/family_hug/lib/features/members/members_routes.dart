import 'package:go_router/go_router.dart';

import '../pairing/pairing_screens.dart';
import 'presentation/members_screens.dart';

final membersRoutes = <RouteBase>[
  GoRoute(
    path: '/admin/members/add',
    builder: (_, _) => const AddMemberScreen(),
  ),
  GoRoute(
    path: '/admin/members/:id',
    builder: (_, s) => MemberSettingsScreen(id: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/admin/members/:id/pair',
    builder: (_, s) => PairCodeScreen(memberId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/admin/members/:id/role',
    builder: (_, s) => RoleScreen(id: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/admin/members/:id/mode',
    builder: (_, s) => ModeScreen(memberId: s.pathParameters['id']),
  ),
  GoRoute(path: '/settings/mode', builder: (_, _) => const ModeScreen()),
];
