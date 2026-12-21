import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../network/api_client.dart';

/// Descarga el reporte Excel de una obra y lo guarda en el almacenamiento local.
Future<String?> descargarReporteExcel(
  BuildContext context, {
  required String obraId,
  required String codigoObra,
  ApiClient client = const ApiClient(),
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final safeCode = codigoObra.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  final fileName = 'reporte_$safeCode.xlsx';

  try {
    final bytes = await client.downloadBytes('/obras/$obraId/reporte-excel/');
    Directory dir;
    if (Platform.isAndroid) {
      dir = (await getExternalStorageDirectory()) ??
          await getApplicationDocumentsDirectory();
    } else {
      dir = await getApplicationDocumentsDirectory();
    }
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);

    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Reporte guardado: $fileName'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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
