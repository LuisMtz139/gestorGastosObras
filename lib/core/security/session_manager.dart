import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/models/usuario_model.dart';

/// Gestión de sesión persistente en el dispositivo usando SharedPreferences.
class SessionManager {
  SessionManager._();
  static final SessionManager instance = SessionManager._();

  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user_json';

  String? token;
  UsuarioModel? usuario;

  bool get isAuthenticated => token != null && token!.isNotEmpty;

  /// Carga la sesión guardada al iniciar la aplicación.
  Future<void> hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_tokenKey);
      final savedUserJson = prefs.getString(_userKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        token = savedToken;
        if (savedUserJson != null && savedUserJson.isNotEmpty) {
          final decoded = jsonDecode(savedUserJson);
          if (decoded is Map<String, dynamic>) {
            usuario = UsuarioModel.fromJson(decoded);
          }
        }
      }
    } catch (_) {
      // Si el almacenamiento local falla o está corrupto, arrancamos sin sesión.
      token = null;
      usuario = null;
    }
  }

  /// Guarda la sesión en memoria y de forma persistente.
  Future<void> setSession({
    required String token,
    required UsuarioModel usuario,
  }) async {
    this.token = token;
    this.usuario = usuario;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, jsonEncode(usuario.toJson()));
    } catch (_) {
      // Mantener sesión en memoria aunque falle la escritura en disco.
    }
  }

  /// Cierra la sesión en memoria y elimina los datos guardados.
  Future<void> clear() async {
    token = null;
    usuario = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
    } catch (_) {
      // Silencioso al cerrar sesión.
    }
  }
}
