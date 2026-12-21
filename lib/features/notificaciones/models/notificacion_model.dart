class NotificacionModel {
  const NotificacionModel({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    required this.leida,
    this.obraId,
    required this.creadoEn,
  });

  final String id;

  /// Tipos esperados: `'gasto_nuevo'`, `'evidencia_subida'`,
  /// `'tarea_actualizada'`, `'colaborador_asignado'`.
  final String tipo;
  final String titulo;
  final String mensaje;
  final bool leida;
  final String? obraId;
  final String creadoEn;

  NotificacionModel copyWith({
    String? id,
    String? tipo,
    String? titulo,
    String? mensaje,
    bool? leida,
    String? obraId,
    String? creadoEn,
  }) {
    return NotificacionModel(
      id: id ?? this.id,
      tipo: tipo ?? this.tipo,
      titulo: titulo ?? this.titulo,
      mensaje: mensaje ?? this.mensaje,
      leida: leida ?? this.leida,
      obraId: obraId ?? this.obraId,
      creadoEn: creadoEn ?? this.creadoEn,
    );
  }

  factory NotificacionModel.fromJson(Map<String, dynamic> json) {
    return NotificacionModel(
      id: json['id']?.toString() ?? '',
      tipo: json['tipo']?.toString() ?? 'general',
      titulo: json['titulo']?.toString() ?? '',
      mensaje: (json['mensaje'] ?? json['cuerpo'] ?? '').toString(),
      leida: json['leida'] == true,
      obraId: json['obra_id']?.toString(),
      creadoEn: json['creado_en']?.toString() ?? '',
    );
  }
}
