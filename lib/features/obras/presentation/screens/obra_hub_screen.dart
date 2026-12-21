import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/security/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/report_downloader.dart';
import '../../../colaboradores/presentation/screens/colaboradores_screen.dart';
import '../../../evidencias/presentation/screens/evidencias_screen.dart';
import '../../../planos/presentation/screens/planos_screen.dart';
import '../../data/obras_repository.dart';
import '../../models/obra_model.dart';
import 'obra_detail_screen.dart';

class ObraHubScreen extends StatefulWidget {
  const ObraHubScreen({super.key, required this.obra});

  final ObraModel obra;

  @override
  State<ObraHubScreen> createState() => _ObraHubScreenState();
}

class _ObraHubScreenState extends State<ObraHubScreen> {
  final ObrasRepository _repository = const ObrasRepository();

  bool _loading = true;
  ObraResumenModel? _resumen;

  @override
  void initState() {
    super.initState();
    _cargarResumen();
  }

  Future<void> _cargarResumen() async {
    try {
      final resumen = await _repository.obtenerResumen(widget.obra.id);
      if (!mounted) return;
      setState(() => _resumen = resumen);
    } catch (_) {
      // Mantenemos los valores base de la obra si no hay red.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _abrirYSincronizar(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) _cargarResumen();
  }

  @override
  Widget build(BuildContext context) {
    final obra = _resumen?.obra ?? widget.obra;
    final totalGastado = _resumen?.totalGastado ?? obra.totalGastado;
    final presupuesto = obra.presupuestoAsignado;
    final pctEjercido = presupuesto > 0
        ? (totalGastado / presupuesto).clamp(0.0, 1.0)
        : obra.porcentajeEjercido;
    final avancePromedio = _resumen?.tareasResumen.avancePromedio ?? 0.0;
    final totalTareas = _resumen?.tareasResumen.total ?? 0;
    final totalEvidencias = _resumen?.evidenciasTotal ?? 0;
    final totalPlanos = _resumen?.planosTotal ?? 0;

    final perms = widget.obra;
    final isAdmin = SessionManager.instance.usuario?.rol == 'admin';
    final canGastos = isAdmin || perms.puedeVerGastos;
    final canFotos = isAdmin || perms.puedeSubirImagenes;
    final canPlanos = isAdmin || perms.puedeVerPlanos;
    final canReportes = isAdmin || perms.puedeVerReportes;

    final folderCards = <Widget>[
      if (canGastos)
        _FolderCard(
          icon: Icons.receipt_long_rounded,
          badgeColor: const Color(0xFFEEF4FF),
          iconColor: const Color(0xFF1D4ED8),
          title: 'Gastos',
          subtitle: formatMoney(totalGastado),
          onTap: () => _abrirYSincronizar(
            ObraDetailScreen(obra: obra, initialTab: 0),
          ),
        ),
      _FolderCard(
        icon: Icons.checklist_rounded,
        badgeColor: const Color(0xFFECFDF3),
        iconColor: AppColors.success,
        title: 'Tareas',
        subtitle: '${avancePromedio.toStringAsFixed(1)}% · $totalTareas tareas',
        onTap: () => _abrirYSincronizar(
          ObraDetailScreen(obra: obra, initialTab: 1),
        ),
      ),
      if (canFotos)
        _FolderCard(
          icon: Icons.photo_library_rounded,
          badgeColor: const Color(0xFFFFF4ED),
          iconColor: const Color(0xFFD97706),
          title: 'Evidencias',
          subtitle: totalEvidencias == 1 ? '1 foto' : '$totalEvidencias fotos',
          onTap: () => _abrirYSincronizar(EvidenciasScreen(obra: obra)),
        ),
      if (canPlanos)
        _FolderCard(
          icon: Icons.architecture_rounded,
          badgeColor: const Color(0xFFF4F3FF),
          iconColor: const Color(0xFF6941C6),
          title: 'Planos',
          subtitle: totalPlanos == 1 ? '1 archivo' : '$totalPlanos archivos',
          onTap: () => _abrirYSincronizar(PlanosScreen(obra: obra)),
        ),
      if (canReportes)
        _FolderCard(
          icon: Icons.pie_chart_outline_rounded,
          badgeColor: AppColors.background,
          iconColor: AppColors.primary,
          title: 'Resumen',
          subtitle: 'KPIs y categorías',
          onTap: () => _abrirYSincronizar(
            ObraDetailScreen(obra: obra, initialTab: 2),
          ),
        ),
      if (isAdmin)
        _FolderCard(
          icon: Icons.groups_rounded,
          badgeColor: const Color(0xFFEEF2FF),
          iconColor: const Color(0xFF4338CA),
          title: 'Equipo',
          subtitle: 'Colaboradores',
          onTap: () => _abrirYSincronizar(
            ColaboradoresScreen(obra: obra),
          ),
        ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              obra.nombre,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              obra.codigoObra,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          if (canReportes)
            IconButton(
              tooltip: 'Exportar Excel',
              icon: const Icon(
                Icons.file_download_outlined,
                color: AppColors.textPrimary,
              ),
              onPressed: () => descargarReporteExcel(
                context,
                obraId: obra.id,
                codigoObra: obra.codigoObra,
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: CupertinoActivityIndicator(radius: 9),
            )
          else
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.textPrimary,
              ),
              onPressed: () {
                setState(() => _loading = true);
                _cargarResumen();
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _cargarResumen,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Tarjeta resumen oscura minimalista
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x26FFFFFF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          obra.codigoObra,
                          style: const TextStyle(
                            color: AppColors.textOnPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${avancePromedio.toStringAsFixed(1)}% avance',
                        style: const TextStyle(
                          color: AppColors.textOnPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (obra.cliente != null && obra.cliente!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      obra.cliente!,
                      style: const TextStyle(
                        color: Color(0xFFD1D1D6),
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (canGastos) ...[
                    Text(
                      formatMoney(totalGastado),
                      style: const TextStyle(
                        color: AppColors.textOnPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ejercido de ${formatMoney(presupuesto)}',
                      style: const TextStyle(
                        color: Color(0xFFB0B0B8),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: pctEjercido,
                        minHeight: 7,
                        backgroundColor: const Color(0x33FFFFFF),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.textOnPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${(pctEjercido * 100).toStringAsFixed(1)}% presupuesto usado',
                          style: const TextStyle(
                            color: Color(0xFFD1D1D6),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'Disp. ${formatMoney(presupuesto - totalGastado)}',
                          style: const TextStyle(
                            color: Color(0xFFD1D1D6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(
                      obra.nombre,
                      style: const TextStyle(
                        color: AppColors.textOnPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$totalTareas tareas · $totalEvidencias fotos · $totalPlanos planos',
                      style: const TextStyle(
                        color: Color(0xFFD1D1D6),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Carpetas de la obra',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.12,
              children: folderCards,
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    required this.icon,
    required this.badgeColor,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color badgeColor;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: iconColor, size: 23),
                  ),
                  const Icon(
                    Icons.folder_outlined,
                    size: 18,
                    color: AppColors.inputBorder,
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
