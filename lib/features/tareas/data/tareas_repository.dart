import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/offline_cache.dart';
import '../../../sync/outbox_queue.dart';
import '../models/tarea_model.dart';

class TareasRepository {
  TareasRepository({ApiClient? client, OutboxQueue? outbox})
      : _client = client ?? const ApiClient(),
        _outbox = outbox ?? OutboxQueue.instance;

  final ApiClient _client;
  final OutboxQueue _outbox;
  static const Uuid _uuid = Uuid();

  Future<List<TareaModel>> obtenerTareas(String obraId) async {
    final key = OfflineCache.keyTareas(obraId);
    try {
      final data = await _client.get('/obras/$obraId/tareas/');
      final list = (data['tareas'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      await OfflineCache.instance.saveJsonList(key, list);
      return list.map(TareaModel.fromJson).toList();
    } catch (_) {
      final cached = await OfflineCache.instance.readJsonList(key);
      if (cached != null) {
        return cached.map(TareaModel.fromJson).toList();
      }
      rethrow;
    }
  }

  /// Crea o actualiza una tarea. Si falla la red, encola en `OutboxQueue`
  /// y devuelve la tarea con `syncStatus: 'pending'`.
  Future<TareaModel> guardarTarea({
    String? id,
    required String obraId,
    required String titulo,
    String? descripcion,
    String prioridad = 'media',
    String estatus = 'pendiente',
    int porcentajeAvance = 0,
    String? fechaLimite,
  }) async {
    final now = DateTime.now().toUtc();
    final taskId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final cleanDescripcion =
        descripcion?.trim().isEmpty == true ? null : descripcion?.trim();
    final cleanFecha =
        fechaLimite?.trim().isEmpty == true ? null : fechaLimite?.trim();

    final tarea = TareaModel(
      id: taskId,
      obraId: obraId,
      titulo: titulo.trim(),
      descripcion: cleanDescripcion,
      prioridad: prioridad,
      estatus: estatus,
      porcentajeAvance: porcentajeAvance.clamp(0, 100),
      fechaLimite: cleanFecha,
      actualizadoEn: now.toIso8601String(),
      syncStatus: 'synced',
    );

    final payload = tarea.toSyncJson();

    try {
      await _client.post('/sync/tareas/', {
        'tareas': [payload],
      });
      _outbox.markSynced(taskId);
      return tarea;
    } catch (_) {
      _outbox.enqueue(
        OutboxItem(
          id: taskId,
          tipo: 'tarea',
          payload: payload,
          createdAt: now,
        ),
      );
      return tarea.copyWith(syncStatus: 'pending');
    }
  }
}
