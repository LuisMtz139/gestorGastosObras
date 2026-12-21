class ObraModel {
  const ObraModel({
    required this.id,
    required this.nombre,
    required this.codigoObra,
    this.cliente,
    this.direccion,
    required this.presupuestoAsignado,
    required this.totalGastado,
    required this.totalGastos,
    required this.estatus,
    this.puedeVerGastos = true,
    this.puedeSubirImagenes = true,
    this.puedeVerPlanos = true,
    this.puedeVerReportes = true,
  });

  final String id;
  final String nombre;
  final String codigoObra;
  final String? cliente;
  final String? direccion;
  final double presupuestoAsignado;
  final double totalGastado;
  final int totalGastos;
  final String estatus;
  final bool puedeVerGastos;
  final bool puedeSubirImagenes;
  final bool puedeVerPlanos;
  final bool puedeVerReportes;

  double get porcentajeEjercido {
    if (presupuestoAsignado <= 0) return 0;
    return (totalGastado / presupuestoAsignado).clamp(0.0, 1.0);
  }

  double get disponible => (presupuestoAsignado - totalGastado);

  factory ObraModel.fromJson(Map<String, dynamic> json) {
    return ObraModel(
      id: json['id']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      codigoObra: json['codigo_obra']?.toString() ?? '',
      cliente: json['cliente']?.toString(),
      direccion: json['direccion']?.toString(),
      presupuestoAsignado: _toDouble(json['presupuesto_asignado']),
      totalGastado: _toDouble(json['total_gastado']),
      totalGastos: _toInt(json['total_gastos']),
      estatus: json['estatus']?.toString() ?? 'planificacion',
      puedeVerGastos: _toBool(json['puede_registrar_gastos'], defaultValue: true),
      puedeSubirImagenes: _toBool(json['puede_subir_imagenes'], defaultValue: true),
      puedeVerPlanos: _toBool(json['puede_gestionar_planos'], defaultValue: true),
      puedeVerReportes: _toBool(json['puede_ver_reportes'], defaultValue: true),
    );
  }

  static bool _toBool(dynamic value, {required bool defaultValue}) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    final str = value.toString().toLowerCase();
    if (str == 'true' || str == '1') return true;
    if (str == 'false' || str == '0') return false;
    return defaultValue;
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value.toString()) ?? 0;
  }
}

class CategoriaGastoModel {
  const CategoriaGastoModel({required this.id, required this.nombre});

  final int id;
  final String nombre;

  factory CategoriaGastoModel.fromJson(Map<String, dynamic> json) {
    return CategoriaGastoModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '1') ?? 1,
      nombre: json['nombre']?.toString() ?? '',
    );
  }
}

class GastoModel {
  const GastoModel({
    required this.id,
    required this.obraId,
    required this.categoriaId,
    required this.categoriaNombre,
    required this.concepto,
    this.proveedor,
    required this.monto,
    required this.fechaGasto,
    required this.metodoPago,
    required this.estatusAprobacion,
    required this.syncStatus,
  });

  final String id;
  final String obraId;
  final int categoriaId;
  final String categoriaNombre;
  final String concepto;
  final String? proveedor;
  final double monto;
  final String fechaGasto;
  final String metodoPago;
  final String estatusAprobacion;
  final String syncStatus;

  factory GastoModel.fromJson(Map<String, dynamic> json) {
    return GastoModel(
      id: json['id']?.toString() ?? '',
      obraId: json['obra_id']?.toString() ?? '',
      categoriaId: json['categoria_id'] is int
          ? json['categoria_id'] as int
          : int.tryParse(json['categoria_id']?.toString() ?? '1') ?? 1,
      categoriaNombre: json['categoria_nombre']?.toString() ?? 'General',
      concepto: json['concepto']?.toString() ?? '',
      proveedor: json['proveedor']?.toString(),
      monto: ObraModel._toDouble(json['monto']),
      fechaGasto: json['fecha_gasto']?.toString() ?? '',
      metodoPago: json['metodo_pago']?.toString() ?? 'efectivo',
      estatusAprobacion: json['estatus_aprobacion']?.toString() ?? 'pendiente',
      syncStatus: json['sync_status']?.toString() ?? 'synced',
    );
  }
}

class CategoriaResumenModel {
  const CategoriaResumenModel({
    required this.categoriaId,
    required this.categoriaNombre,
    required this.total,
    required this.cantidad,
  });

  final int categoriaId;
  final String categoriaNombre;
  final double total;
  final int cantidad;

  factory CategoriaResumenModel.fromJson(Map<String, dynamic> json) {
    return CategoriaResumenModel(
      categoriaId: ObraModel._toInt(json['categoria_id']),
      categoriaNombre: json['categoria_nombre']?.toString() ?? 'General',
      total: ObraModel._toDouble(json['total']),
      cantidad: ObraModel._toInt(json['cantidad']),
    );
  }
}

class TareasResumenModel {
  const TareasResumenModel({
    required this.total,
    required this.completadas,
    required this.enProceso,
    required this.pendientes,
    required this.bloqueadas,
    required this.avancePromedio,
  });

  final int total;
  final int completadas;
  final int enProceso;
  final int pendientes;
  final int bloqueadas;
  final double avancePromedio;

  factory TareasResumenModel.fromJson(Map<String, dynamic> json) {
    return TareasResumenModel(
      total: ObraModel._toInt(json['total']),
      completadas: ObraModel._toInt(json['completadas']),
      enProceso: ObraModel._toInt(json['en_proceso']),
      pendientes: ObraModel._toInt(json['pendientes']),
      bloqueadas: ObraModel._toInt(json['bloqueadas']),
      avancePromedio: ObraModel._toDouble(json['avance_promedio']),
    );
  }
}

class ObraResumenModel {
  const ObraResumenModel({
    required this.obra,
    required this.totalGastado,
    required this.totalAprobado,
    required this.totalPendiente,
    required this.presupuestoDisponible,
    required this.porCategoria,
    required this.tareasResumen,
    this.evidenciasTotal = 0,
    this.planosTotal = 0,
  });

  final ObraModel obra;
  final double totalGastado;
  final double totalAprobado;
  final double totalPendiente;
  final double presupuestoDisponible;
  final List<CategoriaResumenModel> porCategoria;
  final TareasResumenModel tareasResumen;
  final int evidenciasTotal;
  final int planosTotal;

  factory ObraResumenModel.fromJson(Map<String, dynamic> json) {
    final obraMap = json['obra'] is Map<String, dynamic>
        ? json['obra'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final categoriasRaw = json['por_categoria'] as List<dynamic>? ?? const [];
    final tareasMap = json['tareas_resumen'] is Map<String, dynamic>
        ? json['tareas_resumen'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return ObraResumenModel(
      obra: ObraModel.fromJson(obraMap),
      totalGastado: ObraModel._toDouble(json['total_gastado']),
      totalAprobado: ObraModel._toDouble(json['total_aprobado']),
      totalPendiente: ObraModel._toDouble(json['total_pendiente']),
      presupuestoDisponible: ObraModel._toDouble(json['presupuesto_disponible']),
      porCategoria: categoriasRaw
          .whereType<Map<String, dynamic>>()
          .map(CategoriaResumenModel.fromJson)
          .toList(),
      tareasResumen: TareasResumenModel.fromJson(tareasMap),
      evidenciasTotal: ObraModel._toInt(json['evidencias_total']),
      planosTotal: ObraModel._toInt(json['planos_total']),
    );
  }
}
