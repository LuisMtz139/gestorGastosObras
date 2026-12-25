class EvidenciaModel {
  const EvidenciaModel({
    required this.id,
    required this.obraId,
    required this.entidadTipo,
    this.entidadId,
    this.titulo,
    this.descripcion,
    required this.url,
    required this.tipoMime,
    required this.tamanoBytes,
    required this.version,
    required this.creadoEn,
  });

  final String id;
  final String obraId;
  final String entidadTipo;
  final String? entidadId;
  final String? titulo;
  final String? descripcion;
  final String url;
  final String tipoMime;
  final int tamanoBytes;
  final int version;
  final String creadoEn;

  bool get isImage =>
      tipoMime.toLowerCase().startsWith('image/') ||
      RegExp(r'\.(png|jpe?g|gif|webp|bmp|heic)$', caseSensitive: false)
          .hasMatch(url);

  String get tamanoFormateado {
    if (tamanoBytes <= 0) return '0 B';
    if (tamanoBytes < 1024) return '$tamanoBytes B';
    final kb = tamanoBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }

  String get entidadLabel {
    switch (entidadTipo) {
      case 'gasto':
        return 'Gasto';
      case 'tarea':
        return 'Tarea';
      default:
        return 'Obra';
    }
  }

  factory EvidenciaModel.fromJson(Map<String, dynamic> json) {
    return EvidenciaModel(
      id: json['id']?.toString() ?? '',
      obraId: json['obra_id']?.toString() ?? '',
      entidadTipo: json['entidad_tipo']?.toString() ?? 'obra',
      entidadId: json['entidad_id']?.toString(),
      titulo: json['titulo']?.toString(),
      descripcion: json['descripcion']?.toString(),
      url: json['url']?.toString() ?? '',
      tipoMime: json['tipo_mime']?.toString() ?? 'image/jpeg',
      tamanoBytes: _toInt(json['tamano_bytes']),
      version: _toInt(json['version'], fallback: 1),
      creadoEn: json['creado_en']?.toString() ?? '',
    );
  }

  EvidenciaModel copyWith({
    String? id,
    String? obraId,
    String? entidadTipo,
    String? entidadId,
    String? titulo,
    String? descripcion,
    String? url,
    String? tipoMime,
    int? tamanoBytes,
    int? version,
    String? creadoEn,
  }) {
    return EvidenciaModel(
      id: id ?? this.id,
      obraId: obraId ?? this.obraId,
      entidadTipo: entidadTipo ?? this.entidadTipo,
      entidadId: entidadId ?? this.entidadId,
      titulo: titulo ?? this.titulo,
      descripcion: descripcion ?? this.descripcion,
      url: url ?? this.url,
      tipoMime: tipoMime ?? this.tipoMime,
      tamanoBytes: tamanoBytes ?? this.tamanoBytes,
      version: version ?? this.version,
      creadoEn: creadoEn ?? this.creadoEn,
    );
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value.toString()) ?? fallback;
  }
}
