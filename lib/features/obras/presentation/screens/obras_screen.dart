import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/security/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../clientes/data/clientes_repository.dart';
import '../../../clientes/models/cliente_model.dart';
import '../../../notificaciones/data/notificaciones_repository.dart';
import '../../../notificaciones/presentation/screens/notificaciones_screen.dart';
import '../../data/obras_repository.dart';
import '../../models/obra_model.dart';
import '../widgets/obras_chart_card.dart';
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
  String _selectedFilter = 'todas';
  bool _showTerminadas = false;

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
      if (e is ApiException && e.statusCode == 401) {
        await _logout();
        return;
      }
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await SessionManager.instance.clear();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(LoginScreen.routeName);
  }

  Future<void> _openObra(ObraModel obra) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ObraHubScreen(obra: obra),
      ),
    );
    if (mounted) _cargarObras();
  }

  String _sugerirCodigoObra() {
    final year = DateTime.now().year;
    final nextNum = _obras.length + 1;
    return 'OBR-$year-${nextNum.toString().padLeft(3, '0')}';
  }

  Future<void> _abrirNuevaObra() async {
    final created = await showModalBottomSheet<ObraModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NuevaObraSheet(
        repository: _repository,
        suggestedCode: _sugerirCodigoObra(),
      ),
    );
    if (created == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Obra "${created.nombre}" creada.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await _cargarObras();
  }

  List<ObraModel> get _activeObras =>
      _obras.where((o) => o.estatus.toLowerCase() != 'finalizada').toList();

  List<ObraModel> get _finishedObras =>
      _obras.where((o) => o.estatus.toLowerCase() == 'finalizada').toList();

  List<ObraModel> get _filteredObras {
    if (_showTerminadas) return _finishedObras;
    final base = _activeObras;
    if (_selectedFilter == 'todas') return base;
    return base.where((o) => o.estatus == _selectedFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final usuario = SessionManager.instance.usuario;
    final canSeeFinancials =
        _obras.any((o) => o.puedeVerGastos) || usuario?.rol == 'admin';
    final obrasFin = _obras.where((o) => o.puedeVerGastos).toList();
    final totalPresupuesto =
        obrasFin.fold<double>(0, (acc, o) => acc + o.presupuestoAsignado);
    final totalGastado =
        obrasFin.fold<double>(0, (acc, o) => acc + o.totalGastado);
    final totalDisponible = totalPresupuesto - totalGastado;
    final globalRatio = totalPresupuesto > 0
        ? (totalGastado / totalPresupuesto).clamp(0.0, 1.0)
        : 0.0;

    final activeObras = _activeObras;
    final finishedObras = _finishedObras;
    final availableStatuses = <String>{
      for (final o in activeObras) o.estatus,
    }.toList();
    final filtered = _filteredObras;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: usuario?.rol == 'admin'
          ? FloatingActionButton(
              heroTag: 'fab_obras',
              onPressed: _abrirNuevaObra,
              tooltip: 'Nueva obra',
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 28),
            )
          : null,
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
            icon:
                const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            onPressed: () {
              _cargarObras();
              _cargarNoLeidas();
            },
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon:
                const Icon(Icons.logout_rounded, color: AppColors.textPrimary),
            onPressed: _logout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([_cargarObras(), _cargarNoLeidas()]);
        },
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
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                    children: [
                      // Tarjeta resumen global mejorada
                      _HeroSummaryCard(
                        canSeeFinancials: canSeeFinancials,
                        totalGastado: totalGastado,
                        totalPresupuesto: totalPresupuesto,
                        totalDisponible: totalDisponible,
                        globalRatio: globalRatio,
                        totalObras: _obras.length,
                      ),

                      // Gráfica interactiva de ejecución
                      if (canSeeFinancials && _obras.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ObrasChartCard(
                          obras: _obras,
                          onTapObra: _openObra,
                        ),
                      ],

                      const SizedBox(height: 22),

                      // Selector Activas / Terminadas
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE9E9EE),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _SectionTabBtn(
                                label: 'Activas (${activeObras.length})',
                                selected: !_showTerminadas,
                                onTap: () => setState(() {
                                  _showTerminadas = false;
                                  _selectedFilter = 'todas';
                                }),
                              ),
                            ),
                            Expanded(
                              child: _SectionTabBtn(
                                label: 'Terminadas (${finishedObras.length})',
                                selected: _showTerminadas,
                                onTap: () => setState(() {
                                  _showTerminadas = true;
                                  _selectedFilter = 'todas';
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Encabezado de proyectos
                      Row(
                        children: [
                          Text(
                            _showTerminadas
                                ? 'Obras terminadas'
                                : 'Proyectos activos',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: _showTerminadas
                                  ? const Color(0xFF1D4ED8)
                                  : AppColors.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${filtered.length}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textOnPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Filtros por estatus (solo en Activas si hay más de un estatus)
                      if (!_showTerminadas && availableStatuses.length > 1) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 34,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _FilterPill(
                                label: 'Todas',
                                selected: _selectedFilter == 'todas',
                                onTap: () =>
                                    setState(() => _selectedFilter = 'todas'),
                              ),
                              for (final st in availableStatuses) ...[
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: _estatusMeta(st).label,
                                  selected: _selectedFilter == st,
                                  onTap: () =>
                                      setState(() => _selectedFilter = st),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),

                      if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 32,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFEAEAEF)),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.apartment_outlined,
                                size: 36,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _showTerminadas
                                    ? 'Aún no hay obras terminadas'
                                    : 'No hay obras en este estado',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final obra in filtered)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ObraCard(
                              obra: obra,
                              onTap: () => _openObra(obra),
                            ),
                          ),
                    ],
                  ),
      ),
    );
  }
}

