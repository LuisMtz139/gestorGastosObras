import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import '../core/network/api_client.dart';
import 'outbox_queue.dart';

/// Resultado resumido de un ciclo de sincronización Push/Pull.
class SyncResult {
  const SyncResult({
    this.gastosEnviados = 0,
    this.tareasEnviadas = 0,
    this.evidenciasEnviadas = 0,
    this.fallidos = 0,
    this.serverTime,
    this.gastosActualizados = const [],
    this.tareasActualizadas = const [],
  });

  final int gastosEnviados;
  final int tareasEnviadas;
  final int evidenciasEnviadas;
  final int fallidos;
  final String? serverTime;
  final List<Map<String, dynamic>> gastosActualizados;
  final List<Map<String, dynamic>> tareasActualizadas;
}

/// Orquestador Push/Pull al detectar conexión (Outbox Pattern).
class SyncManager {
  SyncManager({ApiClient? client, OutboxQueue? outbox})
      : _client = client ?? const ApiClient(),
        _outbox = outbox ?? OutboxQueue.instance;

  static final SyncManager instance = SyncManager();

  final ApiClient _client;
  final OutboxQueue _outbox;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isFlushing = false;

  /// Escucha cambios de conectividad y sincroniza automáticamente al volver la red.
  void startAutoSync() {
    if (_connectivitySub != null) return;
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final hasConnection =
          results.isNotEmpty && !results.contains(ConnectivityResult.none);
      if (hasConnection && _outbox.isNotEmpty) {
        unawaited(flush());
      }
    });
  }

  /// Detiene la escucha automática de conectividad.
  void stopAutoSync() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  /// Envía todos los gastos, tareas y evidencias pendientes en `OutboxQueue`.
  Future<SyncResult> flush() async {
    if (_isFlushing) return const SyncResult();
    _isFlushing = true;

    try {
      final pending = _outbox.pendingItems;
      final gastos = pending.where((item) => item.tipo == 'gasto').toList();
      final tareas = pending.where((item) => item.tipo == 'tarea').toList();
      final evidencias =
          pending.where((item) => item.tipo == 'evidencia').toList();

      var gastosEnviados = 0;
      var tareasEnviadas = 0;
      var evidenciasEnviadas = 0;
      var fallidos = 0;

      if (gastos.isNotEmpty) {
        try {
          await _client.post('/sync/gastos/', {
            'gastos': gastos.map((item) => item.payload).toList(),
          });
          for (final item in gastos) {
            _outbox.markSynced(item.id);
          }
          gastosEnviados = gastos.length;
        } catch (_) {
          for (final item in gastos) {
            _outbox.markFailed(item.id);
          }
          fallidos += gastos.length;
        }
      }

      if (tareas.isNotEmpty) {
        try {
          await _client.post('/sync/tareas/', {
            'tareas': tareas.map((item) => item.payload).toList(),
          });
          for (final item in tareas) {
            _outbox.markSynced(item.id);
          }
          tareasEnviadas = tareas.length;
        } catch (_) {
          for (final item in tareas) {
            _outbox.markFailed(item.id);
          }
          fallidos += tareas.length;
        }
      }

      for (final item in evidencias) {
        final obraId = item.payload['obra_id']?.toString() ?? '';
        final entidadTipo = item.payload['entidad_tipo']?.toString() ?? 'obra';
        final titulo = item.payload['titulo']?.toString();
        final descripcion = item.payload['descripcion']?.toString();
        final pathsRaw = item.payload['paths'] as List<dynamic>? ?? const [];
        final paths = pathsRaw.map((e) => e.toString()).toList();

        if (obraId.isEmpty || paths.isEmpty) {
          _outbox.markSynced(item.id);
          continue;
        }

        try {
          final files = <http.MultipartFile>[];
          for (final path in paths) {
            final file = File(path);
            if (!await file.exists()) continue;
            final bytes = await file.readAsBytes();
            final name = path.split(RegExp(r'[/\\]')).last;
            files.add(
              http.MultipartFile.fromBytes(
                'imagenes',
                bytes,
                filename: name.isEmpty ? 'evidencia.jpg' : name,
              ),
            );
          }

          if (files.isEmpty) {
            _outbox.markSynced(item.id);
            continue;
          }

          final fields = <String, String>{
            'entidad_tipo': entidadTipo,
          };
          if (titulo != null && titulo.trim().isNotEmpty) {
            fields['titulo'] = titulo.trim();
          }
          if (descripcion != null && descripcion.trim().isNotEmpty) {
            fields['descripcion'] = descripcion.trim();
          }

          await _client.postMultipart(
            '/obras/$obraId/evidencias/',
            fields: fields,
            files: files,
          );
          _outbox.markSynced(item.id);
          evidenciasEnviadas += 1;
        } catch (_) {
          _outbox.markFailed(item.id);
          fallidos += 1;
        }
      }

      return SyncResult(
        gastosEnviados: gastosEnviados,
        tareasEnviadas: tareasEnviadas,
        evidenciasEnviadas: evidenciasEnviadas,
        fallidos: fallidos,
      );
    } finally {
      _isFlushing = false;
    }
  }

  /// Descarga cambios incrementales (deltas) desde el servidor para una obra.
  Future<Map<String, dynamic>> pull({
    required String obraId,
    String? since,
  }) async {
    final query = <String, String>{'obra_id': obraId};
    if (since != null && since.isNotEmpty) {
      query['since'] = since;
    }
    final qs = Uri(queryParameters: query).query;
    return _client.get('/sync/pull/?$qs');
  }

  /// Ejecuta primero push del outbox y después pull de deltas.
  Future<SyncResult> syncAll({
    required String obraId,
    String? since,
  }) async {
    final pushResult = await flush();
    final pullData = await pull(obraId: obraId, since: since);

    final gastosRaw = pullData['gastos'] as List<dynamic>? ?? const [];
    final tareasRaw = pullData['tareas'] as List<dynamic>? ?? const [];

    return SyncResult(
      gastosEnviados: pushResult.gastosEnviados,
      tareasEnviadas: pushResult.tareasEnviadas,
      evidenciasEnviadas: pushResult.evidenciasEnviadas,
      fallidos: pushResult.fallidos,
      serverTime: pullData['server_time']?.toString(),
      gastosActualizados:
          gastosRaw.whereType<Map<String, dynamic>>().toList(),
      tareasActualizadas:
          tareasRaw.whereType<Map<String, dynamic>>().toList(),
    );
  }
}
