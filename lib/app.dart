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
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        final width = MediaQuery.sizeOf(context).width;
        // En móvil se mantiene intacto; en escritorio/web se centra en un ancho compacto.
        if (width <= 720) return child;
        return ColoredBox(
          color: const Color(0xFFE8E8EE),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 760),
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color(0x18000000),
                    blurRadius: 28,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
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
