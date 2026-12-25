import 'package:flutter/foundation.dart';

/// Configuración de URL base del backend Django.
/// Producción: http://179.66.149.176/gastos/api/v1 (Nginx en 179.66.149.176).
/// Se puede sobreescribir con `--dart-define=API_BASE_URL=...`.
abstract final class ApiConfig {
  static const String _defaultBaseUrl = 'http://179.66.149.176/gastos/api/v1';

  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;
    return _defaultBaseUrl;
  }

  /// Convierte rutas relativas (`/media/...`) en URLs absolutas usando el prefijo
  /// del backend configurado en [baseUrl] (por ejemplo `http://179.66.149.176/gastos`).
  /// En web, redirige URLs firmadas de Garage S3 (`:3900/imagenes/`) por el proxy
  /// del mismo origen (`/imagenes/`) para evitar bloqueos de CORS en el navegador.
  static String resolveUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      if (kIsWeb &&
          trimmed.startsWith('http://179.66.149.176:3900/imagenes/')) {
        return trimmed.replaceFirst(
          'http://179.66.149.176:3900/imagenes/',
          'http://179.66.149.176/imagenes/',
        );
      }
      return trimmed;
    }
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final apiIdx = normalizedBase.indexOf('/api/');
    final root = apiIdx != -1
        ? normalizedBase.substring(0, apiIdx)
        : (() {
            final apiUri = Uri.parse(baseUrl);
            return '${apiUri.scheme}://${apiUri.host}${apiUri.hasPort ? ':${apiUri.port}' : ''}';
          })();
    if (trimmed.startsWith('/')) {
      return '$root$trimmed';
    }
    return '$root/$trimmed';
  }
}
