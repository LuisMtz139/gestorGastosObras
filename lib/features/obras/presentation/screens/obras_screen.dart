import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/security/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../notificaciones/data/notificaciones_repository.dart';
import '../../../notificaciones/presentation/screens/notificaciones_screen.dart';
import '../../data/obras_repository.dart';
import '../../models/obra_model.dart';
import 'obra_hub_screen.dart';

class ObrasScreen extends StatefulWidget {
  const ObrasScreen({super.key});

  static const String routeName = '/obras';

  @override
  State<ObrasScreen> createState() => _ObrasScreenState();
}

class _ObrasScreenState extends State<ObrasScreen> {
  final ObrasRepository _repository = const ObrasRepository();
  final NotificacionesRepository _notifRepo = const NotificacionesRepository();
  bool _loading = true;
  String? _error;
  List<ObraModel> _obras = const [];
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _cargarObras();
    _cargarNoLeidas();
  }

  Future<void> _cargarNoLeidas() async {
    try {
      final list = await _notifRepo.obtenerNotificaciones();
      if (!mounted) return;
      setState(() => _unreadCount = list.where((n) => !n.leida).length);
    } catch (_) {
      // Silencioso si no hay conexión.
    }
  }

  Future<void> _cargarObras() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final obras = await _repository.obtenerObras();
      if (!mounted) return;
      setState(() => _obras = obras);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _logout() {
    SessionManager.instance.clear();
    Navigator.of(context).pushReplacementNamed(LoginScreen.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final usuario = SessionManager.instance.usuario;
    final totalPresupuesto =
        _obras.fold<double>(0, (acc, o) => acc + o.presupuestoAsignado);
    final totalGastado =
        _obras.fold<double>(0, (acc, o) => acc + o.totalGastado);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mis Obras',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            if (usuario != null)
              Text(
                '${usuario.nombre} · ${usuario.rol ?? "usuario"}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notificaciones',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NotificacionesScreen(),
                ),
              );
              if (mounted) _cargarNoLeidas();
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.textPrimary,
                ),
                if (_unreadCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _unreadCount > 9 ? '9+' : '$_unreadCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textOnPrimary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            onPressed: () {
              _cargarObras();
              _cargarNoLeidas();
            },
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout_rounded, color: AppColors.textPrimary),
            onPressed: _logout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _cargarObras,
        color: AppColors.primary,
        child: _loading
            ? const Center(child: CupertinoActivityIndicator(radius: 14))
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 60),
                      const Icon(Icons.cloud_off_rounded,
                          size: 48, color: AppColors.textSecondary),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _cargarObras,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      // Tarjeta resumen global
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_obras.any((o) => o.puedeVerGastos) ||
                                usuario?.rol == 'admin') ...[
                              const Text(
                                'Gasto total registrado',
                                style: TextStyle(
                                  color: Color(0xFFB0B0B8),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                formatMoney(totalGastado),
                                style: const TextStyle(
                                  color: AppColors.textOnPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.8,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Presupuesto: ${formatMoney(totalPresupuesto)}',
                                    style: const TextStyle(
                                      color: Color(0xFFD1D1D6),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0x26FFFFFF),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _obras.length == 1
                                          ? '1 obra'
                                          : '${_obras.length} obras',
                                      style: const TextStyle(
                                        color: AppColors.textOnPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ] else ...[
                              const Text(
                                'Obras asignadas',
                                style: TextStyle(
                                  color: Color(0xFFB0B0B8),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _obras.length == 1
                                    ? '1 proyecto activo'
                                    : '${_obras.length} proyectos activos',
                                style: const TextStyle(
                                  color: AppColors.textOnPrimary,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Abre una obra para subir evidencias o revisar tareas.',
                                style: TextStyle(
                                  color: Color(0xFFD1D1D6),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Proyectos activos',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final obra in _obras)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ObraCard(
                            obra: obra,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ObraHubScreen(obra: obra),
                                ),
                              );
                              if (mounted) _cargarObras();
                            },
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}

class _ObraCard extends StatelessWidget {
  const _ObraCard({required this.obra, required this.onTap});

  final ObraModel obra;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = (obra.porcentajeEjercido * 100).toStringAsFixed(1);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      obra.nombre,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      obra.codigoObra,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              if (obra.cliente != null) ...[
                const SizedBox(height: 4),
                Text(
                  obra.cliente!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (obra.puedeVerGastos) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: obra.porcentajeEjercido,
                    minHeight: 7,
                    backgroundColor: AppColors.background,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Ejercido: ${formatMoney(obra.totalGastado)} ($pct%)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${obra.totalGastos} gastos',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 10),
                const Text(
                  'Toca para ver tareas y subir evidencias',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