class _HeroSummaryCard extends StatelessWidget {
  const _HeroSummaryCard({
    required this.canSeeFinancials,
    required this.totalGastado,
    required this.totalPresupuesto,
    required this.totalDisponible,
    required this.globalRatio,
    required this.totalObras,
  });

  final bool canSeeFinancials;
  final double totalGastado;
  final double totalPresupuesto;
  final double totalDisponible;
  final double globalRatio;
  final int totalObras;

  @override
  Widget build(BuildContext context) {
    final pct = (globalRatio * 100).toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A1A1F),
            Color(0xFF000000),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (canSeeFinancials) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Gasto total registrado',
                  style: TextStyle(
                    color: Color(0xFFB0B0B8),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0x24FFFFFF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$pct% ejercido',
                    style: const TextStyle(
                      color: AppColors.textOnPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              formatMoney(totalGastado),
              style: const TextStyle(
                color: AppColors.textOnPrimary,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.9,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: globalRatio,
                minHeight: 6,
                backgroundColor: const Color(0x26FFFFFF),
                valueColor: AlwaysStoppedAnimation<Color>(
                  globalRatio >= 0.95
                      ? const Color(0xFFFF6B6B)
                      : globalRatio >= 0.80
                          ? const Color(0xFFFBBF24)
                          : AppColors.textOnPrimary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _HeroMetricChip(
                    label: 'Presupuesto',
                    value: formatMoney(totalPresupuesto),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HeroMetricChip(
                    label: 'Disponible',
                    value: formatMoney(totalDisponible),
                    valueColor: totalDisponible < 0
                        ? const Color(0xFFFF8A80)
                        : AppColors.textOnPrimary,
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
              totalObras == 1
                  ? '1 proyecto activo'
                  : '$totalObras proyectos activos',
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
    );
  }
}

class _HeroMetricChip extends StatelessWidget {
  const _HeroMetricChip({
    required this.label,
    required this.value,
    this.valueColor = AppColors.textOnPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0x18FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFAEAEB6),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTabBtn extends StatelessWidget {
  const _SectionTabBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E2E8),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.textOnPrimary : AppColors.textPrimary,
          ),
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
    final meta = _estatusMeta(obra.estatus);
    final progressColor = obra.porcentajeEjercido >= 0.95
        ? AppColors.error
        : obra.porcentajeEjercido >= 0.80
            ? const Color(0xFFD97706)
            : AppColors.primary;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAEAEF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x09000000),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cabecera: ícono + nombre/cliente + badge estatus
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: meta.bgColor,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        meta.icon,
                        size: 21,
                        color: meta.fgColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            obra.nombre,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.3,
                              height: 1.2,
                            ),
                          ),
                          if (obra.cliente != null &&
                              obra.cliente!.trim().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              obra.cliente!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: meta.bgColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: meta.fgColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            meta.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: meta.fgColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Metadatos: código y ubicación
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        obra.codigoObra,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    if (obra.direccion != null &&
                        obra.direccion!.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13.5,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          obra.direccion!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                // Bloque financiero
                if (obra.puedeVerGastos) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ejercido',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  formatMoney(obra.totalGastado),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Disponible',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  formatMoney(obra.disponible),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: obra.disponible < 0
                                        ? AppColors.error
                                        : AppColors.textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: obra.porcentajeEjercido,
                                  minHeight: 7,
                                  backgroundColor: const Color(0xFFE0E0E8),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    progressColor,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$pct%',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: progressColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // Pie: resumen de acciones / permisos + chevron
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (obra.puedeVerGastos) ...[
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 14.5,
                        color: AppColors.iconSubtle,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        obra.totalGastos == 1
                            ? '1 gasto'
                            : '${obra.totalGastos} gastos',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ] else
                      const Text(
                        'Tareas y evidencias',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    const Spacer(),
                    if (obra.puedeSubirImagenes)
                      const _MiniPermIcon(
                        icon: Icons.photo_camera_outlined,
                        tooltip: 'Evidencias',
                      ),
                    if (obra.puedeVerPlanos)
                      const _MiniPermIcon(
                        icon: Icons.architecture_outlined,
                        tooltip: 'Planos',
                      ),
                    if (obra.puedeVerReportes)
                      const _MiniPermIcon(
                        icon: Icons.bar_chart_rounded,
                        tooltip: 'Reportes',
                      ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniPermIcon extends StatelessWidget {
  const _MiniPermIcon({required this.icon, required this.tooltip});

  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip,
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 14,
            color: AppColors.iconMuted,
          ),
        ),
      ),
    );
  }
}

class _EstatusMeta {
  const _EstatusMeta({
    required this.label,
    required this.fgColor,
    required this.bgColor,
    required this.icon,
  });

