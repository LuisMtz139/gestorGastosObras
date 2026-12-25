import '../../../core/network/api_client.dart';
import '../models/cliente_model.dart';

class ClientesRepository {
  const ClientesRepository({ApiClient? client})
      : _client = client ?? const ApiClient();

  final ApiClient _client;

  Future<List<ClienteModel>> obtenerClientes() async {
    final data = await _client.get('/clientes/');
    final raw = data['clientes'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ClienteModel.fromJson)
        .toList();
  }

  Future<ClienteModel> crearCliente({
    required String nombre,
    String? empresa,
    String? telefono,
    String? email,
    String? direccion,
    String? notas,
  }) async {
    final data = await _client.post('/clientes/', {
      'nombre': nombre.trim(),
      'empresa': _emptyToNull(empresa),
      'telefono': _emptyToNull(telefono),
      'email': _emptyToNull(email),
      'direccion': _emptyToNull(direccion),
      'notas': _emptyToNull(notas),
    });
    final map = data['cliente'] as Map<String, dynamic>? ?? const {};
    return ClienteModel.fromJson(map);
  }

  Future<ClienteModel> actualizarCliente({
    required String id,
    required String nombre,
    String? empresa,
    String? telefono,
    String? email,
    String? direccion,
    String? notas,
  }) async {
    final data = await _client.patch('/clientes/$id/', {
      'nombre': nombre.trim(),
      'empresa': _emptyToNull(empresa),
      'telefono': _emptyToNull(telefono),
      'email': _emptyToNull(email),
      'direccion': _emptyToNull(direccion),
      'notas': _emptyToNull(notas),
    });
    final map = data['cliente'] as Map<String, dynamic>? ?? const {};
    return ClienteModel.fromJson(map);
  }

  Future<void> eliminarCliente(String id) async {
    await _client.delete('/clientes/$id/');
  }

  String? _emptyToNull(String? raw) {
    final t = raw?.trim() ?? '';
    return t.isEmpty ? null : t;
  }
}
