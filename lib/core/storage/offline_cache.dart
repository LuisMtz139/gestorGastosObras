import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Caché local persistente basado en `SharedPreferences` para soporte offline-first.
///
/// Todas las operaciones fallan de forma silenciosa en entornos sin canales de
/// plataforma (como pruebas unitarias puras) para mantener la estabilidad.
class OfflineCache {
  OfflineCache._();

  static final OfflineCache instance = OfflineCache._();

  static const String keyObras = 'obras';
  static const String keyCategorias = 'categorias';
  static const String keyPlanosLocales = 'planos_locales';
  static const String keyOutboxItems = 'outbox_items';

  static String keyResumen(String obraId) => 'resumen_$obraId';
  static String keyGastos(String obraId) => 'gastos_$obraId';
  static String keyTareas(String obraId) => 'tareas_$obraId';
  static String keyEvidencias(String obraId) => 'evidencias_$obraId';
  static String keyPlanos(String obraId) => 'planos_$obraId';

  SharedPreferences? _prefs;

  Future<SharedPreferences?> _getPrefs() async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveJsonMap(String key, Map<String, dynamic> data) async {
    final prefs = await _getPrefs();
    if (prefs == null) return;
    await prefs.setString(key, jsonEncode(data));
  }

  Future<Map<String, dynamic>?> readJsonMap(String key) async {
    final prefs = await _getPrefs();
    if (prefs == null) return null;
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  Future<void> saveJsonList(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    final prefs = await _getPrefs();
    if (prefs == null) return;
    await prefs.setString(key, jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>?> readJsonList(String key) async {
    final prefs = await _getPrefs();
    if (prefs == null) return null;
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  // ---- Planos locales (planoId -> localFilePath) ----

  Future<Map<String, String>> getPlanosLocales() async {
    final raw = await readJsonMap(keyPlanosLocales);
    if (raw == null) return <String, String>{};
    return raw.map((key, value) => MapEntry(key, value.toString()));
  }

  Future<String?> getLocalPlanoPath(String planoId) async {
    final map = await getPlanosLocales();
    final path = map[planoId];
    return (path != null && path.isNotEmpty) ? path : null;
  }

  Future<void> saveLocalPlanoPath(String planoId, String filePath) async {
    final map = await getPlanosLocales();
    map[planoId] = filePath;
    await saveJsonMap(keyPlanosLocales, map);
  }

  // ---- Outbox persistente ----

  Future<void> saveOutboxItems(List<Map<String, dynamic>> items) async {
    await saveJsonList(keyOutboxItems, items);
  }

  Future<List<Map<String, dynamic>>> readOutboxItems() async {
    return (await readJsonList(keyOutboxItems)) ?? const <Map<String, dynamic>>[];
  }
}
