import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/clientes/presentation/screens/clientes_screen.dart';
import '../../features/obras/presentation/screens/obras_screen.dart';

/// Contenedor principal con barra de navegación inferior (Obras y Clientes).
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          ObrasScreen(),
          ClientesScreen(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: Color(0xFFECECF1), width: 0.8),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          backgroundColor: AppColors.surface,
          indicatorColor: const Color(0xFFF0F0F5),
          elevation: 0,
          height: 66,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.apartment_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.apartment_rounded, color: AppColors.primary),
              label: 'Obras',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.business_center_outlined,
                color: AppColors.textSecondary,
              ),
              selectedIcon: Icon(
                Icons.business_center_rounded,
                color: AppColors.primary,
              ),
              label: 'Clientes',
            ),
          ],
        ),
      ),
    );
  }
}
