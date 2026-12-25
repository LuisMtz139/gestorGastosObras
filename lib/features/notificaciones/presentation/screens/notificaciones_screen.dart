import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/notificaciones_repository.dart';
import '../../models/notificacion_model.dart';

class NotificacionesScreen extends StatefulWidget {
  const NotificacionesScreen({super.key});

  @override
  State<NotificacionesScreen> createState() => _NotificacionesScreenState();
}

class _NotificacionesScreenState extends State<NotificacionesScreen> {
  final NotificacionesRepository _repository = const NotificacionesRepository();

  bool _loading = true;
  String? _error;
  List<NotificacionModel> _notificaciones = const [];

  @override
  void initState() {
    super.initState();
    _cargarNotificaciones();
  }

  Future<void> _cargarNotificaciones() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repository.obtenerNotificaciones();
      if (!mounted) return;
      setState(() => _notificaciones = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _marcarLeida(NotificacionModel notif) async {
    if (notif.leida) return;
    final previous = _notificaciones;
    setState(() {
      _notificaciones = _notificaciones
          .map((n) => n.id == notif.id ? n.copyWith(leida: true) : n)
          .toList();
    });
    try {
      await _repository.marcarLeida(notif.id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _notificaciones = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo marcar como leída: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _marcarTodasLeidas() async {
    if (_notificaciones.every((n) => n.leida)) return;
    final previous = _notificaciones;
    setState(() {
      _notificaciones =
          _notificaciones.map((n) => n.copyWith(leida: true)).toList();
    });
    try {
      await _repository.marcarTodasLeidas();
    } catch (e) {
      if (!mounted) return;
      setState(() => _notificaciones = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo actualizar: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _notificaciones.any((n) => !n.leida);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: const Text(
          'Notificaciones',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _marcarTodasLeidas,
              child: const Text(
                'Marcar todas',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _cargarNotificaciones,
        color: AppColors.primary,
        child: _loading
            ? const Center(child: CupertinoActivityIndicator(radius: 14))
            : _error != null
                ? ListView(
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
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _cargarNotificaciones,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  )
                : _notificaciones.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(32),
                        children: [
                          const SizedBox(height: 70),
                          Center(
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: const Icon(
                                Icons.notifications_none_rounded,
                                size: 34,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Sin notificaciones',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Aquí verás novedades de gastos, evidencias, tareas y equipo.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                        itemCount: _notificaciones.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final notif = _notificaciones[index];
                          return _NotificacionCard(
                            notificacion: notif,
                            onTap: () => _marcarLeida(notif),
                          );
                        },
                      ),
      ),
    );
  }
}

class _NotificacionCard extends StatelessWidget {
  const _NotificacionCard({
    required this.notificacion,
    required this.onTap,
  });

  final NotificacionModel notificacion;
  final VoidCallback onTap;

  IconData _iconForType(String tipo) {
    switch (tipo) {
      case 'gasto_nuevo':
        return Icons.receipt_long_rounded;
      case 'evidencia_subida':
        return Icons.photo_library_rounded;
      case 'tarea_actualizada':
        return Icons.checklist_rounded;
      case 'colaborador_asignado':
        return Icons.person_add_alt_1_rounded;
      default:
        return Icons.notifications_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = !notificacion.leida;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: unread ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _iconForType(notificacion.tipo),
                  size: 20,
                  color: unread
                      ? AppColors.textOnPrimary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notificacion.titulo,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notificacion.mensaje,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (notificacion.creadoEn.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        notificacion.creadoEn,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
