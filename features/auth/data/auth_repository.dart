import '../models/usuario_model.dart';
import 'auth_api.dart';

/// Repositorio de autenticación (online + caché de sesión offline).
class AuthRepository {
  const AuthRepository({AuthApi? api}) : _api = api ?? const AuthApi();

  final AuthApi _api;

  Future<UsuarioModel> login({
    required String email,
    required String password,
  }) async {
    final response = await _api.login(email: email, password: password);
    final userMap = response['user'] as Map<String, dynamic>? ?? const {};
    return UsuarioModel.fromJson(userMap);
  }
}
