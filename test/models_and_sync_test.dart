import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_gastos_obras/core/utils/formatters.dart';
import 'package:gestor_gastos_obras/features/colaboradores/models/colaborador_model.dart';
import 'package:gestor_gastos_obras/features/evidencias/models/evidencia_model.dart';
import 'package:gestor_gastos_obras/features/notificaciones/models/notificacion_model.dart';
import 'package:gestor_gastos_obras/features/obras/models/obra_model.dart';
import 'package:gestor_gastos_obras/features/planos/models/plano_model.dart';
import 'package:gestor_gastos_obras/features/tareas/models/tarea_model.dart';
import 'package:gestor_gastos_obras/sync/outbox_queue.dart';

void main() {
  group('formatMoney', () {
    test('formatea montos positivos, cero, negativos y miles', () {
      expect(formatMoney(0), r'$0.00');
      expect(formatMoney(1250.5), r'$1,250.50');
      expect(formatMoney(1234567.89), r'$1,234,567.89');
      expect(formatMoney(-420.1), r'-$420.10');
    });
  });

  group('ObraModel', () {
    test('parsea JSON con valores string/numéricos y calcula métricas', () {
      final obra = ObraModel.fromJson({
        'id': 'obra-1',
        'nombre': 'Torre Norte',
        'codigo_obra': 'OBR-001',
        'cliente': 'Constructora MX',
        'presupuesto_asignado': '100000.00',
        'total_gastado': 25000,
        'total_gastos': '4',
        'estatus': 'activa',
      });

      expect(obra.id, 'obra-1');
      expect(obra.codigoObra, 'OBR-001');
      expect(obra.presupuestoAsignado, 100000.0);
      expect(obra.totalGastado, 25000.0);
      expect(obra.totalGastos, 4);
      expect(obra.porcentajeEjercido, 0.25);
      expect(obra.disponible, 75000.0);
    });
  });

  group('GastoModel', () {
    test('parsea JSON correctamente con defaults seguros', () {
      final gasto = GastoModel.fromJson({
        'id': 'g-1',
        'obra_id': 'obra-1',
        'categoria_id': '2',
        'categoria_nombre': 'Materiales',
        'concepto': 'Cemento gris',
        'proveedor': 'Cemex',
        'monto': '4500.75',
        'fecha_gasto': '2026-12-19',
        'metodo_pago': 'transferencia',
        'estatus_aprobacion': 'aprobado',
      });

      expect(gasto.categoriaId, 2);
      expect(gasto.monto, 4500.75);
      expect(gasto.estatusAprobacion, 'aprobado');
      expect(gasto.syncStatus, 'synced');
    });
  });

  group('TareaModel', () {
    test('parsea JSON, acota porcentaje y serializa a toSyncJson', () {
      final tarea = TareaModel.fromJson({
        'id': 't-1',
        'obra_id': 'obra-1',
        'titulo': 'Cimentación',
        'descripcion': 'Zapata corrida eje A',
        'prioridad': 'alta',
        'estatus': 'en_proceso',
        'porcentaje_avance': '120.4',
        'fecha_limite': '2027-01-15',
        'actualizado_en': '2026-12-20T00:00:00Z',
      });

      expect(tarea.porcentajeAvance, 100);
      final updated = tarea.copyWith(porcentajeAvance: 60, estatus: 'en_proceso');
      final sync = updated.toSyncJson();
      expect(sync['id'], 't-1');
      expect(sync['porcentaje_avance'], 60);
      expect(sync['prioridad'], 'alta');
    });
  });

  group('ObraResumenModel', () {
    test('parsea resumen financiero, categorías y tareas', () {
      final resumen = ObraResumenModel.fromJson({
        'obra': {
          'id': 'obra-1',
          'nombre': 'Casa Sur',
          'codigo_obra': 'OBR-002',
          'presupuesto_asignado': '50000',
          'total_gastado': '15000',
          'total_gastos': 3,
          'estatus': 'activa',
        },
        'total_gastado': '15000',
        'total_aprobado': 10000,
        'total_pendiente': 5000,
        'presupuesto_disponible': '35000',
        'por_categoria': [
          {
            'categoria_id': 1,
            'categoria_nombre': 'Materiales',
            'total': '12000.50',
            'cantidad': '2',
          },
        ],
        'tareas_resumen': {
          'total': 5,
          'completadas': 2,
          'en_proceso': 2,
          'pendientes': 1,
          'bloqueadas': 0,
          'avance_promedio': '64.5',
        },
        'evidencias_total': '7',
        'planos_total': 3,
      });

      expect(resumen.obra.nombre, 'Casa Sur');
      expect(resumen.totalGastado, 15000.0);
      expect(resumen.totalAprobado, 10000.0);
      expect(resumen.totalPendiente, 5000.0);
      expect(resumen.presupuestoDisponible, 35000.0);
      expect(resumen.porCategoria.length, 1);
      expect(resumen.porCategoria.first.total, 12000.5);
      expect(resumen.porCategoria.first.cantidad, 2);
      expect(resumen.tareasResumen.completadas, 2);
      expect(resumen.tareasResumen.avancePromedio, 64.5);
      expect(resumen.evidenciasTotal, 7);
      expect(resumen.planosTotal, 3);
    });

    test('evidenciasTotal y planosTotal usan 0 por defecto', () {
      final resumen = ObraResumenModel.fromJson({
        'obra': {'id': 'obra-1', 'nombre': 'Obra', 'codigo_obra': 'OBR-1'},
      });
      expect(resumen.evidenciasTotal, 0);
      expect(resumen.planosTotal, 0);
    });
  });

  group('EvidenciaModel', () {
    test('parsea JSON y formatea tamaño correctamente', () {
      final ev = EvidenciaModel.fromJson({
        'id': 'ev-1',
        'obra_id': 'obra-1',
        'entidad_tipo': 'gasto',
        'entidad_id': 'g-1',
        'titulo': 'Factura cemento',
        'url': '/media/evidencias/foto.jpg',
        'tipo_mime': 'image/jpeg',
        'tamano_bytes': 2048,
        'version': 2,
        'creado_en': '2026-12-20T04:00:00Z',
      });

      expect(ev.id, 'ev-1');
      expect(ev.entidadTipo, 'gasto');
      expect(ev.entidadLabel, 'Gasto');
      expect(ev.isImage, isTrue);
      expect(ev.tamanoFormateado, '2.0 KB');
      expect(ev.version, 2);
    });
  });

  group('PlanoModel', () {
    test('parsea JSON, etiqueta especialidad y formatea tamaño', () {
      final plano = PlanoModel.fromJson({
        'id': 'pl-1',
        'obra_id': 'obra-1',
        'titulo': 'Planta baja',
        'codigo_plano': 'ARQ-01',
        'especialidad': 'arquitectonico',
        'version': '1.0',
        'url': '/media/planos/arq-01.pdf',
        'tipo_mime': 'application/pdf',
        'tamano_bytes': 1572864,
        'notas_cambios': 'Revisión inicial',
        'activo': true,
        'creado_en': '2026-12-20T04:00:00Z',
      });

      expect(plano.id, 'pl-1');
      expect(plano.codigoPlano, 'ARQ-01');
      expect(plano.especialidadLabel, 'Arquitectónico');
      expect(plano.isImage, isFalse);
      expect(plano.tamanoFormateado, '1.5 MB');
      expect(plano.activo, isTrue);
    });
  });

  group('OutboxQueue', () {
    test('enqueue, deduplicación, markFailed, markSynced y clear', () {
      final queue = OutboxQueue();
      final now = DateTime.utc(2026, 12, 20);

      queue.enqueue(
        OutboxItem(
          id: 'g-1',
          tipo: 'gasto',
          payload: {'concepto': 'Arena'},
          createdAt: now,
        ),
      );
      expect(queue.length, 1);

      // Re-encolar mismo id+tipo actualiza el payload sin duplicar.
      queue.enqueue(
        OutboxItem(
          id: 'g-1',
          tipo: 'gasto',
          payload: {'concepto': 'Arena fina'},
          createdAt: now,
        ),
      );
      expect(queue.length, 1);
      expect(queue.pendingItems.first.payload['concepto'], 'Arena fina');

      queue.markFailed('g-1');
      expect(queue.pendingItems.first.retries, 1);

      queue.enqueue(
        OutboxItem(
          id: 't-1',
          tipo: 'tarea',
          payload: {'titulo': 'Pintura'},
          createdAt: now,
        ),
      );
      expect(queue.length, 2);

      queue.markSynced('g-1');
      expect(queue.length, 1);
      expect(queue.pendingItems.first.id, 't-1');

      queue.clear();
      expect(queue.isEmpty, isTrue);
    });

    test('soporta tipo evidencia y serialización JSON round-trip', () {
      final queue = OutboxQueue();
      final now = DateTime.utc(2026, 12, 20, 12, 30);

      final item = OutboxItem(
        id: 'ev-queue-1',
        tipo: 'evidencia',
        payload: {
          'obra_id': 'obra-1',
          'entidad_tipo': 'obra',
          'titulo': 'Avance losa',
          'paths': ['/tmp/foto1.jpg', '/tmp/foto2.jpg'],
        },
        createdAt: now,
      );

      queue.enqueue(item);
      expect(queue.length, 1);
      expect(queue.pendingItems.first.tipo, 'evidencia');

      final json = item.toJson();
      final restored = OutboxItem.fromJson(json);
      expect(restored.id, 'ev-queue-1');
      expect(restored.tipo, 'evidencia');
      expect(restored.payload['obra_id'], 'obra-1');
      expect((restored.payload['paths'] as List).length, 2);
      expect(restored.createdAt, now);
    });
  });

  group('ColaboradorModel', () {
    test('parsea JSON plano o anidado y genera iniciales', () {
      final colab = ColaboradorModel.fromJson({
        'id': 'c-1',
        'nombre': 'Ana López',
        'correo': 'ana@obra.mx',
        'telefono': '5551234567',
        'rol': 'residente',
        'puede_registrar_gastos': true,
        'puede_subir_evidencias': true,
        'puede_ver_planos': false,
      });

      expect(colab.id, 'c-1');
      expect(colab.iniciales, 'AL');
      expect(colab.puedeRegistrarGastos, isTrue);
      expect(colab.puedeSubirEvidencias, isTrue);
      expect(colab.puedeVerPlanos, isFalse);

      final anidado = ColaboradorModel.fromJson({
        'id': 'c-2',
        'usuario': {'nombre': 'Carlos', 'correo': 'carlos@obra.mx'},
        'permisos': {'gastos': false, 'evidencias': true, 'planos': true},
      });
      expect(anidado.nombre, 'Carlos');
      expect(anidado.iniciales, 'C');
      expect(anidado.puedeRegistrarGastos, isFalse);
      expect(anidado.puedeVerPlanos, isTrue);
    });
  });

  group('NotificacionModel', () {
    test('parsea JSON y permite marcar como leída con copyWith', () {
      final notif = NotificacionModel.fromJson({
        'id': 'n-1',
        'tipo': 'gasto_nuevo',
        'titulo': 'Nuevo gasto',
        'mensaje': 'Se registró Cemento por \$4,500.00',
        'leida': false,
        'obra_id': 'obra-1',
        'creado_en': '2026-12-20T04:00:00Z',
      });

      expect(notif.id, 'n-1');
      expect(notif.tipo, 'gasto_nuevo');
      expect(notif.leida, isFalse);
      expect(notif.obraId, 'obra-1');

      final leida = notif.copyWith(leida: true);
      expect(leida.leida, isTrue);
      expect(leida.titulo, 'Nuevo gasto');
    });
  });
}
