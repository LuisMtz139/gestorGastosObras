class PlanoModel {
  const PlanoModel({
    required this.id,
    required this.obraId,
    required this.titulo,
    required this.codigoPlano,
    required this.especialidad,
    required this.version,
    required this.url,
    required this.tipoMime,
    required this.tamanoBytes,
    this.notasCambios,
    required this.activo,
    required this.creadoEn,
  });

  final String id;
  final String obraId;
  final String titulo;
  final String codigoPlano;
  final String especialidad;
  final String version;
  final String url;
  final String tipoMime;
  final int tamanoBytes;
  final String? notasCambios;
  final bool activo;
  final String creadoEn;

  bool get isImage =>
      tipoMime.toLowerCase().startsWith('image/') ||
      RegExp(r'\.(png|jpe?g|gif|webp|bmp)$', caseSensitive: false)
          .hasMatch(url);

  String get tamanoFormateado {
    if (tamanoBytes <= 0) return '0 B';
    if (tamanoBytes < 1024) return '$tamanoBytes B';
    final kb = tamanoBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }

  String get especialidadLabel {
    switch (especialidad.toLowerCase()) {
      case 'arquitectonico':
      case 'arquitectónico':
        return 'Arquitectónico';
      case 'estructural':
        return 'Estructural';
      case 'hidrosanitario':
        return 'Hidrosanitario';
      case 'electrico':
      case 'eléctrico':
        return 'Eléctrico';
      default:
        return especialidad.isEmpty
            ? 'General'
            : '${especialidad[0].toUpperCase()}${especialidad.substring(1)}';
    }
  }

  factory PlanoModel.fromJson(Map<String, dynamic> json) {
    final versionRaw = json['version']?.toString().trim() ?? '1.0';
    return PlanoModel(
      id: json['id']?.toString() ?? '',
      obraId: json['obra_id']?.toString() ?? '',
      titulo: json['titulo']?.toString() ?? '',
      codigoPlano: json['codigo_plano']?.toString() ?? '',
      especialidad: json['especialidad']?.toString() ?? 'general',
      version: versionRaw.isEmpty ? '1.0' : versionRaw,
      url: json['url']?.toString() ?? '',
      tipoMime: json['tipo_mime']?.toString() ?? 'application/pdf',
      tamanoBytes: _toInt(json['tamano_bytes']),
      notasCambios: json['notas_cambios']?.toString(),
      activo: json['activo'] is bool ? json['activo'] as bool : true,
      creadoEn: json['creado_en']?.toString() ?? '',
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value.toString()) ?? 0;
  }
}
