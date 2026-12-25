import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../../../core/storage/offline_cache.dart';
import '../models/plano_model.dart';

class PlanosRepository {
  const PlanosRepository({this.apiClient = const ApiClient()});

  final ApiClient apiClient;

  Future<List<PlanoModel>> obtenerPlanos(
    String obraId, {
    String? especialidad,
  }) async {
    final query = (especialidad != null && especialidad.isNotEmpty)
        ? '?especialidad=${Uri.encodeQueryComponent(especialidad)}'
        : '';
    final cacheKey = OfflineCache.keyPlanos(obraId);
    try {
      final data = await apiClient.get('/obras/$obraId/planos/$query');
      final raw = (data['planos'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (especialidad == null || especialidad.isEmpty) {
        await OfflineCache.instance.saveJsonList(cacheKey, raw);
      }
      return raw.map(PlanoModel.fromJson).toList();
    } catch (_) {
      final cached = await OfflineCache.instance.readJsonList(cacheKey);
      if (cached != null) {
        final items = cached.map(PlanoModel.fromJson).toList();
        if (especialidad != null && especialidad.isNotEmpty) {
          return items
              .where(
                (p) =>
                    p.especialidad.toLowerCase() == especialidad.toLowerCase(),
              )
              .toList();
        }
        return items;
      }
      rethrow;
    }
  }

  Future<PlanoModel> subirPlano({
    required String obraId,
    required File file,
    required String fileName,
    required String titulo,
    required String especialidad,
    String? codigoPlano,
    String version = 'v1.0',
    String? notasCambios,
  }) async {
    final bytes = await file.readAsBytes();
    final fields = <String, String>{
      'titulo': titulo.trim(),
      'especialidad': especialidad,
      'version': version.trim().isEmpty ? 'v1.0' : version.trim(),
      if (codigoPlano != null && codigoPlano.trim().isNotEmpty)
        'codigo_plano': codigoPlano.trim(),
      if (notasCambios != null && notasCambios.trim().isNotEmpty)
        'notas_cambios': notasCambios.trim(),
    };
    final data = await apiClient.postMultipart(
      '/obras/$obraId/planos/',
      fields: fields,
      files: [
        http.MultipartFile.fromBytes('archivo', bytes, filename: fileName),
      ],
    );
    final map = data['plano'] as Map<String, dynamic>? ?? const {};
    return PlanoModel.fromJson(map);
  }
}