  final String label;
  final Color fgColor;
  final Color bgColor;
  final IconData icon;
}

_EstatusMeta _estatusMeta(String raw) {
  switch (raw.toLowerCase()) {
    case 'en_proceso':
      return const _EstatusMeta(
        label: 'En proceso',
        fgColor: Color(0xFF067647),
        bgColor: Color(0xFFECFDF3),
        icon: Icons.construction_rounded,
      );
    case 'finalizada':
    case 'completada':
      return const _EstatusMeta(
        label: 'Finalizada',
        fgColor: Color(0xFF1D4ED8),
        bgColor: Color(0xFFEFF6FF),
        icon: Icons.verified_outlined,
      );
    case 'pausada':
    case 'suspendida':
      return const _EstatusMeta(
        label: 'Pausada',
        fgColor: Color(0xFFB45309),
        bgColor: Color(0xFFFFFBEB),
        icon: Icons.pause_circle_outline_rounded,
      );
    case 'planificacion':
    default:
      return const _EstatusMeta(
        label: 'Planificación',
        fgColor: Color(0xFF475467),
        bgColor: Color(0xFFF2F4F7),
        icon: Icons.apartment_rounded,
      );
  }
}

class _NuevaObraSheet extends StatefulWidget {
  const _NuevaObraSheet({
    required this.repository,
    required this.suggestedCode,
  });

  final ObrasRepository repository;
  final String suggestedCode;

  @override
  State<_NuevaObraSheet> createState() => _NuevaObraSheetState();
}

class _NuevaObraSheetState extends State<_NuevaObraSheet> {
  final ClientesRepository _clientesRepo = const ClientesRepository();
  final _nombreCtrl = TextEditingController();
  late final TextEditingController _codigoCtrl;
  final _direccionCtrl = TextEditingController();
  final _presupuestoCtrl = TextEditingController();

  List<ClienteModel> _clientes = const [];
  bool _loadingClientes = true;
  String? _selectedClienteId;

  late DateTime _fechaInicio;
  DateTime? _fechaFinEstimada;
  String _estatus = 'planificacion';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fechaInicio = DateTime(now.year, now.month, now.day);
    _codigoCtrl = TextEditingController(text: widget.suggestedCode);
    _cargarClientes();
  }

