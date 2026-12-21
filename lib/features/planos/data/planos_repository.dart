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
}
