import '../../../core/network/api_client.dart';
import '../models/notificacion_model.dart';

class NotificacionesRepository {
  const NotificacionesRepository({this.apiClient = const ApiClient()});

  final ApiClient apiClient;

  Future<List<NotificacionModel>> obtenerNotificaciones() async {
    final data = await apiClient.get('/notificaciones/');
    final raw = data['notificaciones'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(NotificacionModel.fromJson)
        .toList();
  }

  Future<void> marcarLeida(String id) async {
    await apiClient.patch('/notificaciones/$id/leer/', const {});
  }

  Future<void> marcarTodasLeidas() async {
    await apiClient.post('/notificaciones/leer-todas/', const {});
  }
}
