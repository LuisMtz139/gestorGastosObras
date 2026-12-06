/// Cliente de endpoints de autenticación contra el backend Django.
class AuthApi {
  const AuthApi();

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    // TODO: Conectar con Dio al endpoint JWT de Django.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return {
      'user': {
        'id': 'local-preview',
        'email': email,
        'nombre': 'Usuario',
      },
    };
  }
}
