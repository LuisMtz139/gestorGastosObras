class ClienteModel {
  const ClienteModel({
    required this.id,
    required this.nombre,
    this.empresa,
    this.telefono,
    this.email,
    this.direccion,
    this.notas,
    this.totalObras = 0,
    this.presupuestoTotal = 0,
  });

  final String id;
  final String nombre;
  final String? empresa;
  final String? telefono;
  final String? email;
  final String? direccion;
  final String? notas;
  final int totalObras;
  final double presupuestoTotal;

  String get initials {
    final parts = nombre.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'C';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  factory ClienteModel.fromJson(Map<String, dynamic> json) {
    return ClienteModel(
      id: json['id']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      empresa: json['empresa']?.toString(),
      telefono: json['telefono']?.toString(),
      email: json['email']?.toString(),
      direccion: json['direccion']?.toString(),
      notas: json['notas']?.toString(),
      totalObras: _toInt(json['total_obras']),
      presupuestoTotal: _toDouble(json['presupuesto_total']),
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value.toString()) ?? 0;
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }
}
