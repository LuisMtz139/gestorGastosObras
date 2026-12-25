import '../../../core/network/api_client.dart';
import '../models/colaborador_model.dart';

class ColaboradoresRepository {
  const ColaboradoresRepository({this.apiClient = const ApiClient()});

  final ApiClient apiClient;

  Future<List<ColaboradorModel>> obtenerColaboradores(String obraId) async {
    final data = await apiClient.get('/obras/$obraId/colaboradores/');
    final raw = data['colaboradores'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ColaboradorModel.fromJson)
        .toList();
  }

  Future<List<ColaboradorModel>> obtenerTodosColaboradores() async {
    final data = await apiClient.get('/colaboradores/');
    final raw = data['colaboradores'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ColaboradorModel.fromJson)
        .toList();
  }

  Future<InvitacionResultado> invitarColaborador({
    required String obraId,
    required String nombre,
    required String correo,
    required String telefono,
    required String passwordTemporal,
    bool puedeRegistrarGastos = false,
    bool puedeSubirEvidencias = true,
    bool puedeVerPlanos = false,
    bool puedeVerReportes = false,
  }) async {
    final body = <String, dynamic>{
      'nombre': nombre.trim(),
      if (correo.trim().isNotEmpty) 'email': correo.trim(),
      'telefono': telefono.trim(),
      if (passwordTemporal.trim().isNotEmpty)
        'password_temporal': passwordTemporal,
      'puede_registrar_gastos': puedeRegistrarGastos,
      'puede_subir_imagenes': puedeSubirEvidencias,
      'puede_gestionar_planos': puedeVerPlanos,
      'puede_ver_reportes': puedeVerReportes,
    };

    final data = await apiClient.post(
      '/obras/$obraId/colaboradores/invitar/',
      body,
    );

    final colabJson = data['colaborador'] is Map
        ? Map<String, dynamic>.from(data['colaborador'] as Map)
        : data;
    final tempPassword =
        (data['password_temporal'] ?? data['temp_password'])?.toString();
    final usuarioCreado = data['usuario_creado'] == true ||
        (tempPassword != null && tempPassword.isNotEmpty);

    return InvitacionResultado(
      colaborador: ColaboradorModel.fromJson(colabJson),
      passwordTemporal: tempPassword,
      usuarioCreado: usuarioCreado,
    );
  }
}
