import 'package:flutter/material.dart';

import 'core/security/session_manager.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/obras/presentation/screens/obras_screen.dart';
import 'shared/layouts/main_shell_screen.dart';

class GestorGastosApp extends StatelessWidget {
  const GestorGastosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Control de Obras',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: SessionManager.instance.isAuthenticated
          ? ObrasScreen.routeName
          : LoginScreen.routeName,
      routes: {
        LoginScreen.routeName: (_) => const LoginScreen(),
        ObrasScreen.routeName: (_) => const MainShellScreen(),
      },
    );
  }
}
