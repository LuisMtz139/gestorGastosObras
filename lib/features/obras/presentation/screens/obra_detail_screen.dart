import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/security/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/report_downloader.dart';
import '../../../../sync/outbox_queue.dart';
import '../../../../sync/sync_manager.dart';
import '../../../tareas/data/tareas_repository.dart';
import '../../../tareas/models/tarea_model.dart';
import '../../data/obras_repository.dart';
import '../../models/obra_model.dart';

class ObraDetailScreen extends StatefulWidget {
  const ObraDetailScreen({
    super.key,
    required this.obra,
    this.initialTab = 0,
  });

  final ObraModel obra;
  final int initialTab;

  @override
  State<ObraDetailScreen> createState() => _ObraDetailScreenState();
}

class _ObraDetailScreenState extends State<ObraDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ObrasRepository _obrasRepo = const ObrasRepository();
  final TareasRepository _tareasRepo = TareasRepository();
  final SyncManager _syncManager = SyncManager();

  bool _loading = true;
  bool _syncing = false;
  String? _error;

  List<GastoModel> _gastos = const [];
  List<CategoriaGastoModel> _categorias = const [];
  List<TareaModel> _tareas = const [];
  ObraResumenModel? _resumen;

  bool get _isAdmin => SessionManager.instance.usuario?.rol == 'admin';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    OutboxQueue.instance.addListener(_onOutboxChanged);
    _cargarTodo();
  }

  @override
  void dispose() {
    OutboxQueue.instance.removeListener(_onOutboxChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onOutboxChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _cargarTodo() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _obrasRepo.obtenerGastos(widget.obra.id),
        _obrasRepo.obtenerCategorias(),
        _tareasRepo.obtenerTareas(widget.obra.id),
        _obrasRepo.obtenerResumen(widget.obra.id),
      ]);
      if (!mounted) return;
      setState(() {
        _gastos = results[0] as List<GastoModel>;
        _categorias = results[1] as List<CategoriaGastoModel>;
        _tareas = results[2] as List<TareaModel>;
        _resumen = results[3] as ObraResumenModel;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sincronizarPendientes() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final result = await _syncManager.flush();
      if (!mounted) return;
      if (result.fallidos == 0) {
        _showSnack('Sincronización completada.');
        await _cargarTodo();
      } else {
        _showSnack(
          'Pendientes por sincronizar (${result.fallidos} con error).',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _abrirFormularioGasto() async {
    if (_categorias.isEmpty) {
      _showSnack('No hay categorías disponibles todavía.');
      return;
    }
    final synced = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NuevoGastoSheet(
        obraId: widget.obra.id,
        categorias: _categorias,
        repository: _obrasRepo,
      ),
    );
    if (synced == null || !mounted) return;
    if (synced) {
      _showSnack('Gasto registrado y sincronizado.');
      await _cargarTodo();
    } else {
      _showSnack('Sin conexión: gasto guardado en cola local.');
    }
  }

  Future<void> _cambiarEstatusGasto(GastoModel gasto, String estatus) async {
    try {
      await _obrasRepo.actualizarEstatusGasto(gasto.id, estatus);
      if (!mounted) return;
      _showSnack(
        estatus == 'aprobado' ? 'Gasto aprobado.' : 'Gasto rechazado.',
      );
      await _cargarTodo();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString());
    }
  }

  Future<void> _confirmarEliminarGasto(GastoModel gasto) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Eliminar gasto'),
        content: Text(
          '¿Seguro que deseas eliminar "${gasto.concepto}" (${formatMoney(gasto.monto)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Eliminar',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _obrasRepo.eliminarGasto(gasto.id);
      if (!mounted) return;
      _showSnack('Gasto eliminado.');
      await _cargarTodo();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString());
    }
  }

  Future<void> _abrirFormularioTarea() async {
    final saved = await showModalBottomSheet<TareaModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NuevaTareaSheet(
        obraId: widget.obra.id,
        repository: _tareasRepo,
      ),
    );
    if (saved == null || !mounted) return;
    if (saved.syncStatus == 'synced') {
      _showSnack('Tarea guardada y sincronizada.');
      await _cargarTodo();
    } else {
      setState(() => _tareas = [saved, ..._tareas]);
      _showSnack('Sin conexión: tarea guardada en cola local.');
    }
  }

  Future<void> _abrirDialogoAvance(TareaModel tarea) async {
    final updated = await showDialog<TareaModel>(
      context: context,
      builder: (_) => _AvanceTareaDialog(
        tarea: tarea,
        repository: _tareasRepo,
      ),
    );
    if (updated == null || !mounted) return;
    if (updated.syncStatus == 'synced') {
      _showSnack('Avance actualizado (${updated.porcentajeAvance}%).');
      await _cargarTodo();
    } else {
      setState(() {
        _tareas = _tareas
            .map((t) => t.id == updated.id ? updated : t)
            .toList();
      });
      _showSnack('Sin conexión: cambio guardado en cola local.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = OutboxQueue.instance.length;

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
              widget.obra.nombre,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              widget.obra.codigoObra,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          if (pendingCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ActionChip(
                onPressed: _syncing ? null : _sincronizarPendientes,
                backgroundColor: const Color(0xFFFFF4ED),
                side: const BorderSide(color: Color(0xFFF9DBAF)),
                avatar: _syncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CupertinoActivityIndicator(radius: 7),
                      )
                    : const Icon(
                        Icons.sync_rounded,
                        size: 16,
                        color: Color(0xFFB54708),
                      ),
                label: Text(
                  '$pendingCount pend.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB54708),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            onPressed: _cargarTodo,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.5,
          labelStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
          tabs: const [
            Tab(text: 'Gastos'),
            Tab(text: 'Tareas'),
            Tab(text: 'Resumen'),
          ],
        ),
      ),
      floatingActionButton: _buildFab(),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 14))
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _cargarTodo)
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _GastosTab(
                      gastos: _gastos,
                      isAdmin: _isAdmin,
                      onRefresh: _cargarTodo,
                      onApprove: (g) => _cambiarEstatusGasto(g, 'aprobado'),
                      onReject: (g) => _cambiarEstatusGasto(g, 'rechazado'),
                      onDelete: _confirmarEliminarGasto,
                    ),
                    _TareasTab(
                      tareas: _tareas,
                      onRefresh: _cargarTodo,
                      onEditProgress: _abrirDialogoAvance,
                    ),
                    _ResumenTab(
                      resumen: _resumen,
                      onRefresh: _cargarTodo,
                      onExportExcel: () => descargarReporteExcel(
                        context,
                        obraId: widget.obra.id,
                        codigoObra: widget.obra.codigoObra,
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget? _buildFab() {
    if (_loading || _error != null) return null;
    if (_tabController.index == 0) {
      return FloatingActionButton.extended(
        onPressed: _abrirFormularioGasto,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Gasto',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      );
    }
    if (_tabController.index == 1) {
      return FloatingActionButton.extended(
        onPressed: _abrirFormularioTarea,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Tarea',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      );
    }
    return null;
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 60),
        const Icon(
          Icons.cloud_off_rounded,
          size: 48,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.error),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: onRetry,
          child: const Text('Reintentar'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 1: GASTOS
// ---------------------------------------------------------------------------

class _GastosTab extends StatefulWidget {
  const _GastosTab({
    required this.gastos,
    required this.isAdmin,
    required this.onRefresh,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final List<GastoModel> gastos;
  final bool isAdmin;
  final Future<void> Function() onRefresh;
  final ValueChanged<GastoModel> onApprove;
  final ValueChanged<GastoModel> onReject;
  final ValueChanged<GastoModel> onDelete;

  @override
  State<_GastosTab> createState() => _GastosTabState();
}

class _GastosTabState extends State<_GastosTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'todos';

  static const _statusOptions = <(String, String)>[
    ('todos', 'Todos'),
    ('pendiente', 'Pendiente'),
    ('aprobado', 'Aprobado'),
    ('rechazado', 'Rechazado'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<GastoModel> get _filteredGastos {
    final q = _query.trim().toLowerCase();
    return widget.gastos.where((g) {
      if (_statusFilter != 'todos' && g.estatusAprobacion != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      final conceptoMatch = g.concepto.toLowerCase().contains(q);
      final proveedorMatch = (g.proveedor ?? '').toLowerCase().contains(q);
      final catMatch = g.categoriaNombre.toLowerCase().contains(q);
      return conceptoMatch || proveedorMatch || catMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredGastos;

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Buscar por concepto o proveedor...',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.background,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (value, label) in _statusOptions)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _statusFilter == value,
                          onSelected: (_) =>
                              setState(() => _statusFilter = value),
                          showCheckmark: false,
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.background,
                          side: BorderSide.none,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _statusFilter == value
                                ? AppColors.textOnPrimary
                                : AppColors.textPrimary,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            color: AppColors.primary,
            child: filtered.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(32),
                    children: [
                      const SizedBox(height: 60),
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 52,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.gastos.isEmpty
                            ? 'Sin gastos registrados aún.\nToca "+ Gasto" para agregar el primero.'
                            : 'No hay gastos que coincidan con el filtro.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final g = filtered[index];
                      final statusColor = _gastoStatusColor(g.estatusAprobacion);
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.receipt_outlined,
                                    color: AppColors.textPrimary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g.concepto,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14.5,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${g.categoriaNombre} · ${g.fechaGasto}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      formatMoney(g.monto),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    _StatusPill(
                                      label: g.estatusAprobacion,
                                      color: statusColor,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (g.proveedor != null &&
                                g.proveedor!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Proveedor: ${g.proveedor} · ${g.metodoPago}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            if (widget.isAdmin) ...[
                              const SizedBox(height: 10),
                              const Divider(
                                height: 1,
                                color: AppColors.background,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (g.estatusAprobacion != 'aprobado')
                                    TextButton.icon(
                                      onPressed: () => widget.onApprove(g),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.success,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Aprobar',
                                        style: TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  if (g.estatusAprobacion != 'rechazado')
                                    TextButton.icon(
                                      onPressed: () => widget.onReject(g),
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            AppColors.textSecondary,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(
                                        Icons.cancel_outlined,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Rechazar',
                                        style: TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: 'Eliminar gasto',
                                    onPressed: () => widget.onDelete(g),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: AppColors.error,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Color _gastoStatusColor(String estatus) {
    switch (estatus) {
      case 'aprobado':
        return AppColors.success;
      case 'rechazado':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }
}

// ---------------------------------------------------------------------------
// TAB 2: TAREAS
// ---------------------------------------------------------------------------

class _TareasTab extends StatefulWidget {
  const _TareasTab({
    required this.tareas,
    required this.onRefresh,
    required this.onEditProgress,
  });

  final List<TareaModel> tareas;
  final Future<void> Function() onRefresh;
  final ValueChanged<TareaModel> onEditProgress;

  @override
  State<_TareasTab> createState() => _TareasTabState();
}

class _TareasTabState extends State<_TareasTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'todas';

  static const _statusOptions = <(String, String)>[
    ('todas', 'Todas'),
    ('pendiente', 'Pendiente'),
    ('en_proceso', 'En proceso'),
    ('completada', 'Completada'),
    ('bloqueada', 'Bloqueada'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<TareaModel> get _filteredTareas {
    final q = _query.trim().toLowerCase();
    return widget.tareas.where((t) {
      if (_statusFilter != 'todas' && t.estatus != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return t.titulo.toLowerCase().contains(q) ||
          (t.descripcion ?? '').toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTareas;

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Buscar tarea por título...',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.background,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (value, label) in _statusOptions)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _statusFilter == value,
                          onSelected: (_) =>
                              setState(() => _statusFilter = value),
                          showCheckmark: false,
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.background,
                          side: BorderSide.none,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _statusFilter == value
                                ? AppColors.textOnPrimary
                                : AppColors.textPrimary,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            color: AppColors.primary,
            child: filtered.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(32),
                    children: [
                      const SizedBox(height: 60),
                      const Icon(
                        Icons.checklist_rounded,
                        size: 52,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.tareas.isEmpty
                            ? 'Sin tareas asignadas aún.\nToca "+ Tarea" para crear la primera.'
                            : 'No hay tareas que coincidan con el filtro.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final t = filtered[index];
                      return Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => widget.onEditProgress(t),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        t.titulo,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    _StatusPill(
                                      label: t.prioridad == 'critica'
                                          ? 'crítica'
                                          : t.prioridad,
                                      color: _priorityColor(t.prioridad),
                                    ),
                                  ],
                                ),
                                if (t.descripcion != null &&
                                    t.descripcion!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    t.descripcion!,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _StatusPill(
                                      label: t.estatus.replaceAll('_', ' '),
                                      color: _taskStatusColor(t.estatus),
                                    ),
                                    if (t.fechaLimite != null &&
                                        t.fechaLimite!.isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        'Límite: ${t.fechaLimite}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    Text(
                                      '${t.porcentajeAvance}%',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: (t.porcentajeAvance / 100)
                                        .clamp(0.0, 1.0),
                                    minHeight: 6,
                                    backgroundColor: AppColors.background,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      t.porcentajeAvance == 100
                                          ? AppColors.success
                                          : AppColors.primary,
                                    ),
                                  ),
                                ),
                                if (t.syncStatus == 'pending') ...[
                                  const SizedBox(height: 6),
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 13,
                                        color: Color(0xFFB54708),
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Pendiente de sincronizar',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFFB54708),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Color _priorityColor(String prioridad) {
    switch (prioridad) {
      case 'critica':
        return AppColors.error;
      case 'alta':
        return const Color(0xFFD97706);
      case 'media':
        return const Color(0xFF2563EB);
      default:
        return AppColors.textSecondary;
    }
  }

  Color _taskStatusColor(String estatus) {
    switch (estatus) {
      case 'completada':
        return AppColors.success;
      case 'bloqueada':
        return AppColors.error;
      case 'en_proceso':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }
}

// ---------------------------------------------------------------------------
// TAB 3: RESUMEN
// ---------------------------------------------------------------------------

class _ResumenTab extends StatefulWidget {
  const _ResumenTab({
    required this.resumen,
    required this.onRefresh,
    required this.onExportExcel,
  });

  final ObraResumenModel? resumen;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onExportExcel;

  @override
  State<_ResumenTab> createState() => _ResumenTabState();
}

class _ResumenTabState extends State<_ResumenTab> {
  bool _exporting = false;

  Future<void> _exportar() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await widget.onExportExcel();
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.resumen;
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: AppColors.primary,
      child: data == null
          ? ListView(
              padding: const EdgeInsets.all(32),
              children: const [
                SizedBox(height: 80),
                Text(
                  'Resumen no disponible.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _exporting ? null : _exportar,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.inputBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _exporting
                        ? const CupertinoActivityIndicator(radius: 8)
                        : const Icon(Icons.file_download_outlined, size: 19),
                    label: Text(
                      _exporting ? 'Exportando...' : 'Exportar Excel',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Total gastado',
                        value: formatMoney(data.totalGastado),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiCard(
                        label: 'Aprobado',
                        value: formatMoney(data.totalAprobado),
                        accent: AppColors.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Por aprobar',
                        value: formatMoney(data.totalPendiente),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiCard(
                        label: 'Disponible',
                        value: formatMoney(data.presupuestoDisponible),
                        accent: data.presupuestoDisponible < 0
                            ? AppColors.error
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Avance promedio',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${data.tareasResumen.avancePromedio.toStringAsFixed(1)}%',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (data.tareasResumen.avancePromedio / 100)
                              .clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: AppColors.background,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MiniCount(
                            label: 'Total',
                            value: data.tareasResumen.total,
                          ),
                          _MiniCount(
                            label: 'Completadas',
                            value: data.tareasResumen.completadas,
                            color: AppColors.success,
                          ),
                          _MiniCount(
                            label: 'En proceso',
                            value: data.tareasResumen.enProceso,
                          ),
                          _MiniCount(
                            label: 'Pendientes',
                            value: data.tareasResumen.pendientes,
                          ),
                          _MiniCount(
                            label: 'Bloqueadas',
                            value: data.tareasResumen.bloqueadas,
                            color: AppColors.error,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gastos por categoría',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (data.porCategoria.isEmpty)
                        const Text(
                          'Sin gastos categorizados aún.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                          ),
                        )
                      else
                        for (final cat in data.porCategoria)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${cat.categoriaNombre} (${cat.cantidad})',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatMoney(cat.total),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: data.totalGastado > 0
                                        ? (cat.total / data.totalGastado)
                                            .clamp(0.0, 1.0)
                                        : 0,
                                    minHeight: 6,
                                    backgroundColor: AppColors.background,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    this.accent = AppColors.textPrimary,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: accent,
                letterSpacing: -0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCount extends StatelessWidget {
  const _MiniCount({
    required this.label,
    required this.value,
    this.color = AppColors.textSecondary,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: $value',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// BOTTOM SHEETS & DIALOGS
// ---------------------------------------------------------------------------

class _NuevoGastoSheet extends StatefulWidget {
  const _NuevoGastoSheet({
    required this.obraId,
    required this.categorias,
    required this.repository,
  });

  final String obraId;
  final List<CategoriaGastoModel> categorias;
  final ObrasRepository repository;

  @override
  State<_NuevoGastoSheet> createState() => _NuevoGastoSheetState();
}

class _NuevoGastoSheetState extends State<_NuevoGastoSheet> {
  final _conceptoCtrl = TextEditingController();
  final _proveedorCtrl = TextEditingController();
  final _montoCtrl = TextEditingController();
  late int _categoriaId;
  String _metodoPago = 'efectivo';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categoriaId = widget.categorias.first.id;
  }

  @override
  void dispose() {
    _conceptoCtrl.dispose();
    _proveedorCtrl.dispose();
    _montoCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final concepto = _conceptoCtrl.text.trim();
    final monto = double.tryParse(_montoCtrl.text.trim().replaceAll(',', ''));
    if (concepto.isEmpty || monto == null || monto < 0) {
      setState(() => _error = 'Ingresa un concepto y un monto válido.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final synced = await widget.repository.registrarGasto(
        obraId: widget.obraId,
        categoriaId: _categoriaId,
        concepto: concepto,
        proveedor: _proveedorCtrl.text,
        monto: monto,
        metodoPago: _metodoPago,
      );
      if (!mounted) return;
      Navigator.of(context).pop(synced);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Nuevo gasto',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _conceptoCtrl,
            decoration: const InputDecoration(
              labelText: 'Concepto',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _montoCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Monto (MXN)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _proveedorCtrl,
            decoration: const InputDecoration(
              labelText: 'Proveedor (opcional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _categoriaId,
                  decoration: const InputDecoration(
                    labelText: 'Categoría',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.categorias
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.nombre),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _categoriaId = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _metodoPago,
                  decoration: const InputDecoration(
                    labelText: 'Pago',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
                    DropdownMenuItem(
                      value: 'transferencia',
                      child: Text('Transferencia'),
                    ),
                    DropdownMenuItem(value: 'tarjeta', child: Text('Tarjeta')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _metodoPago = v);
                  },
                ),
              ),
            ],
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
                : const Text('Guardar gasto'),
          ),
        ],
      ),
    );
  }
}

class _NuevaTareaSheet extends StatefulWidget {
  const _NuevaTareaSheet({
    required this.obraId,
    required this.repository,
  });

  final String obraId;
  final TareasRepository repository;

  @override
  State<_NuevaTareaSheet> createState() => _NuevaTareaSheetState();
}

class _NuevaTareaSheetState extends State<_NuevaTareaSheet> {
  final _tituloCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();
  final _fechaCtrl = TextEditingController();
  String _prioridad = 'media';
  String _estatus = 'pendiente';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _descripcionCtrl.dispose();
    _fechaCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final titulo = _tituloCtrl.text.trim();
    if (titulo.isEmpty) {
      setState(() => _error = 'Ingresa un título para la tarea.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.guardarTarea(
        obraId: widget.obraId,
        titulo: titulo,
        descripcion: _descripcionCtrl.text,
        prioridad: _prioridad,
        estatus: _estatus,
        fechaLimite: _fechaCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Nueva tarea',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _tituloCtrl,
            decoration: const InputDecoration(
              labelText: 'Título',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descripcionCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Descripción (opcional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _prioridad,
                  decoration: const InputDecoration(
                    labelText: 'Prioridad',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'baja', child: Text('Baja')),
                    DropdownMenuItem(value: 'media', child: Text('Media')),
                    DropdownMenuItem(value: 'alta', child: Text('Alta')),
                    DropdownMenuItem(value: 'critica', child: Text('Crítica')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _prioridad = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _estatus,
                  decoration: const InputDecoration(
                    labelText: 'Estatus',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'pendiente',
                      child: Text('Pendiente'),
                    ),
                    DropdownMenuItem(
                      value: 'en_proceso',
                      child: Text('En proceso'),
                    ),
                    DropdownMenuItem(
                      value: 'completada',
                      child: Text('Completada'),
                    ),
                    DropdownMenuItem(
                      value: 'bloqueada',
                      child: Text('Bloqueada'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _estatus = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _fechaCtrl,
            decoration: const InputDecoration(
              labelText: 'Fecha límite YYYY-MM-DD (opcional)',
              border: OutlineInputBorder(),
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
                : const Text('Guardar tarea'),
          ),
        ],
      ),
    );
  }
}

class _AvanceTareaDialog extends StatefulWidget {
  const _AvanceTareaDialog({
    required this.tarea,
    required this.repository,
  });

  final TareaModel tarea;
  final TareasRepository repository;

  @override
  State<_AvanceTareaDialog> createState() => _AvanceTareaDialogState();
}

class _AvanceTareaDialogState extends State<_AvanceTareaDialog> {
  late double _avance;
  late String _estatus;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _avance = widget.tarea.porcentajeAvance.toDouble();
    _estatus = widget.tarea.estatus;
  }

  Future<void> _guardar() async {
    setState(() => _saving = true);
    final pct = _avance.round();
    final estatusFinal = pct == 100
        ? 'completada'
        : (pct > 0 && _estatus == 'pendiente' ? 'en_proceso' : _estatus);
    final saved = await widget.repository.guardarTarea(
      id: widget.tarea.id,
      obraId: widget.tarea.obraId,
      titulo: widget.tarea.titulo,
      descripcion: widget.tarea.descripcion,
      prioridad: widget.tarea.prioridad,
      estatus: estatusFinal,
      porcentajeAvance: pct,
      fechaLimite: widget.tarea.fechaLimite,
    );
    if (!mounted) return;
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.tarea.titulo,
        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Porcentaje de avance',
                style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
              ),
              Text(
                '${_avance.round()}%',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          Slider(
            value: _avance,
            min: 0,
            max: 100,
            divisions: 20,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _avance = v),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _estatus,
            decoration: const InputDecoration(
              labelText: 'Estatus',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'pendiente', child: Text('Pendiente')),
              DropdownMenuItem(value: 'en_proceso', child: Text('En proceso')),
              DropdownMenuItem(value: 'completada', child: Text('Completada')),
              DropdownMenuItem(value: 'bloqueada', child: Text('Bloqueada')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _estatus = v);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _guardar,
          style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
          child: _saving
              ? const CupertinoActivityIndicator(color: AppColors.textOnPrimary)
              : const Text('Guardar'),
        ),
      ],
    );
  }
}
