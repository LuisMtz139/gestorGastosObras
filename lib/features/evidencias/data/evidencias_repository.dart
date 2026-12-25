import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/offline_cache.dart';
import '../../../sync/outbox_queue.dart';
import '../models/evidencia_model.dart';

class EvidenciasRepository {
  const EvidenciasRepository({
    this.apiClient = const ApiClient(),
    this._outbox,
  });

  final ApiClient apiClient;
  final OutboxQueue? _outbox;
  static const Uuid _uuid = Uuid();

  OutboxQueue get _queue => _outbox ?? OutboxQueue.instance;

  Future<List<EvidenciaModel>> obtenerEvidencias(
    String obraId, {
    String? entidadTipo,
  }) async {
    final query = (entidadTipo != null && entidadTipo.isNotEmpty)
        ? '?entidad_tipo=${Uri.encodeQueryComponent(entidadTipo)}'
        : '';
    final cacheKey = OfflineCache.keyEvidencias(obraId);
    try {
      final data = await apiClient.get('/obras/$obraId/evidencias/$query');
      final raw = (data['evidencias'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (entidadTipo == null || entidadTipo.isEmpty) {
        await OfflineCache.instance.saveJsonList(cacheKey, raw);
      }
      return raw.map(EvidenciaModel.fromJson).toList();
    } catch (_) {
      final cached = await OfflineCache.instance.readJsonList(cacheKey);
      if (cached != null) {
        final items = cached.map(EvidenciaModel.fromJson).toList();
        if (entidadTipo != null && entidadTipo.isNotEmpty) {
          return items
              .where((item) => item.entidadTipo == entidadTipo)
              .toList();
        }
        return items;
      }
      rethrow;
    }
  }

  /// Sube evidencias al servidor. Si falla la red, encola la operación en
  /// `OutboxQueue` (`tipo: 'evidencia'`) y lanza [ApiException] con detalle
  /// claro o devuelve lista vacía si fue encolado.
  Future<List<EvidenciaModel>> subirImagenes(
    String obraId,
    List<XFile> files, {
    String entidadTipo = 'obra',
    String? titulo,
    String? descripcion,
  }) async {
    final fields = <String, String>{
      'entidad_tipo': entidadTipo,
    };
    if (titulo != null && titulo.trim().isNotEmpty) {
      fields['titulo'] = titulo.trim();
    }
    if (descripcion != null && descripcion.trim().isNotEmpty) {
      fields['descripcion'] = descripcion.trim();
    }

    final multipartFiles = <http.MultipartFile>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      multipartFiles.add(
        http.MultipartFile.fromBytes(
          'imagenes',
          bytes,
          filename: file.name,
        ),
      );
    }

    try {
      final data = await apiClient.postMultipart(
        '/obras/$obraId/evidencias/',
        fields: fields,
        files: multipartFiles,
      );
      final raw = data['evidencias'] as List<dynamic>? ?? const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(EvidenciaModel.fromJson)
          .toList();
    } on ApiException {
      rethrow;
    } catch (_) {
      final paths =
          files.map((f) => f.path).where((p) => p.isNotEmpty).toList();
      if (paths.isNotEmpty) {
        _queue.enqueue(
          OutboxItem(
            id: _uuid.v4(),
            tipo: 'evidencia',
            payload: {
              'obra_id': obraId,
              'entidad_tipo': entidadTipo,
              if (titulo != null && titulo.trim().isNotEmpty)
                'titulo': titulo.trim(),
              if (descripcion != null && descripcion.trim().isNotEmpty)
                'descripcion': descripcion.trim(),
              'paths': paths,
            },
            createdAt: DateTime.now().toUtc(),
          ),
        );
      }
      return const [];
    }
  }

  Future<EvidenciaModel> actualizarEvidencia(
    String evidenciaId, {
    String? titulo,
    String? descripcion,
    String? entidadTipo,
  }) async {
    final data = await apiClient.patch('/evidencias/$evidenciaId/', {
      'titulo': titulo?.trim(),
      'descripcion': descripcion?.trim(),
      if (entidadTipo != null && entidadTipo.isNotEmpty)
        'entidad_tipo': entidadTipo,
    });
    final map = data['evidencia'] as Map<String, dynamic>? ?? const {};
    return EvidenciaModel.fromJson(map);
  }

  Future<void> eliminarEvidencia(String evidenciaId) async {
    await apiClient.delete('/evidencias/$evidenciaId/');
  }
}
