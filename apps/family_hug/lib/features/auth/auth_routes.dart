import 'package:go_router/go_router.dart';

import '../pairing/pairing_screens.dart';
import 'auth_split.dart';
import 'presentation/auth_screens.dart';

final authRoutes = <RouteBase>[
  GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
  // Everything after the splash shares the split: form on one side, app preview on the other (wide windows only).
  ShellRoute(
    builder: (_, _, child) => AuthSplit(child: child),
    routes: [
      GoRoute(
        path: '/onboarding/:n',
        builder: (_, s) =>
            OnboardingScreen(page: int.tryParse(s.pathParameters['n']!) ?? 1),
      ),
      GoRoute(path: '/auth/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: '/auth/register',
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(path: '/auth/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/auth/code', builder: (_, _) => const CodeLoginScreen()),
      GoRoute(path: '/auth/reset', builder: (_, _) => const ResetScreen()),
    ],
  ),
];
