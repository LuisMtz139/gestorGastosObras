class UsuarioModel {
  const UsuarioModel({
    required this.id,
    required this.email,
    required this.nombre,
    this.rol,
  });

  final String id;
  final String email;
  final String nombre;
  final String? rol;

  factory UsuarioModel.fromJson(Map<String, dynamic> json) {
    return UsuarioModel(
      id: json['id']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      nombre: json['nombre'] as String? ?? '',
      rol: json['rol'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'nombre': nombre,
      'rol': rol,
    };
  }
}
