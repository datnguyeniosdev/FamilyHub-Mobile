import 'package:go_router/go_router.dart';

import 'presentation/setup_screens.dart';

final setupRoutes = <RouteBase>[
  GoRoute(
    path: '/admin/invite',
    builder: (_, _) => const ExistingFamilyInviteScreen(),
  ),
  GoRoute(
    path: '/family/setup/start',
    builder: (_, _) => const SetupStartScreen(),
  ),
  GoRoute(
    path: '/family/setup/create',
    builder: (_, _) => const CreateFamilyScreen(),
  ),
  GoRoute(
    path: '/family/setup/invite',
    builder: (_, _) => const InviteScreen(),
  ),
  GoRoute(path: '/family/setup/join', builder: (_, _) => const JoinScreen()),
  GoRoute(
    path: '/family/setup/profile',
    builder: (_, _) => const PersonalSetupScreen(),
  ),
];
