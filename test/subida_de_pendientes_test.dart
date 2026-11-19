import 'package:ecoruta/data/db/reporte_dao.dart';
import 'package:ecoruta/data/repositories/subida_de_pendientes.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

// Subir los pendientes de la base local, con la base en memoria y el
// servicio falso: sin Firebase y sin teléfono.

void main() {
  group('subir los pendientes con la app cerrada', () {
    late Database base;
    late ReporteDao dao;

    setUp(() async {
      base = await baseEnMemoria();
      dao = ReporteDao(base);
    });
    tearDown(() async => base.close());

    test('sube los pendientes y deja anotado que quedaron recibidos', () async {
      await dao.guardarTodos([
        reporteDePrueba(id: 'p1', estado: EstadoReporte.pendiente),
        reporteDePrueba(id: 'p2', estado: EstadoReporte.pendiente),
        reporteDePrueba(id: 'ya', estado: EstadoReporte.derivado),
      ]);
      final servicio = ServicioFalso();

      final resultado = await subirPendientes(dao, servicio);

      expect(resultado.subidos, 2);
      expect(servicio.envios, 2);
      final guardados = {for (final r in await dao.obtenerTodos()) r.id: r};
      expect(guardados['p1']!.estado, EstadoReporte.recibido);
      expect(guardados['p1']!.numero, '7777');
      expect(guardados['ya']!.estado, EstadoReporte.derivado);
    });

    test(
      'si el sistema reintenta la tarea, no vuelve a subir lo subido',
      () async {
        await dao.guardarTodos([
          reporteDePrueba(id: 'p1', estado: EstadoReporte.pendiente),
        ]);
        final servicio = ServicioFalso();

        await subirPendientes(dao, servicio);
        final segunda = await subirPendientes(dao, servicio);

        expect(servicio.envios, 1);
        expect(segunda.subidos, 0);
      },
    );

    test(
      'un fallo cuenta, deja el reporte pendiente y no frena al resto',
      () async {
        await dao.guardarTodos([
          reporteDePrueba(id: 'p1', estado: EstadoReporte.pendiente),
          reporteDePrueba(id: 'p2', estado: EstadoReporte.pendiente),
        ]);
        final servicio = ServicioFalso()..fallosPorHacer = 1;

        final resultado = await subirPendientes(dao, servicio);

        expect(resultado.fallidos, 1);
        expect(resultado.subidos, 1);
        expect(servicio.intentos, 2, reason: 'sin reintentos propios');
        final estados = [for (final r in await dao.obtenerTodos()) r.estado];
        expect(estados, contains(EstadoReporte.pendiente));
      },
    );
  });
}
