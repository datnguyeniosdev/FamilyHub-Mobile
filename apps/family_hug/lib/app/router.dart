import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/activity/activity_routes.dart';
import '../features/activity/presentation/activity_screens.dart';
import '../features/auth/auth_routes.dart';
import '../features/checkin/presentation/checkin_screen.dart';
import '../features/dev/nav_showcase.dart';
import '../features/family/presentation/admin_screens.dart';
import '../features/family_setup/setup_routes.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/members/members_routes.dart';
import '../features/sos/presentation/emergency_screen.dart';
import '../features/members/presentation/members_screens.dart';
import '../features/schedules/presentation/schedules_screens.dart';
import '../features/schedules/schedules_routes.dart';
import '../features/session/domain/session.dart';
import '../features/session/session_controller.dart';
import '../features/settings/presentation/settings_screens.dart';
import '../features/settings/settings_routes.dart';
import 'shell.dart';

/// Where a signed-out user may be, and where a signed-in user without a family must go.
const _publicPrefixes = ['/splash', '/onboarding', '/auth'];
const _setupPrefix = '/family/setup';

/// Deep link `familyhug:///checkin/{occurrenceId}` opens the focused check-in screen.
/// TODO(auth): never allow another family's ids once a backend exists.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  String? guard(String path) {
    if (kDebugMode && path == '/dev/nav')
      return null; // review page, debug builds only
    final s = ref.read(sessionProvider);
    final isPublic = _publicPrefixes.any(path.startsWith);
    if (!s.signedIn) return isPublic ? null : '/splash';
    if (isPublic) return '/';
    // A nearby helper is a signed-in adult who may belong to no family at all: their screens must stay reachable.
    if (path.startsWith('/helper/') || path == '/settings/sos-helper') return null;
    if (!s.hasFamily) {
      return path.startsWith(_setupPrefix) ? null : '$_setupPrefix/start';
    }
    if (path.startsWith(_setupPrefix)) return '/';
    // Permissions by role (spec F02). The server must check again.
    final r = s.role;
    final family =
        path.startsWith('/admin') ||
        path.startsWith('/schedules') ||
        path == '/inbox/overdue';
    if (family && !r.seesFamily)
      return path == '/inbox/overdue' ? '/inbox' : '/';
    if (path == '/schedules/new' || path.endsWith('/edit')) {
      if (!r.canManageSchedules) return '/schedules';
    }
    if ((path == '/admin/members/add' ||
            path == '/admin/invite' ||
            path.endsWith('/pair')) &&
        !r.canAddMembers) {
      return '/admin/members';
    }
    if ((path.endsWith('/role') || path == '/settings/transfer') &&
        !r.canChangeRoles) {
      return '/';
    }
    if (path.startsWith('/history/member/') &&
        !r.seesFamily &&
        path != '/history/member/${s.userId}') {
      return '/history';
    }
    return null;
  }

  return GoRouter(
    refreshListenable: refresh,
    redirect: (_, state) => guard(state.uri.path),
    routes: [
      ShellRoute(
        builder: (_, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/schedules',
            builder: (_, _) => const SchedulesScreen(),
          ),
          GoRoute(path: '/history', builder: (_, _) => const HistoryScreen()),
          GoRoute(
            path: '/admin/members',
            builder: (_, _) => const MembersScreen(),
          ),
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        ],
      ),
      if (kDebugMode)
        GoRoute(path: '/dev/nav', builder: (_, _) => const NavShowcaseScreen()),
      GoRoute(path: '/inbox', builder: (_, _) => const InboxScreen()),
      ...authRoutes,
      ...setupRoutes,
      ...membersRoutes,
      ...schedulesRoutes,
      ...activityRoutes,
      ...settingsRoutes,
      GoRoute(
        path: '/admin/pending',
        builder: (_, s) => PendingScreen(filter: s.uri.queryParameters['f']),
      ),
      GoRoute(
        path: '/admin/switch',
        builder: (_, _) => const FamilySwitchScreen(),
      ),
      GoRoute(
        path: '/admin/member/:id',
        builder: (_, s) =>
            MemberDetailScreen(memberId: s.pathParameters['id']!),
      ),
      // Check-in and SOS are one-tap buttons on Home, never separate screens: old links land on Home.
      // F01 focused check-in: reachable from notification, widget, Home, inbox and deep link.
      GoRoute(
        path: '/checkin/:id',
        builder: (_, s) =>
            CheckInFocusedScreen(occurrenceId: s.pathParameters['id']!),
      ),
      // J01 Emergency access: call or ask for help. The one-tap Help button also stays on Home.
      GoRoute(path: '/emergency', builder: (_, _) => const EmergencyScreen()),
      // Old /sos links land on Home, where the one-tap button lives.
      GoRoute(path: '/sos', redirect: (_, _) => '/'),
    ],
  );
});
