import '../../features/auth/models/usuario_model.dart';

/// Sesión en memoria (se respaldará con flutter_secure_storage en la siguiente iteración).
class SessionManager {
  SessionManager._();
  static final SessionManager instance = SessionManager._();

  String? token;
  UsuarioModel? usuario;

  bool get isAuthenticated => token != null && token!.isNotEmpty;

  void setSession({required String token, required UsuarioModel usuario}) {
    this.token = token;
    this.usuario = usuario;
  }

  void clear() {
    token = null;
    usuario = null;
  }
}
