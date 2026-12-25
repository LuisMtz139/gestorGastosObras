import '../../../core/security/session_manager.dart';
import '../models/usuario_model.dart';
import 'auth_api.dart';

/// Repositorio de autenticación (online + preparación de sesión offline).
class AuthRepository {
  const AuthRepository({AuthApi? api}) : _api = api ?? const AuthApi();

  final AuthApi _api;

  Future<UsuarioModel> login({
    required String email,
    required String password,
  }) async {
    final response = await _api.login(email: email, password: password);
    final userMap = response['user'] as Map<String, dynamic>? ?? const {};
    final token = response['token']?.toString() ?? '';
    final usuario = UsuarioModel.fromJson(userMap);

    if (token.isNotEmpty) {
      await SessionManager.instance.setSession(token: token, usuario: usuario);
    }
    return usuario;
  }

  Future<void> logout() async {
    await SessionManager.instance.clear();
  }
}
