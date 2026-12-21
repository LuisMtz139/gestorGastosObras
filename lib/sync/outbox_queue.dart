import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/storage/offline_cache.dart';

/// Elemento en cola para sincronización offline-first (Outbox Pattern).
class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.tipo,
    required this.payload,
    required this.createdAt,
    this.retries = 0,
  });

  final String id;

  /// Tipo de operación soportada: `'gasto'`, `'tarea'` o `'evidencia'`.
  final String tipo;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int retries;

  OutboxItem copyWith({
    String? id,
    String? tipo,
    Map<String, dynamic>? payload,
    DateTime? createdAt,
    int? retries,
  }) {
    return OutboxItem(
      id: id ?? this.id,
      tipo: tipo ?? this.tipo,
      payload: payload ?? this.payload,
      createdAt: createdAt ?? this.createdAt,
      retries: retries ?? this.retries,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tipo': tipo,
      'payload': payload,
      'created_at': createdAt.toUtc().toIso8601String(),
      'retries': retries,
    };
  }

  factory OutboxItem.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['created_at']?.toString();
    final parsedDate =
        createdRaw != null ? DateTime.tryParse(createdRaw) : null;
    final payloadRaw = json['payload'];
    final payloadMap = payloadRaw is Map
        ? Map<String, dynamic>.from(payloadRaw)
        : <String, dynamic>{};

    return OutboxItem(
      id: json['id']?.toString() ?? '',
      tipo: json['tipo']?.toString() ?? 'gasto',
      payload: payloadMap,
      createdAt: parsedDate ?? DateTime.now().toUtc(),
      retries: json['retries'] is int
          ? json['retries'] as int
          : int.tryParse(json['retries']?.toString() ?? '') ?? 0,
    );
  }
}

/// Cola ordenada de operaciones pendientes offline con persistencia opcional.
class OutboxQueue extends ChangeNotifier {
  OutboxQueue({this.enablePersistence = false});

  static final OutboxQueue instance = OutboxQueue(enablePersistence: true);

  final bool enablePersistence;
  final List<OutboxItem> _items = [];
  bool _hydrated = false;

  List<OutboxItem> get pendingItems => List.unmodifiable(_items);

  int get length => _items.length;

  bool get isEmpty => _items.isEmpty;

  bool get isNotEmpty => _items.isNotEmpty;

  /// Carga los elementos guardados desde `SharedPreferences` (vía `OfflineCache`).
  Future<void> hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final rawItems = await OfflineCache.instance.readOutboxItems();
      if (rawItems.isEmpty) return;
      _items
        ..clear()
        ..addAll(rawItems.map(OutboxItem.fromJson));
      notifyListeners();
    } catch (_) {
      // Sin canales de plataforma disponibles (ej. pruebas unitarias).
    }
  }

  /// Guarda el estado actual de la cola en `SharedPreferences`.
  Future<void> persist() async {
    try {
      await OfflineCache.instance.saveOutboxItems(
        _items.map((item) => item.toJson()).toList(),
      );
    } catch (_) {
      // Ignorar silenciosamente si no hay storage disponible.
    }
  }

  void _schedulePersist() {
    if (!enablePersistence) return;
    unawaited(persist());
  }

  /// Encola una operación. Si ya existe un item con el mismo `id` y `tipo`,
  /// actualiza su payload conservando el orden.
  void enqueue(OutboxItem item) {
    final index =
        _items.indexWhere((e) => e.id == item.id && e.tipo == item.tipo);
    if (index >= 0) {
      _items[index] = item;
    } else {
      _items.add(item);
    }
    notifyListeners();
    _schedulePersist();
  }

  /// Marca un elemento como sincronizado y lo elimina de la cola.
  void markSynced(String id) {
    final before = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length != before) {
      notifyListeners();
      _schedulePersist();
    }
  }

  /// Incrementa el contador de reintentos de un elemento fallido.
  void markFailed(String id) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = _items[index];
    _items[index] = current.copyWith(retries: current.retries + 1);
    notifyListeners();
    _schedulePersist();
  }

  /// Limpia toda la cola pendiente.
  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
    _schedulePersist();
  }
}
