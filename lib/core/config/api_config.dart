/// Configuración de URL base del backend Django.
/// Producción: https://tecnologi.icu/gastos/api/v1 (Nginx en 179.66.149.176).
/// Se puede sobreescribir con `--dart-define=API_BASE_URL=...`.
abstract final class ApiConfig {
  static const String _defaultBaseUrl = 'https://tecnologi.icu/gastos/api/v1';

  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;
    return _defaultBaseUrl;
  }

  /// Convierte rutas relativas (`/media/...`) en URLs absolutas usando el prefijo
  /// del backend configurado en [baseUrl] (por ejemplo `https://tecnologi.icu/gastos`).
  static String resolveUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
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
