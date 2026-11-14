import 'dart:typed_data';

import 'package:ecoruta/data/db/reporte_dao.dart';
import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/nuevo_reporte/view_models/nuevo_reporte_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

// La foto del reporte: cómo se guarda, cómo viaja y cómo sobrevive a que
// el municipio reconozca el reporte.

/// Con ceros y 255 a propósito: son los bytes que un texto estropearía y
/// un BLOB tiene que devolver tal cual.
final Uint8List _bytes = Uint8List.fromList([137, 80, 78, 71, 0, 255, 128, 0]);

void main() {
  late Database base;

  setUp(() async => base = await baseEnMemoria());
  tearDown(() async => base.close());

  group('Reporte', () {
    test('copiarCon conserva la foto', () {
      final original = reporteDePrueba(foto: _bytes);

      final copia = original.copiarCon(estado: EstadoReporte.resuelto);

      // Cada cambio de estado pasa por copiarCon: sin esto, la foto se
      // perdería la primera vez que el municipio mueve el reporte.
      expect(copia.foto, _bytes);
    });

    test('un reporte del municipio no trae foto', () {
      final reporte = Reporte.desdeJson({
        'id': 'a',
        'titulo': 'Pozo',
        'direccion': 'Mitre 100',
        'categoria': 'Pozo o bache',
        'estado': 'recibido',
        'numero': '1000',
        'fecha_alta': '2026-10-01T10:00:00',
        'zona': 'Microcentro',
      });

      expect(reporte.foto, isNull);
      expect(reporte.tieneFoto, isFalse);
    });
  });

  group('ReporteDao', () {
    test('la foto vuelve igual que como se guardó', () async {
      final dao = ReporteDao(base);

      await dao.guardar(reporteDePrueba(id: 'con-foto', foto: _bytes));

      final leido = (await dao.obtenerTodos()).single;
      expect(leido.foto, _bytes);
    });

    test('un reporte sin foto vuelve sin foto', () async {
      final dao = ReporteDao(base);

      await dao.guardar(reporteDePrueba(id: 'sin-foto'));

      expect((await dao.obtenerTodos()).single.foto, isNull);
    });

    test('guardarTodos también guarda la foto', () async {
      final dao = ReporteDao(base);

      await dao.guardarTodos([reporteDePrueba(foto: _bytes)]);

      expect((await dao.obtenerTodos()).single.foto, _bytes);
    });

    test('actualizar el estado no toca la foto', () async {
      final dao = ReporteDao(base);
      final reporte = reporteDePrueba(foto: _bytes);
      await dao.guardar(reporte);

      await dao.actualizarEstado(
        reporte.copiarCon(estado: EstadoReporte.derivado, numero: '2000'),
      );

      final leido = (await dao.obtenerTodos()).single;
      expect(leido.estado, EstadoReporte.derivado);
      expect(leido.foto, _bytes);
    });
  });

  group('el merge con la respuesta del municipio', () {
    // ServicioFalso devuelve un reporte 'r1' sin foto, como el municipio
    // de verdad.
    test(
      'conserva la foto local cuando la versión nueva no trae una',
      () async {
        final dao = ReporteDao(base);
        await dao.guardarTodos([reporteDePrueba(id: 'r1', foto: _bytes)]);
        final repositorio = ReporteRepositoryRemoto(
          ServicioFalso(),
          reporteDao: dao,
        );

        await repositorio.refrescar();

        final enCache = (await repositorio.obtenerReportes()).single;
        expect(enCache.foto, _bytes);
        // Y también en la base: si no, se perdería al cerrar la app.
        expect((await dao.obtenerTodos()).single.foto, _bytes);
      },
    );

    test('no le inventa una foto a un reporte que no la tenía', () async {
      final dao = ReporteDao(base);
      await dao.guardarTodos([reporteDePrueba(id: 'r1')]);
      final repositorio = ReporteRepositoryRemoto(
        ServicioFalso(),
        reporteDao: dao,
      );

      await repositorio.refrescar();

      expect((await repositorio.obtenerReportes()).single.foto, isNull);
    });

    test('la foto de un reporte propio no se la lleva otro id', () async {
      final dao = ReporteDao(base);
      await dao.guardarTodos([reporteDePrueba(id: 'mio', foto: _bytes)]);
      final repositorio = ReporteRepositoryRemoto(
        ServicioFalso(),
        reporteDao: dao,
      );

      await repositorio.refrescar();

      final reportes = await repositorio.obtenerReportes();
      expect(reportes.firstWhere((r) => r.id == 'mio').foto, _bytes);
      expect(reportes.firstWhere((r) => r.id == 'r1').foto, isNull);
    });
  });

  group('NuevoReporteViewModel', () {
    test('el reporte que arma lleva la foto sacada', () async {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
        preferencias: preferenciasEnMemoria(),
      );
      await vm.habilitarCamara();
      await vm.sacarFoto();
      vm.elegirTipo(tiposDeIncidente.first);

      final reporte = vm.crearReporte(direccion: 'Mitre 100', comentario: '');

      expect(reporte.foto, vm.foto);
      expect(reporte.tieneFoto, isTrue);

      vm.dispose();
    });

    test('sin foto, el reporte sale sin foto', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
      );
      vm.elegirTipo(tiposDeIncidente.first);

      final reporte = vm.crearReporte(direccion: 'Mitre 100', comentario: '');

      expect(reporte.foto, isNull);

      vm.dispose();
    });
  });
}
