import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/session.dart';
import 'core/theme.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await AppSession.instance.boot();
  runApp(const RgtApp());
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class RgtApp extends StatelessWidget {
  const RgtApp({super.key});

  @override
  Widget build(BuildContext context) {
    // MaterialApp sirf ek baar banta hai. Login/logout par sirf RootGate badalta hai,
    // isliye navigator (aur pushed screens) rebuild ke beech crash nahi karte.
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'RGT The Smart Choice',
      debugShowCheckedModeBanner: false,
      theme: Rgt.theme(),
      home: const RootGate(),
    );
  }
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSession.instance,
      builder: (context, _) {
        final session = AppSession.instance;
        if (!session.booted) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return session.loggedIn ? const HomeShell() : const LoginScreen();
      },
    );
  }
}
