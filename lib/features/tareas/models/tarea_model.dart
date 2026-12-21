class TareaModel {
  const TareaModel({
    required this.id,
    required this.obraId,
    required this.titulo,
    this.descripcion,
    required this.prioridad,
    required this.estatus,
    required this.porcentajeAvance,
    this.fechaLimite,
    this.actualizadoEn,
    this.syncStatus = 'synced',
  });

  final String id;
  final String obraId;
  final String titulo;
  final String? descripcion;
  final String prioridad;
  final String estatus;
  final int porcentajeAvance;
  final String? fechaLimite;
  final String? actualizadoEn;
  final String syncStatus;

  factory TareaModel.fromJson(Map<String, dynamic> json) {
    return TareaModel(
      id: json['id']?.toString() ?? '',
      obraId: json['obra_id']?.toString() ?? '',
      titulo: json['titulo']?.toString() ?? '',
      descripcion: json['descripcion']?.toString(),
      prioridad: json['prioridad']?.toString() ?? 'media',
      estatus: json['estatus']?.toString() ?? 'pendiente',
      porcentajeAvance: _toInt(json['porcentaje_avance']).clamp(0, 100),
      fechaLimite: json['fecha_limite']?.toString(),
      actualizadoEn: json['actualizado_en']?.toString(),
      syncStatus: json['sync_status']?.toString() ?? 'synced',
    );
  }

  Map<String, dynamic> toSyncJson() {
    return {
      'id': id,
      'obra_id': obraId,
      'titulo': titulo,
      'descripcion': descripcion,
      'prioridad': prioridad,
      'estatus': estatus,
      'porcentaje_avance': porcentajeAvance.clamp(0, 100),
      'fecha_limite': fechaLimite,
      'actualizado_en':
          actualizadoEn ?? DateTime.now().toUtc().toIso8601String(),
    };
  }

  TareaModel copyWith({
    String? id,
    String? obraId,
    String? titulo,
    String? descripcion,
    String? prioridad,
    String? estatus,
    int? porcentajeAvance,
    String? fechaLimite,
    String? actualizadoEn,
    String? syncStatus,
  }) {
    return TareaModel(
      id: id ?? this.id,
      obraId: obraId ?? this.obraId,
      titulo: titulo ?? this.titulo,
      descripcion: descripcion ?? this.descripcion,
      prioridad: prioridad ?? this.prioridad,
      estatus: estatus ?? this.estatus,
      porcentajeAvance: porcentajeAvance ?? this.porcentajeAvance,
      fechaLimite: fechaLimite ?? this.fechaLimite,
      actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.round();
    final asDouble = double.tryParse(value.toString());
    return asDouble?.round() ?? 0;
  }
}
