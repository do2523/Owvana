import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'pages/auth_page.dart';
import 'pages/home_page.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.init();
  runApp(
    ChangeNotifierProvider(
      create: (_) => Store(Api.instance),
      child: const OwvanaApp(),
    ),
  );
}

class OwvanaApp extends StatelessWidget {
  const OwvanaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Owvana',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      navigatorKey: navigatorKey,
      home: const _Root(),
    );
  }
}

/// logged out -> auth screens, logged in -> the app. mirrors App.tsx
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  bool _wasLoggedIn = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final hasToken = store.hasToken;

    // pull the user's data from the database once they are logged in
    if (hasToken && store.user == null && store.status == Status.idle) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => store.loadOwnerData(),
      );
    }

    // logging out (or an expired token) from deep in the app: drop back to the root screen
    final loggedIn = hasToken && store.user != null;
    if (_wasLoggedIn && !loggedIn) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => navigatorKey.currentState?.popUntil((r) => r.isFirst),
      );
    }
    _wasLoggedIn = loggedIn;

    if (!hasToken) return const AuthPage();

    if (!loggedIn) {
      if (store.status == Status.failed) {
        return Scaffold(
          body: CenteredMessage(
            title: 'Can’t reach the server',
            message:
                'Make sure the backend is running and the server address is right, then try again.',
            action: 'Try again',
            onAction: () => store.loadOwnerData(force: true),
          ),
        );
      }
      return const Scaffold(
        body: CenteredMessage(message: 'Loading your groups...', loading: true),
      );
    }

    return const HomePage();
  }
}
