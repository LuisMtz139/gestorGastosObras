import 'package:flutter/foundation.dart';

import '../../data/auth_repository.dart';
import '../../models/usuario_model.dart';

/// Controlador ligero de estado para la pantalla de login.
/// Preparado para migrar a Riverpod / Bloc sin romper la UI.
class AuthController extends ChangeNotifier {
  AuthController({AuthRepository? repository})
      : _repository = repository ?? const AuthRepository();

  final AuthRepository _repository;

  bool _isLoading = false;
  String? _errorMessage;
  UsuarioModel? _usuario;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UsuarioModel? get usuario => _usuario;

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    final trimmed = email.trim();
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    final isValidEmail = trimmed.contains('@');
    final isValidPhone = digits.length >= 8;
    if (trimmed.isEmpty || (!isValidEmail && !isValidPhone)) {
      _errorMessage = 'Ingresa un correo electrónico o número de celular válido.';
      notifyListeners();
      return false;
    }
    if (password.isEmpty) {
      _errorMessage = 'Ingresa tu contraseña.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _usuario = await _repository.login(
        email: trimmed,
        password: password,
      );
      return true;
    } catch (_) {
      _errorMessage = 'No se pudo iniciar sesión. Verifica tus credenciales.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }
}
