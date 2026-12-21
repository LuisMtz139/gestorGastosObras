import '../../../core/network/api_client.dart';

/// Cliente de endpoints de autenticación contra el backend Django.
class AuthApi {
  const AuthApi({ApiClient? client}) : _client = client ?? const ApiClient();

  final ApiClient _client;

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) {
    return _client.post(
      '/auth/login/',
      {
        'email': email,
        'password': password,
      },
      auth: false,
    );
  }
}
