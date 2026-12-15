import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/announcements/announcements_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/assessment/assessment_player_screen.dart';
import '../../features/auth/state/auth_controller.dart';
import '../../features/home/home_screen.dart';
import '../../features/learn/learn_modules_screen.dart';
import '../../features/learn/learn_screen.dart';
import '../../features/lesson/lesson_player_screen.dart';
import '../../features/practice/practice_engine_screen.dart';
import '../../features/practice/practice_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/progress/progress_screen.dart';
import '../../features/shell/tabs_shell.dart';
import '../../features/store/course_details_screen.dart';
import '../../features/store/store_screen.dart';
import '../../features/splash/splash_screen.dart';

const _authPaths = {'/login', '/signup'};

final routerProvider = Provider<GoRouter>((ref) {
  // Re-runs the redirect whenever the user signs in or out.
  final authChanges = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref.listen(authControllerProvider, (_, next) => authChanges.value = next);
  ref.onDispose(authChanges.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: authChanges,
    redirect: (context, state) {
      final auth = authChanges.value;
      final path = state.matchedLocation;

      if (auth is AuthLoading) return path == '/splash' ? null : '/splash';
      if (auth is SignedOut) return _authPaths.contains(path) ? null : '/login';
      // Signed in: keep students out of the splash and auth screens.
      if (path == '/splash' || _authPaths.contains(path)) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
      // Full-screen players sit above the tab bar.
      GoRoute(
        path: '/play/:courseId',
        builder: (_, s) {
          final q = s.uri.queryParameters;
          return LessonPlayerScreen(
            courseId: int.parse(s.pathParameters['courseId']!),
            chapterId: int.tryParse(q['chapterId'] ?? ''),
            view: q['view'] ?? 'content',
            moduleId: q['moduleId'],
            gameType: q['gameType'],
          );
        },
      ),
      GoRoute(
        path: '/practice-engine',
        builder: (_, s) => PracticeEngineScreen(
          module: s.uri.queryParameters['module'] ?? '',
          moduleName: s.uri.queryParameters['moduleName'] ?? '',
        ),
      ),
      GoRoute(
        path: '/course-details/:id',
        builder: (_, s) => CourseDetailsScreen(
          courseId: int.parse(s.pathParameters['id']!),
          from: s.uri.queryParameters['from'],
        ),
      ),
      GoRoute(path: '/announcements', builder: (_, _) => const AnnouncementsScreen()),
      GoRoute(path: '/assessment/:id', builder: (_, s) => AssessmentPlayerScreen(assessmentId: s.pathParameters['id']!)),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => TabsShell(shell: shell),
        branches: [
          _branch('/home', const HomeScreen()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/learn',
                builder: (_, _) => const LearnScreen(),
                routes: [
                  GoRoute(
                    path: ':courseId',
                    builder: (_, s) => LearnModulesScreen(courseId: int.parse(s.pathParameters['courseId']!)),
                    routes: [
                      GoRoute(
                        path: ':moduleId',
                        builder: (_, s) => LearnModuleScreen(courseId: int.parse(s.pathParameters['courseId']!), moduleId: s.pathParameters['moduleId']!),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          _branch('/practice', const PracticeScreen()),
          _branch('/progress', const ProgressScreen()),
          _branch('/store', const StoreScreen()),
          _branch('/profile', const ProfileScreen()),
        ],
      ),
    ],
  );
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (_, _) => screen)],
    );
