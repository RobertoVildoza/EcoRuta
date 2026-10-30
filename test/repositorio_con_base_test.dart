import 'package:ecoruta/data/db/punto_dao.dart';
import 'package:ecoruta/data/db/reporte_dao.dart';
import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

// El repositorio con la base local enchufada.
//
// Los DAO llegan por constructor y son opcionales: donde no hay sqflite
// —la web— quedan en null y el repositorio funciona igual, solo que sin
// guardar nada. Acá probamos las dos cosas.

void main() {
  late Database base;

  setUp(() async => base = await baseEnMemoria());
  tearDown(() async => base.close());

  test('lo que llega del municipio queda guardado', () async {
    final dao = ReporteDao(base);
    final repositorio = ReporteRepositoryRemoto(
      ServicioFalso(),
      reporteDao: dao,
      puntoDao: PuntoDao(base),
    );

    await repositorio.obtenerReportes();

    expect(await dao.contar(), 1);
  });

  test('con datos guardados no le pide nada al municipio', () async {
    final dao = ReporteDao(base);
    await dao.guardarTodos([reporteDePrueba(id: 'guardado')]);

    final servicio = ServicioFalso();
    final repositorio = ReporteRepositoryRemoto(servicio, reporteDao: dao);

    final reportes = await repositorio.obtenerReportes();

    // Es lo que hace que la app muestre algo cuando se abre sin señal.
    expect(reportes.first.id, 'guardado');
    expect(servicio.pedidosDeReportes, 0);
  });

  test('refrescar va al municipio aunque haya copia local', () async {
    final dao = ReporteDao(base);
    await dao.guardarTodos([reporteDePrueba(id: 'viejo')]);

    final servicio = ServicioFalso();
    final repositorio = ReporteRepositoryRemoto(
      servicio,
      reporteDao: dao,
      puntoDao: PuntoDao(base),
    );
    await repositorio.obtenerReportes(); // sale de la base

    await repositorio.refrescar();

    expect(servicio.pedidosDeReportes, 1);
    final reportes = await repositorio.obtenerReportes();
    expect(reportes.first.id, 'r1'); // el del servicio
  });

  test('un reporte nuevo se guarda en el teléfono', () async {
    final dao = ReporteDao(base);
    final repositorio = ReporteRepositoryRemoto(
      ServicioFalso(),
      reporteDao: dao,
    );
    await repositorio.obtenerReportes();

    await repositorio.agregar(
      reporteDePrueba(id: 'nuevo', estado: EstadoReporte.pendiente),
    );

    final guardados = await dao.obtenerTodos();
    expect(guardados.any((r) => r.id == 'nuevo'), isTrue);
  });

  test('el reporte sobrevive a "cerrar y abrir" la app', () async {
    final dao = ReporteDao(base);

    final primeraVez = ReporteRepositoryRemoto(
      ServicioFalso(),
      reporteDao: dao,
    );
    await primeraVez.obtenerReportes();
    await primeraVez.agregar(reporteDePrueba(id: 'nuevo'));

    // Un repositorio nuevo sobre la misma base es como volver a abrir la
    // app: la caché en memoria se perdió, la base no.
    final segundaVez = ReporteRepositoryRemoto(
      ServicioFalso(),
      reporteDao: dao,
    );
    final reportes = await segundaVez.obtenerReportes();

    expect(reportes.any((r) => r.id == 'nuevo'), isTrue);
  });

  test('sin base, el repositorio funciona igual pero no guarda', () async {
    // Es el caso de la web, y es la razón por la que los DAO son
    // opcionales en lugar de obligatorios.
    final repositorio = ReporteRepositoryRemoto(ServicioFalso());

    await repositorio.obtenerReportes();
    await repositorio.agregar(reporteDePrueba(id: 'nuevo'));

    expect(repositorio.guardaLocalmente, isFalse);
    expect((await repositorio.obtenerReportes()).length, 2);
  });

  test('borrar todo también vacía la tabla', () async {
    final dao = ReporteDao(base);
    final repositorio = ReporteRepositoryRemoto(
      ServicioFalso(),
      reporteDao: dao,
    );
    await repositorio.obtenerReportes();

    await repositorio.borrarTodos();

    expect(await dao.contar(), 0);
  });
}