  Future<void> _cargarClientes() async {
    try {
      final list = await _clientesRepo.obtenerClientes();
      if (!mounted) return;
      setState(() {
        _clientes = list;
        _loadingClientes = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingClientes = false);
    }
  }

  Future<void> _agregarClienteRapido() async {
    final nombreCtrl = TextEditingController();
    final empresaCtrl = TextEditingController();
    final telefonoCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;

    final created = await showDialog<ClienteModel>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Nuevo cliente',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre del cliente',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: empresaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Empresa (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: telefonoCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(
                  dialogError!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12.5),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final nombre = nombreCtrl.text.trim();
                      if (nombre.isEmpty) {
                        setDialogState(
                          () => dialogError = 'Ingresa el nombre del cliente.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        final nuevo = await _clientesRepo.crearCliente(
                          nombre: nombre,
                          empresa: empresaCtrl.text,
                          telefono: telefonoCtrl.text,
                        );
                        if (!dialogCtx.mounted) return;
                        Navigator.of(dialogCtx).pop(nuevo);
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          dialogError = e.toString();
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                minimumSize: const Size(0, 40),
              ),
              child: saving
                  ? const CupertinoActivityIndicator(
                      color: AppColors.textOnPrimary,
                    )
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    nombreCtrl.dispose();
    empresaCtrl.dispose();
    telefonoCtrl.dispose();

    if (created == null || !mounted) return;
    setState(() {
      _clientes = [..._clientes, created]
        ..sort((a, b) => a.nombre.compareTo(b.nombre));
      _selectedClienteId = created.id;
    });
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _codigoCtrl.dispose();
    _direccionCtrl.dispose();
    _presupuestoCtrl.dispose();
    super.dispose();
  }

  String _formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatDisplayDate(DateTime date) {
    const months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
    ];
    final d = date.day.toString().padLeft(2, '0');
    return '$d ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _pickFechaInicio() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaInicio,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
      helpText: 'Fecha de inicio',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.textOnPrimary,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _fechaInicio = picked;
      if (_fechaFinEstimada != null && _fechaFinEstimada!.isBefore(picked)) {
        _fechaFinEstimada = null;
      }
    });
  }

  Future<void> _pickFechaFin() async {
    final now = DateTime.now();
    final initial = _fechaFinEstimada != null &&
            !_fechaFinEstimada!.isBefore(_fechaInicio)
        ? _fechaFinEstimada!
        : _fechaInicio.add(const Duration(days: 90));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _fechaInicio,
      lastDate: DateTime(now.year + 10),
      helpText: 'Fecha fin estimada (opcional)',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.textOnPrimary,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _fechaFinEstimada = picked);
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    final codigo = _codigoCtrl.text.trim();
    if (nombre.isEmpty || codigo.isEmpty) {
      setState(() => _error = 'Ingresa el nombre y el código de la obra.');
      return;
    }
    final rawPres = _presupuestoCtrl.text.trim().replaceAll(',', '');
    final presupuesto = rawPres.isEmpty ? 0.0 : double.tryParse(rawPres);
    if (presupuesto == null || presupuesto < 0) {
      setState(() => _error = 'Ingresa un presupuesto válido.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      ClienteModel? selectedCliente;
      if (_selectedClienteId != null) {
        for (final c in _clientes) {
          if (c.id == _selectedClienteId) {
            selectedCliente = c;
            break;
          }
        }
      }
      final created = await widget.repository.crearObra(
        nombre: nombre,
        codigoObra: codigo,
        cliente: selectedCliente?.nombre,
        clienteId: selectedCliente?.id,
        direccion: _direccionCtrl.text,
        presupuestoAsignado: presupuesto,
        fechaInicio: _formatIsoDate(_fechaInicio),
        fechaFinEstimada: _fechaFinEstimada != null
            ? _formatIsoDate(_fechaFinEstimada!)
            : null,
        estatus: _estatus,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDADADE),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Nueva obra',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nombreCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre de la obra',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codigoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Código',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _presupuestoCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Presupuesto (MXN)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedClienteId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _loadingClientes
                        ? 'Cargando clientes...'
                        : 'Cliente (opcional)',
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sin cliente asignado'),
                    ),
                    for (final c in _clientes)
                      DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(
                          c.nombre,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _loadingClientes
                      ? null
                      : (v) => setState(() => _selectedClienteId = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Agregar nuevo cliente',
                onPressed: _agregarClienteRapido,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  minimumSize: const Size(48, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _direccionCtrl,
            decoration: const InputDecoration(
              labelText: 'Dirección / ubicación (opcional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _estatus,
            decoration: const InputDecoration(
              labelText: 'Estatus inicial',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'planificacion',
                child: Text('Planificación'),
              ),
              DropdownMenuItem(
                value: 'en_proceso',
                child: Text('En proceso'),
              ),
              DropdownMenuItem(
                value: 'pausada',
                child: Text('Pausada'),
              ),
              DropdownMenuItem(
                value: 'finalizada',
                child: Text('Finalizada'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _estatus = v);
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE0E0E8)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickFechaInicio,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Fecha de inicio',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: AppColors.textPrimary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _formatDisplayDate(_fechaInicio),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: const Color(0xFFDADADE),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _pickFechaFin,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Fin estimado (opcional)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.event_outlined,
                                size: 15,
                                color: AppColors.textPrimary,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  _fechaFinEstimada != null
                                      ? _formatDisplayDate(_fechaFinEstimada!)
                                      : 'Opcional',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _fechaFinEstimada != null
                                        ? AppColors.textPrimary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              if (_fechaFinEstimada != null)
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _fechaFinEstimada = null),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _saving ? null : _guardar,
            child: _saving
                ? const CupertinoActivityIndicator(
                    color: AppColors.textOnPrimary,
                  )
                : const Text('Crear obra'),
          ),
        ],
      ),
    );
  }
}
