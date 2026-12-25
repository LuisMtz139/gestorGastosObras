import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/obras/data/obras_repository.dart';
import '../../features/obras/models/obra_model.dart';
import '../network/api_client.dart';
import '../theme/app_colors.dart';
import 'formatters.dart';

const MethodChannel _filesChannel =
    MethodChannel('com.controlobras.gestor_gastos_obras/files');

/// Abre un archivo local con la aplicación externa adecuada (Excel, Sheets, PDF, etc.).
Future<bool> abrirArchivoExterno(
  BuildContext context, {
  required String filePath,
  required String mimeType,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await _filesChannel.invokeMethod<bool>('openFile', {
      'path': filePath,
      'mimeType': mimeType,
    });
    return true;
  } on PlatformException catch (e) {
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.message ?? 'No hay una app disponible para abrir este archivo.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('No se pudo abrir el archivo: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return false;
  }
}

/// Descarga el reporte Excel completo (.xlsx) desde el backend.
Future<String?> descargarReporteExcel(
  BuildContext context, {
  required String obraId,
  required String codigoObra,
  ApiClient client = const ApiClient(),
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final safeCode = _sanitizeCode(codigoObra);
  final fileName = 'reporte_$safeCode.xlsx';

  try {
    final bytes = await client.downloadBytes('/obras/$obraId/reportes/excel/');
    final file = await _saveReportFile(fileName, bytes);
    return file.path;
  } catch (e) {
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Error al exportar Excel: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return null;
  }
}

/// Abre un selector dinámico para exportar reportes (Excel .xlsx, CSV de gastos o PDF resumen)
/// y permite abrirlos dentro de la app o con un lector externo (Excel, Sheets, PDF).
Future<void> mostrarOpcionesExportacion(
  BuildContext context, {
  required ObraModel obra,
  List<GastoModel>? gastos,
  ObraResumenModel? resumen,
  ObrasRepository repository = const ObrasRepository(),
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ExportReportSheet(
      obra: obra,
      initialGastos: gastos,
      initialResumen: resumen,
      repository: repository,
    ),
  );
}

class _ExportReportSheet extends StatefulWidget {
  const _ExportReportSheet({
    required this.obra,
    required this.repository,
    this.initialGastos,
    this.initialResumen,
  });

  final ObraModel obra;
  final List<GastoModel>? initialGastos;
  final ObraResumenModel? initialResumen;
  final ObrasRepository repository;

  @override
  State<_ExportReportSheet> createState() => _ExportReportSheetState();
}

class _ExportReportSheetState extends State<_ExportReportSheet> {
  String _estatusFiltro = 'todos';
  String? _busyKey;

  Future<List<GastoModel>> _loadGastos() async {
    final all = widget.initialGastos ??
        await widget.repository.obtenerGastos(widget.obra.id);
    if (_estatusFiltro == 'todos') return all;
    return all.where((g) => g.estatusAprobacion == _estatusFiltro).toList();
  }

  Future<ObraResumenModel?> _loadResumen() async {
    if (widget.initialResumen != null) return widget.initialResumen;
    try {
      return await widget.repository.obtenerResumen(widget.obra.id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _showOpenOptions({
    required String filePath,
    required String fileName,
    required String mimeType,
    required List<GastoModel> gastos,
    required ObraResumenModel? resumen,
  }) async {
    final rootNavigator = Navigator.of(context);
    final rootContext = rootNavigator.context;
    rootNavigator.pop();

    if (!rootContext.mounted) return;
    await showDialog<void>(
      context: rootContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.success, size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Archivo listo',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Text(
          'Se guardó "$fileName". ¿Cómo deseas abrirlo?',
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'Cerrar',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              Navigator.of(rootContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => _ReportPreviewScreen(
                    obra: widget.obra,
                    fileName: fileName,
                    filePath: filePath,
                    mimeType: mimeType,
                    filtro: _estatusFiltro,
                    resumen: resumen,
                    gastos: gastos,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.visibility_outlined, size: 17),
            label: const Text('Ver en la app'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              abrirArchivoExterno(
                rootContext,
                filePath: filePath,
                mimeType: mimeType,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              minimumSize: const Size(0, 40),
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('Abrir externo'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportXlsx() async {
    setState(() => _busyKey = 'xlsx');
    try {
      final path = await descargarReporteExcel(
        context,
        obraId: widget.obra.id,
        codigoObra: widget.obra.codigoObra,
      );
      if (path == null || !mounted) return;
      final gastos = await _loadGastos();
      final resumen = await _loadResumen();
      if (!mounted) return;
      final fileName = path.split(Platform.pathSeparator).last;
      await _showOpenOptions(
        filePath: path,
        fileName: fileName,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        gastos: gastos,
        resumen: resumen,
      );
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _exportCsv() async {
    setState(() => _busyKey = 'csv');
    final messenger = ScaffoldMessenger.of(context);
    try {
      final gastos = await _loadGastos();
      final resumen = await _loadResumen();
      final buffer = StringBuffer();
      buffer.write('\uFEFF');
      buffer.writeln(
        'Fecha,Concepto,Categoría,Proveedor,Método de pago,Estatus,Monto (MXN)',
      );
      for (final g in gastos) {
        buffer.writeln([
          _csvCell(g.fechaGasto),
          _csvCell(g.concepto),
          _csvCell(g.categoriaNombre),
          _csvCell(g.proveedor ?? ''),
          _csvCell(g.metodoPago),
          _csvCell(g.estatusAprobacion),
          g.monto.toStringAsFixed(2),
        ].join(','));
      }
      final total = gastos.fold<double>(0, (acc, g) => acc + g.monto);
      buffer.writeln(',,,,,TOTAL,${total.toStringAsFixed(2)}');

      final safeCode = _sanitizeCode(widget.obra.codigoObra);
      final suffix = _estatusFiltro == 'todos' ? '' : '_$_estatusFiltro';
      final fileName = 'gastos_$safeCode$suffix.csv';
      final file = await _saveReportFile(
        fileName,
        utf8.encode(buffer.toString()),
      );

      if (!mounted) return;
      await _showOpenOptions(
        filePath: file.path,
        fileName: fileName,
        mimeType: 'text/csv',
        gastos: gastos,
        resumen: resumen,
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Error al generar CSV: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _busyKey = 'pdf');
    final messenger = ScaffoldMessenger.of(context);
    try {
      final gastos = await _loadGastos();
      final resumen = await _loadResumen();
      final pdfBytes = _buildSimplePdf(
        obra: widget.obra,
        resumen: resumen,
        gastos: gastos,
        filtro: _estatusFiltro,
      );
      final safeCode = _sanitizeCode(widget.obra.codigoObra);
      final suffix = _estatusFiltro == 'todos' ? '' : '_$_estatusFiltro';
      final fileName = 'resumen_$safeCode$suffix.pdf';
      final file = await _saveReportFile(fileName, pdfBytes);

      if (!mounted) return;
      await _showOpenOptions(
        filePath: file.path,
        fileName: fileName,
        mimeType: 'application/pdf',
        gastos: gastos,
        resumen: resumen,
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Error al generar PDF: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    const filters = <(String, String)>[
      ('todos', 'Todos'),
      ('aprobado', 'Aprobados'),
      ('pendiente', 'Pendientes'),
      ('rechazado', 'Rechazados'),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDADADE),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Exportar reporte',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.obra.nombre} · ${widget.obra.codigoObra}',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Filtrar gastos (vista previa, CSV y PDF)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (value, label) in filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _estatusFiltro == value,
                      onSelected: _busyKey != null
                          ? null
                          : (_) => setState(() => _estatusFiltro = value),
                      showCheckmark: false,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.background,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _estatusFiltro == value
                            ? AppColors.textOnPrimary
                            : AppColors.textPrimary,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFEAEAEF)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _ExportOptionRow(
                  icon: Icons.table_chart_outlined,
                  iconBg: const Color(0xFFECFDF3),
                  iconColor: const Color(0xFF067647),
                  title: 'Excel completo (.xlsx)',
                  subtitle: 'Reporte oficial desde el servidor',
                  loading: _busyKey == 'xlsx',
                  enabled: _busyKey == null,
                  onTap: _exportXlsx,
                ),
                const Divider(
                  height: 1,
                  thickness: 0.7,
                  indent: 66,
                  endIndent: 16,
                  color: Color(0xFFECECF1),
                ),
                _ExportOptionRow(
                  icon: Icons.description_outlined,
                  iconBg: const Color(0xFFEEF4FF),
                  iconColor: const Color(0xFF1D4ED8),
                  title: 'Tabla de gastos (.csv)',
                  subtitle: 'Compatible con Excel y Google Sheets',
                  loading: _busyKey == 'csv',
                  enabled: _busyKey == null,
                  onTap: _exportCsv,
                ),
                const Divider(
                  height: 1,
                  thickness: 0.7,
                  indent: 66,
                  endIndent: 16,
                  color: Color(0xFFECECF1),
                ),
                _ExportOptionRow(
                  icon: Icons.picture_as_pdf_outlined,
                  iconBg: const Color(0xFFFEF3F2),
                  iconColor: AppColors.error,
                  title: 'Resumen en PDF (.pdf)',
                  subtitle: 'KPIs financieros y listado de gastos',
                  loading: _busyKey == 'pdf',
                  enabled: _busyKey == null,
                  onTap: _exportPdf,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Vista previa tabular dentro de la app con acceso directo a app externa.
class _ReportPreviewScreen extends StatelessWidget {
  const _ReportPreviewScreen({
    required this.obra,
    required this.fileName,
    required this.filePath,
    required this.mimeType,
    required this.filtro,
    required this.resumen,
    required this.gastos,
  });

  final ObraModel obra;
  final String fileName;
  final String filePath;
  final String mimeType;
  final String filtro;
  final ObraResumenModel? resumen;
  final List<GastoModel> gastos;

  @override
  Widget build(BuildContext context) {
    final totalListado = gastos.fold<double>(0, (acc, g) => acc + g.monto);
    final presupuesto =
        resumen?.obra.presupuestoAsignado ?? obra.presupuestoAsignado;
    final ejercido = resumen?.totalGastado ?? obra.totalGastado;
    final disponible = presupuesto - ejercido;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vista previa del reporte',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              fileName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Abrir con lector externo',
            icon: const Icon(
              Icons.open_in_new_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () => abrirArchivoExterno(
              context,
              filePath: filePath,
              mimeType: mimeType,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  obra.nombre,
                  style: const TextStyle(
                    color: AppColors.textOnPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${obra.codigoObra} · Filtro: ${filtro.toUpperCase()}',
                  style: const TextStyle(
                    color: Color(0xFFAEAEB6),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _PreviewKpi(
                        label: 'Presupuesto',
                        value: formatMoney(presupuesto),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PreviewKpi(
                        label: 'Ejercido',
                        value: formatMoney(ejercido),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PreviewKpi(
                        label: 'Disponible',
                        value: formatMoney(disponible),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFEAEAEF)),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor:
                    const WidgetStatePropertyAll(AppColors.background),
                columnSpacing: 18,
                horizontalMargin: 14,
                columns: const [
                  DataColumn(label: Text('Fecha')),
                  DataColumn(label: Text('Concepto')),
                  DataColumn(label: Text('Categoría')),
                  DataColumn(label: Text('Estatus')),
                  DataColumn(label: Text('Monto'), numeric: true),
                ],
                rows: [
                  for (final g in gastos)
                    DataRow(
                      cells: [
                        DataCell(Text(g.fechaGasto)),
                        DataCell(Text(g.concepto)),
                        DataCell(Text(g.categoriaNombre)),
                        DataCell(Text(g.estatusAprobacion)),
                        DataCell(
                          Text(
                            formatMoney(g.monto),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  DataRow(
                    color: const WidgetStatePropertyAll(Color(0xFFF9F9FB)),
                    cells: [
                      const DataCell(Text('')),
                      const DataCell(Text('')),
                      const DataCell(Text('')),
                      const DataCell(
                        Text(
                          'TOTAL',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      DataCell(
                        Text(
                          formatMoney(totalListado),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => abrirArchivoExterno(
              context,
              filePath: filePath,
              mimeType: mimeType,
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Abrir con Excel / lector externo'),
          ),
        ],
      ),
    );
  }
}

class _PreviewKpi extends StatelessWidget {
  const _PreviewKpi({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x18FFFFFF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFAEAEB6),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.textOnPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportOptionRow extends StatelessWidget {
  const _ExportOptionRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool loading;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (loading)
                const CupertinoActivityIndicator(radius: 9)
              else
                const Icon(
                  Icons.download_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _sanitizeCode(String raw) =>
    raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

String _csvCell(String raw) {
  final escaped = raw.replaceAll('"', '""');
  return '"$escaped"';
}

Future<File> _saveReportFile(String fileName, List<int> bytes) async {
  Directory dir;
  if (Platform.isAndroid) {
    final downloadsDir = Directory('/storage/emulated/0/Download');
    if (await downloadsDir.exists()) {
      dir = downloadsDir;
    } else {
      dir = (await getExternalStorageDirectory()) ??
          await getApplicationDocumentsDirectory();
    }
  } else {
    dir = await getApplicationDocumentsDirectory();
  }
  final file = File('${dir.path}${Platform.pathSeparator}$fileName');
  try {
    await file.writeAsBytes(bytes, flush: true);
    return file;
  } catch (_) {
    final fallback = (await getExternalStorageDirectory()) ??
        await getApplicationDocumentsDirectory();
    final f2 = File('${fallback.path}${Platform.pathSeparator}$fileName');
    await f2.writeAsBytes(bytes, flush: true);
    return f2;
  }
}

/// Generador PDF 1.4 minimalista en Dart puro (sin dependencias externas).
List<int> _buildSimplePdf({
  required ObraModel obra,
  required ObraResumenModel? resumen,
  required List<GastoModel> gastos,
  required String filtro,
}) {
  final totalFiltrado = gastos.fold<double>(0, (acc, g) => acc + g.monto);
  final presupuesto =
      resumen?.obra.presupuestoAsignado ?? obra.presupuestoAsignado;
  final totalEjercido = resumen?.totalGastado ?? obra.totalGastado;
  final disponible = presupuesto - totalEjercido;

  final lines = <String>[
    'REPORTE DE OBRA - ${obra.nombre}',
    'Codigo: ${obra.codigoObra}   Cliente: ${obra.cliente ?? "N/A"}',
    'Filtro gastos: ${filtro.toUpperCase()}',
    '----------------------------------------------------------------',
    'Presupuesto: ${formatMoney(presupuesto)}',
    'Total ejercido: ${formatMoney(totalEjercido)}',
    'Disponible: ${formatMoney(disponible)}',
    'Total en este listado (${gastos.length}): ${formatMoney(totalFiltrado)}',
    '----------------------------------------------------------------',
    'DETALLE DE GASTOS:',
  ];

  for (final g in gastos.take(36)) {
    final c = _pdfAscii(g.concepto);
    final concept = c.length > 28 ? '${c.substring(0, 27)}.' : c.padRight(28);
    final date = _pdfAscii(g.fechaGasto).padRight(10);
    final status = _pdfAscii(g.estatusAprobacion).padRight(9);
    final money = formatMoney(g.monto);
    lines.add('$date  $concept  $status  $money');
  }
  if (gastos.length > 36) {
    lines.add('... y ${gastos.length - 36} gastos mas.');
  }

  final contentBuf = StringBuffer()..writeln('BT');
  var y = 760;
  for (var i = 0; i < lines.length; i++) {
    final size = i == 0 ? 15 : (i < 4 ? 10 : 9);
    contentBuf.writeln('/F1 $size Tf');
    contentBuf.writeln('1 0 0 1 40 $y Tm');
    contentBuf.writeln('(${_pdfEscape(_pdfAscii(lines[i]))}) Tj');
    y -= i == 0 ? 22 : (i == 3 || i == 8 ? 16 : 14);
    if (y < 40) break;
  }
  contentBuf.writeln('ET');

  final stream = contentBuf.toString();
  final objects = <String>[
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
    '4 0 obj\n<< /Length ${stream.length} >>\nstream\n$stream\nendstream\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>\nendobj\n',
  ];

  final out = StringBuffer()..writeln('%PDF-1.4');
  final offsets = <int>[0];
  for (final obj in objects) {
    offsets.add(out.length);
    out.write(obj);
  }
  final xrefOffset = out.length;
  out.writeln('xref');
  out.writeln('0 ${objects.length + 1}');
  out.writeln('0000000000 65535 f ');
  for (var i = 1; i <= objects.length; i++) {
    out.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
  }
  out.writeln('trailer');
  out.writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>');
  out.writeln('startxref');
  out.writeln('$xrefOffset');
  out.write('%%EOF');
  return latin1.encode(out.toString());
}

String _pdfAscii(String s) {
  return s
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('Á', 'A')
      .replaceAll('É', 'E')
      .replaceAll('Í', 'I')
      .replaceAll('Ó', 'O')
      .replaceAll('Ú', 'U')
      .replaceAll('ñ', 'n')
      .replaceAll('Ñ', 'N')
      .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
}

String _pdfEscape(String s) =>
    s.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
