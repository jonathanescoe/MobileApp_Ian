import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'firebase_options.dart';
import 'reminders/screens/schedule_screen.dart';
import 'users/repository/auth_repository.dart';
import 'users/screens/login_screen.dart';

final _routerProvider = Provider<GoRouter>((ref) {
  const startupRoute = '/';
  const loginRoute = '/login';
  const scheduleRoute = '/schedule';

  final router = GoRouter(
    initialLocation: startupRoute,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final destination = auth.isLoading || auth.hasError
          ? startupRoute
          : auth.asData?.value == null
          ? loginRoute
          : scheduleRoute;

      return state.matchedLocation == destination ? null : destination;
    },
    routes: [
      GoRoute(
        path: startupRoute,
        builder: (context, state) => const _AuthStartupScreen(),
      ),
      GoRoute(
        path: loginRoute,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: scheduleRoute,
        builder: (context, state) => const _SignedInSchedule(),
      ),
    ],
  );

  ref.listen(authStateProvider, (previous, next) {
    router.refresh();
  });
  ref.onDispose(router.dispose);

  return router;
});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const ProviderScope(child: StudentReminderApp()));
}

class StudentReminderApp extends ConsumerWidget {
  const StudentReminderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Student Reminder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: LoginScreen.blue),
      ),
      routerConfig: ref.watch(_routerProvider),
    );
  }
}

class _AuthStartupScreen extends ConsumerWidget {
  const _AuthStartupScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);

    return Scaffold(
      body: Center(
        child: auth.hasError
            ? TextButton(
                onPressed: () => ref.invalidate(authStateProvider),
                child: const Text('Could not check sign-in status. Retry'),
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}

class _SignedInSchedule extends ConsumerWidget {
  const _SignedInSchedule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) return const _AuthStartupScreen();

    final displayName = user.displayName?.trim() ?? '';
    final username = displayName.isNotEmpty
        ? displayName
        : user.email?.split('@').first ?? 'Student';

    return ScheduleScreen(key: ValueKey(user.uid), username: username);
  }
}
