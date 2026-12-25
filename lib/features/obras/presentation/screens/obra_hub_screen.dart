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
import '../widgets/obra_hub_chart_card.dart';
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

  Future<void> _cambiarEstatusObra({
    required ObraModel obra,
    required bool finalizar,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          finalizar ? 'Terminar obra' : 'Reactivar obra',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          finalizar
              ? '¿Marcar "${obra.nombre}" como terminada? No se eliminará; quedará disponible en el apartado de Obras terminadas.'
              : '¿Deseas reactivar "${obra.nombre}" para que vuelva a aparecer en Proyectos activos?',
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: finalizar ? AppColors.success : AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              minimumSize: const Size(0, 40),
            ),
            child: Text(finalizar ? 'Terminar obra' : 'Reactivar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final nuevoEstatus = finalizar ? 'finalizada' : 'en_proceso';
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repository.actualizarEstatusObra(obra.id, nuevoEstatus);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            finalizar
                ? 'Obra marcada como terminada.'
                : 'Obra reactivada y movida a activas.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _cargarResumen();
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('No se pudo actualizar el estatus: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmarEliminarObra(ObraModel obra) async {
    final resumen = _resumen;
    final gastosCount = resumen?.obra.totalGastos ?? obra.totalGastos;
    final tareasCount = resumen?.tareasResumen.total ?? 0;
    final evidenciasCount = resumen?.evidenciasTotal ?? 0;
    final planosCount = resumen?.planosTotal ?? 0;

    final items = <String>[
      if (gastosCount > 0)
        '$gastosCount ${gastosCount == 1 ? "gasto" : "gastos"}',
      if (tareasCount > 0)
        '$tareasCount ${tareasCount == 1 ? "tarea" : "tareas"}',
      if (evidenciasCount > 0)
        '$evidenciasCount ${evidenciasCount == 1 ? "imagen / evidencia" : "imágenes / evidencias"}',
      if (planosCount > 0)
        '$planosCount ${planosCount == 1 ? "plano" : "planos"}',
    ];
    final hasInfo = items.isNotEmpty;

    final action = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              hasInfo
                  ? Icons.warning_amber_rounded
                  : Icons.delete_outline_rounded,
              color: hasInfo ? const Color(0xFFD97706) : AppColors.error,
              size: 24,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hasInfo ? 'Obra con información' : 'Eliminar obra',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasInfo
                  ? 'Estás a punto de eliminar "${obra.nombre}" junto con toda su información registrada. Esta acción no se puede deshacer:'
                  : '¿Seguro que deseas eliminar permanentemente "${obra.nombre}"?',
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            if (hasInfo) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '• $item',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop('cancel'),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          if (hasInfo && obra.estatus != 'finalizada')
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop('terminar'),
              child: const Text(
                'Terminar obra',
                style: TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop('delete'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.textOnPrimary,
              minimumSize: const Size(0, 40),
            ),
            child: Text(hasInfo ? 'Eliminar todo' : 'Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted || action == null || action == 'cancel') return;
    if (action == 'terminar') {
      await _cambiarEstatusObra(obra: obra, finalizar: true);
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repository.eliminarObra(obra.id);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Obra "${obra.nombre}" eliminada.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('No se pudo eliminar la obra: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final obra = _resumen?.obra ?? widget.obra;
    final totalGastado = _resumen?.totalGastado ?? obra.totalGastado;
    final totalAprobado = _resumen?.totalAprobado ?? 0.0;
    final totalPendiente = _resumen?.totalPendiente ?? 0.0;
    final presupuesto = obra.presupuestoAsignado;
    final disponible = presupuesto - totalGastado;
    final pctEjercido = presupuesto > 0
        ? (totalGastado / presupuesto).clamp(0.0, 1.0)
        : obra.porcentajeEjercido;
    final tareasResumen = _resumen?.tareasResumen ??
        const TareasResumenModel(
          total: 0,
          completadas: 0,
          enProceso: 0,
          pendientes: 0,
          bloqueadas: 0,
          avancePromedio: 0,
        );
    final avancePromedio = tareasResumen.avancePromedio;
    final totalTareas = tareasResumen.total;
    final totalEvidencias = _resumen?.evidenciasTotal ?? 0;
    final totalPlanos = _resumen?.planosTotal ?? 0;

    final perms = widget.obra;
    final isAdmin = SessionManager.instance.usuario?.rol == 'admin';
    final canGastos = isAdmin || perms.puedeVerGastos;
    final canFotos = isAdmin || perms.puedeSubirImagenes;
    final canPlanos = isAdmin || perms.puedeVerPlanos;
    final canReportes = isAdmin || perms.puedeVerReportes;

    final meta = _estatusMeta(obra.estatus);

    final folderItems = <_ModuleItemData>[
      if (canGastos)
        _ModuleItemData(
          icon: Icons.receipt_long_rounded,
          badgeColor: const Color(0xFFEEF4FF),
          iconColor: const Color(0xFF1D4ED8),
          title: 'Gastos',
          subtitle: totalPendiente > 0
              ? 'Con movimientos por aprobar'
              : '${obra.totalGastos} ${obra.totalGastos == 1 ? "movimiento" : "movimientos"}',
          trailingValue: formatMoney(totalGastado),
          trailingHighlight: totalPendiente > 0,
          progress: pctEjercido,
          progressColor: pctEjercido >= 0.95
              ? AppColors.error
              : pctEjercido >= 0.80
                  ? const Color(0xFFD97706)
                  : const Color(0xFF1D4ED8),
          onTap: () => _abrirYSincronizar(
            ObraDetailScreen(obra: obra, initialTab: 0),
          ),
        ),
      _ModuleItemData(
        icon: Icons.checklist_rounded,
        badgeColor: const Color(0xFFECFDF3),
        iconColor: AppColors.success,
        title: 'Tareas',
        subtitle:
            '$totalTareas ${totalTareas == 1 ? "actividad asignada" : "actividades asignadas"}',
        trailingValue: '${avancePromedio.toStringAsFixed(0)}%',
        progress: (avancePromedio / 100).clamp(0.0, 1.0),
        progressColor: AppColors.success,
        onTap: () => _abrirYSincronizar(
          ObraDetailScreen(obra: obra, initialTab: 1),
        ),
      ),
      if (canFotos)
        _ModuleItemData(
          icon: Icons.photo_library_rounded,
          badgeColor: const Color(0xFFFFF4ED),
          iconColor: const Color(0xFFD97706),
          title: 'Evidencias',
          subtitle: 'Galería fotográfica de la obra',
          trailingValue:
              totalEvidencias == 1 ? '1 foto' : '$totalEvidencias fotos',
          onTap: () => _abrirYSincronizar(EvidenciasScreen(obra: obra)),
        ),
      if (canPlanos)
        _ModuleItemData(
          icon: Icons.architecture_rounded,
          badgeColor: const Color(0xFFF4F3FF),
          iconColor: const Color(0xFF6941C6),
          title: 'Planos',
          subtitle: 'Documentos y planos técnicos',
          trailingValue:
              totalPlanos == 1 ? '1 archivo' : '$totalPlanos archivos',
          onTap: () => _abrirYSincronizar(PlanosScreen(obra: obra)),
        ),
      if (canReportes)
        _ModuleItemData(
          icon: Icons.pie_chart_outline_rounded,
          badgeColor: AppColors.background,
          iconColor: AppColors.primary,
          title: 'Resumen',
          subtitle: 'KPIs, categorías y reportes',
          onTap: () => _abrirYSincronizar(
            ObraDetailScreen(obra: obra, initialTab: 2),
          ),
        ),
      if (isAdmin)
        _ModuleItemData(
          icon: Icons.groups_rounded,
          badgeColor: const Color(0xFFEEF2FF),
          iconColor: const Color(0xFF4338CA),
          title: 'Equipo',
          subtitle: 'Colaboradores y permisos',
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
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (canReportes)
            IconButton(
              tooltip: 'Exportar reporte',
              icon: const Icon(
                Icons.file_download_outlined,
                color: AppColors.textPrimary,
              ),
              onPressed: () => mostrarOpcionesExportacion(
                context,
                obra: obra,
                resumen: _resumen,
                repository: _repository,
              ),
            ),
          if (isAdmin)
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              icon: const Icon(
                Icons.more_vert_rounded,
                color: AppColors.textPrimary,
              ),
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onSelected: (value) {
                if (value == 'terminar') {
                  _cambiarEstatusObra(obra: obra, finalizar: true);
                } else if (value == 'reactivar') {
                  _cambiarEstatusObra(obra: obra, finalizar: false);
                } else if (value == 'eliminar') {
                  _confirmarEliminarObra(obra);
                }
              },
              itemBuilder: (_) => [
                if (obra.estatus != 'finalizada')
                  const PopupMenuItem<String>(
                    value: 'terminar',
                    child: Row(
                      children: [
                        Icon(
                          Icons.task_alt_rounded,
                          size: 19,
                          color: AppColors.success,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Terminar obra',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                else
                  const PopupMenuItem<String>(
                    value: 'reactivar',
                    child: Row(
                      children: [
                        Icon(
                          Icons.restore_rounded,
                          size: 19,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Reactivar obra',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'eliminar',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppColors.error,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Eliminar obra',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
            // Tarjeta resumen oscura con gradiente
            Container(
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
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x24FFFFFF),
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
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: meta.darkBgColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: meta.dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              meta.label,
                              style: const TextStyle(
                                color: AppColors.textOnPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${avancePromedio.toStringAsFixed(0)}% obra',
                        style: const TextStyle(
                          color: Color(0xFFD1D1D6),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if ((obra.cliente != null && obra.cliente!.isNotEmpty) ||
                      (obra.direccion != null &&
                          obra.direccion!.isNotEmpty)) ...[
                    const SizedBox(height: 12),
                    if (obra.cliente != null && obra.cliente!.isNotEmpty)
                      Text(
                        obra.cliente!,
                        style: const TextStyle(
                          color: Color(0xFFE5E5EA),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (obra.direccion != null &&
                        obra.direccion!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13.5,
                            color: Color(0xFFAEAEB6),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              obra.direccion!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFAEAEB6),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 14),
                  if (canGastos) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ejercido',
                              style: TextStyle(
                                color: Color(0xFFAEAEB6),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatMoney(totalGastado),
                              style: const TextStyle(
                                color: AppColors.textOnPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x20FFFFFF),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${(pctEjercido * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(
                              color: AppColors.textOnPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: pctEjercido,
                        minHeight: 6,
                        backgroundColor: const Color(0x26FFFFFF),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          pctEjercido >= 0.95
                              ? const Color(0xFFFF6B6B)
                              : pctEjercido >= 0.80
                                  ? const Color(0xFFFBBF24)
                                  : AppColors.textOnPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _HeroStatBox(
                            label: 'Presupuesto',
                            value: formatMoney(presupuesto),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HeroStatBox(
                            label: 'Disponible',
                            value: formatMoney(disponible),
                            valueColor: disponible < 0
                                ? const Color(0xFFFF8A80)
                                : AppColors.textOnPrimary,
                          ),
                        ),
                      ],
                    ),
                    if (_resumen != null &&
                        (totalAprobado > 0 || totalPendiente > 0)) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroStatBox(
                              label: 'Aprobado',
                              value: formatMoney(totalAprobado),
                              valueColor: const Color(0xFF6EE7B7),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeroStatBox(
                              label: 'Por aprobar',
                              value: formatMoney(totalPendiente),
                              valueColor: const Color(0xFFFCD34D),
                            ),
                          ),
                        ],
                      ),
                    ],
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
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _MiniHeroBadge(label: '$totalTareas tareas'),
                        const SizedBox(width: 8),
                        _MiniHeroBadge(label: '$totalEvidencias fotos'),
                        const SizedBox(width: 8),
                        _MiniHeroBadge(label: '$totalPlanos planos'),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Gráfica analítica de la obra (categorías + tareas)
            if (_resumen != null &&
                ((canGastos && _resumen!.porCategoria.isNotEmpty) ||
                    tareasResumen.total > 0)) ...[
              const SizedBox(height: 16),
              ObraHubChartCard(
                showFinancials: canGastos,
                porCategoria: _resumen!.porCategoria,
                tareasResumen: tareasResumen,
                totalGastado: totalGastado,
              ),
            ],

            const SizedBox(height: 22),
            Row(
              children: [
                const Text(
                  'Carpetas de la obra',
                  style: TextStyle(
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
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${folderItems.length}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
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
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < folderItems.length; i++) ...[
                    _ModuleListRow(item: folderItems[i]),
                    if (i < folderItems.length - 1)
                      const Divider(
                        height: 1,
                        thickness: 0.7,
                        indent: 70,
                        endIndent: 16,
                        color: Color(0xFFECECF1),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStatBox extends StatelessWidget {
  const _HeroStatBox({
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
        color: const Color(0x16FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFAEAEB6),
              fontSize: 10.5,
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

class _MiniHeroBadge extends StatelessWidget {
  const _MiniHeroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x20FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.textOnPrimary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ModuleItemData {
  const _ModuleItemData({
    required this.icon,
    required this.badgeColor,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingValue,
    this.trailingHighlight = false,
    this.progress,
    this.progressColor,
  });

  final IconData icon;
  final Color badgeColor;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? trailingValue;
  final bool trailingHighlight;
  final double? progress;
  final Color? progressColor;
  final VoidCallback onTap;
}

class _ModuleListRow extends StatelessWidget {
  const _ModuleListRow({required this.item});

  final _ModuleItemData item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: item.badgeColor,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(item.icon, color: item.iconColor, size: 21),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (item.trailingHighlight) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD97706),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (item.progress != null) ...[
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: item.progress,
                          minHeight: 3.5,
                          backgroundColor: const Color(0xFFECECF1),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            item.progressColor ?? AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (item.trailingValue != null) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.trailingValue!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFFAEAEB6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HubEstatusMeta {
  const _HubEstatusMeta({
    required this.label,
    required this.dotColor,
    required this.darkBgColor,
  });

  final String label;
  final Color dotColor;
  final Color darkBgColor;
}

_HubEstatusMeta _estatusMeta(String raw) {
  switch (raw.toLowerCase()) {
    case 'en_proceso':
      return const _HubEstatusMeta(
        label: 'En proceso',
        dotColor: Color(0xFF34D399),
        darkBgColor: Color(0x2810B981),
      );
    case 'finalizada':
    case 'completada':
      return const _HubEstatusMeta(
        label: 'Finalizada',
        dotColor: Color(0xFF60A5FA),
        darkBgColor: Color(0x283B82F6),
      );
    case 'pausada':
    case 'suspendida':
      return const _HubEstatusMeta(
        label: 'Pausada',
        dotColor: Color(0xFFFBBF24),
        darkBgColor: Color(0x28F59E0B),
      );
    case 'planificacion':
    default:
      return const _HubEstatusMeta(
        label: 'Planificación',
        dotColor: Color(0xFFD1D1D6),
        darkBgColor: Color(0x24FFFFFF),
      );
  }
}
