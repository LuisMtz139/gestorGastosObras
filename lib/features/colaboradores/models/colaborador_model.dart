class ColaboradorModel {
  const ColaboradorModel({
    required this.id,
    required this.nombre,
    required this.correo,
    this.telefono,
    this.rol,
    this.puedeRegistrarGastos = false,
    this.puedeSubirEvidencias = true,
    this.puedeVerPlanos = false,
    this.puedeVerReportes = false,
    this.activo = true,
    this.obrasActivas = 0,
  });

  final String id;
  final String nombre;
  final String correo;
  final String? telefono;
  final String? rol;
  final bool puedeRegistrarGastos;
  final bool puedeSubirEvidencias;
  final bool puedeVerPlanos;
  final bool puedeVerReportes;
  final bool activo;
  final int obrasActivas;

  String get iniciales {
    final parts = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory ColaboradorModel.fromJson(Map<String, dynamic> json) {
    final usuario = json['usuario'] is Map
        ? Map<String, dynamic>.from(json['usuario'] as Map)
        : null;
    final permisos = json['permisos'] is Map
        ? Map<String, dynamic>.from(json['permisos'] as Map)
        : null;

    return ColaboradorModel(
      id: (json['id'] ?? usuario?['id'] ?? '').toString(),
      nombre: (json['nombre'] ?? usuario?['nombre'] ?? '').toString(),
      correo: (json['correo'] ?? usuario?['correo'] ?? json['email'] ?? '')
          .toString(),
      telefono: (json['telefono'] ?? usuario?['telefono'])?.toString(),
      rol: (json['rol'] ?? usuario?['rol'])?.toString(),
      puedeRegistrarGastos: _toBool(
        json['puede_registrar_gastos'] ??
            permisos?['gastos'] ??
            permisos?['puede_registrar_gastos'],
        defaultValue: true,
      ),
      puedeSubirEvidencias: _toBool(
        json['puede_subir_imagenes'] ??
            json['puede_subir_evidencias'] ??
            permisos?['evidencias'] ??
            permisos?['puede_subir_imagenes'] ??
            permisos?['puede_subir_evidencias'],
        defaultValue: true,
      ),
      puedeVerPlanos: _toBool(
        json['puede_gestionar_planos'] ??
            json['puede_ver_planos'] ??
            permisos?['planos'] ??
            permisos?['puede_gestionar_planos'] ??
            permisos?['puede_ver_planos'],
        defaultValue: false,
      ),
      puedeVerReportes: _toBool(
        json['puede_ver_reportes'] ?? permisos?['puede_ver_reportes'],
        defaultValue: false,
      ),
      activo: _toBool(json['activo'], defaultValue: true),
      obrasActivas: _toInt(json['obras_activas']),
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value.toString()) ?? 0;
  }

  static bool _toBool(dynamic value, {required bool defaultValue}) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    final str = value.toString().toLowerCase();
    if (str == 'true' || str == '1') return true;
    if (str == 'false' || str == '0') return false;
    return defaultValue;
  }
}

class InvitacionResultado {
  const InvitacionResultado({
    required this.colaborador,
    this.passwordTemporal,
    this.usuarioCreado = false,
  });

  final ColaboradorModel colaborador;
  final String? passwordTemporal;
  final bool usuarioCreado;
}
