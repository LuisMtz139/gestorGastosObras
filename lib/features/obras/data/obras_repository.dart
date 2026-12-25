import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/offline_cache.dart';
import '../../../sync/outbox_queue.dart';
import '../models/obra_model.dart';

class ObrasRepository {
  const ObrasRepository({ApiClient? client, this._outbox})
      : _client = client ?? const ApiClient();

  final ApiClient _client;
  final OutboxQueue? _outbox;
  static const Uuid _uuid = Uuid();

  OutboxQueue get _queue => _outbox ?? OutboxQueue.instance;
  OfflineCache get _cache => OfflineCache.instance;

  Future<List<ObraModel>> obtenerObras() async {
    try {
      final data = await _client.get('/obras/');
      final list = (data['obras'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      await _cache.saveJsonList(OfflineCache.keyObras, list);
      return list.map(ObraModel.fromJson).toList();
    } catch (_) {
      final cached = await _cache.readJsonList(OfflineCache.keyObras);
      if (cached != null) {
        return cached.map(ObraModel.fromJson).toList();
      }
      rethrow;
    }
  }

  Future<List<CategoriaGastoModel>> obtenerCategorias() async {
    try {
      final data = await _client.get('/categorias/');
      final list = (data['categorias'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      await _cache.saveJsonList(OfflineCache.keyCategorias, list);
      return list.map(CategoriaGastoModel.fromJson).toList();
    } catch (_) {
      final cached = await _cache.readJsonList(OfflineCache.keyCategorias);
      if (cached != null) {
        return cached.map(CategoriaGastoModel.fromJson).toList();
      }
      rethrow;
    }
  }

  Future<List<GastoModel>> obtenerGastos(String obraId) async {
    final key = OfflineCache.keyGastos(obraId);
    try {
      final data = await _client.get('/obras/$obraId/gastos/');
      final list = (data['gastos'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      await _cache.saveJsonList(key, list);
      return list.map(GastoModel.fromJson).toList();
    } catch (_) {
      final cached = await _cache.readJsonList(key);
      if (cached != null) {
        return cached.map(GastoModel.fromJson).toList();
      }
      rethrow;
    }
  }

  Future<ObraResumenModel> obtenerResumen(String obraId) async {
    final key = OfflineCache.keyResumen(obraId);
    try {
      final data = await _client.get('/obras/$obraId/resumen/');
      await _cache.saveJsonMap(key, data);
      return ObraResumenModel.fromJson(data);
    } catch (_) {
      final cached = await _cache.readJsonMap(key);
      if (cached != null) {
        return ObraResumenModel.fromJson(cached);
      }
      rethrow;
    }
  }

  /// Registra o actualiza un gasto vía `/sync/gastos/`. Retorna `true` si se sincronizó
  /// inmediatamente o `false` si se encoló offline en `OutboxQueue`.
  Future<bool> registrarGasto({
    String? id,
    required String obraId,
    required int categoriaId,
    required String concepto,
    required double monto,
    String? proveedor,
    String? fechaGasto,
    String metodoPago = 'efectivo',
  }) async {
    final now = DateTime.now();
    final fecha = (fechaGasto != null && fechaGasto.trim().isNotEmpty)
        ? fechaGasto.trim()
        : '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final gastoId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final payload = <String, dynamic>{
      'id': gastoId,
      'obra_id': obraId,
      'categoria_id': categoriaId,
      'concepto': concepto.trim(),
      'proveedor':
          proveedor?.trim().isEmpty == true ? null : proveedor?.trim(),
      'monto': monto,
      'fecha_gasto': fecha,
      'metodo_pago': metodoPago,
      'actualizado_en': now.toUtc().toIso8601String(),
    };

    try {
      await _client.post('/sync/gastos/', {
        'gastos': [payload],
      });
      _queue.markSynced(gastoId);
      return true;
    } catch (_) {
      _queue.enqueue(
        OutboxItem(
          id: gastoId,
          tipo: 'gasto',
          payload: payload,
          createdAt: now.toUtc(),
        ),
      );
      return false;
    }
  }

  Future<ObraModel> crearObra({
    required String nombre,
    required String codigoObra,
    String? cliente,
    String? clienteId,
    String? direccion,
    double presupuestoAsignado = 0,
    required String fechaInicio,
    String? fechaFinEstimada,
    String estatus = 'planificacion',
  }) async {
    final cleanCliente =
        cliente?.trim().isEmpty == true ? null : cliente?.trim();
    final cleanClienteId =
        clienteId?.trim().isEmpty == true ? null : clienteId?.trim();
    final cleanDireccion =
        direccion?.trim().isEmpty == true ? null : direccion?.trim();
    final cleanFin =
        fechaFinEstimada?.trim().isEmpty == true ? null : fechaFinEstimada?.trim();

    final data = await _client.post('/obras/', {
      'nombre': nombre.trim(),
      'codigo_obra': codigoObra.trim(),
      'cliente': cleanCliente,
      'cliente_id': cleanClienteId,
      'direccion': cleanDireccion,
      'presupuesto_asignado': presupuestoAsignado,
      'fecha_inicio': fechaInicio,
      'fecha_fin_estimada': cleanFin,
      'estatus': estatus,
    });
    final obraMap = data['obra'] as Map<String, dynamic>? ?? const {};
    return ObraModel.fromJson(obraMap);
  }

  Future<ObraModel> actualizarEstatusObra(String obraId, String estatus) async {
    final data = await _client.patch('/obras/$obraId/estatus/', {
      'estatus': estatus,
    });
    final obraMap = data['obra'] as Map<String, dynamic>? ?? const {};
    return ObraModel.fromJson(obraMap);
  }

  Future<void> eliminarObra(String obraId) async {
    await _client.delete('/obras/$obraId/');
  }

  Future<void> actualizarEstatusGasto(String gastoId, String estatus) async {
    await _client.patch('/gastos/$gastoId/estatus/', {
      'estatus_aprobacion': estatus,
    });
  }

  Future<void> eliminarGasto(String gastoId) async {
    await _client.delete('/gastos/$gastoId/');
  }
}
