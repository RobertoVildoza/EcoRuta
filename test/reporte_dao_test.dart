import 'package:ecoruta/data/db/punto_dao.dart';
import 'package:ecoruta/data/db/reporte_dao.dart';
import 'package:ecoruta/domain/models/punto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

// Pruebas de la base local, corriendo en la PC y sin emulador.
//
// Una prueba que usara el plugin real fallaría con MissingPluginException:
// en `flutter test` no hay un teléfono del otro lado. Con
// sqflite_common_ffi y una base en memoria corre igual, y funciona porque
// el DAO recibe la base por constructor en lugar de crearla adentro.

void main() {
  late Database base;

  setUp(() async => base = await baseEnMemoria());
  tearDown(() async => base.close());

  group('ReporteDao', () {
    test('guarda un reporte y lo vuelve a leer igual', () async {
      final dao = ReporteDao(base);
      final original = reporteDePrueba(
        id: 'abc',
        fechaAlta: DateTime(2026, 10, 5, 9, 30),
      );

      await dao.guardar(original);
      final leidos = await dao.obtenerTodos();

      expect(leidos.length, 1);
      expect(leidos.first.id, 'abc');
      expect(leidos.first.categoria, original.categoria);
      // La fecha vuelve a ser un DateTime aunque en la tabla sea un int.
      expect(leidos.first.fechaAlta, DateTime(2026, 10, 5, 9, 30));
      // Y el estado vuelve a ser el valor del enum, no el texto.
      expect(leidos.first.estado, EstadoReporte.recibido);
    });

    test('guardar dos veces el mismo id reemplaza, no duplica', () async {
      final dao = ReporteDao(base);
      await dao.guardar(reporteDePrueba(id: 'abc'));
      await dao.guardar(reporteDePrueba(id: 'abc', categoria: 'Otro'));

      expect(await dao.contar(), 1);
      expect((await dao.obtenerTodos()).first.categoria, 'Otro');
    });

    test('los devuelve del más nuevo al más viejo', () async {
      final dao = ReporteDao(base);
      await dao.guardar(
        reporteDePrueba(id: 'viejo', fechaAlta: DateTime(2026, 1, 1)),
      );
      await dao.guardar(
        reporteDePrueba(id: 'nuevo', fechaAlta: DateTime(2026, 10, 1)),
      );

      final leidos = await dao.obtenerTodos();

      expect(leidos.first.id, 'nuevo');
      expect(leidos.last.id, 'viejo');
    });

    test('actualizarEstado cambia solo ese reporte', () async {
      final dao = ReporteDao(base);
      await dao.guardar(reporteDePrueba(id: 'a'));
      await dao.guardar(reporteDePrueba(id: 'b'));

      final resuelto = reporteDePrueba(
        id: 'a',
        estado: EstadoReporte.resuelto,
        numero: '1234',
        fechaResolucion: DateTime(2026, 10, 10),
      );
      await dao.actualizarEstado(resuelto);

      final leidos = await dao.obtenerTodos();
      final a = leidos.firstWhere((r) => r.id == 'a');
      final b = leidos.firstWhere((r) => r.id == 'b');

      expect(a.estado, EstadoReporte.resuelto);
      expect(a.numero, '1234');
      expect(a.fechaResolucion, DateTime(2026, 10, 10));
      expect(b.estado, EstadoReporte.recibido);
    });

    test('un reporte sin resolver guarda la fecha en null', () async {
      final dao = ReporteDao(base);
      await dao.guardar(reporteDePrueba(estado: EstadoReporte.enRevision));

      expect((await dao.obtenerTodos()).first.fechaResolucion, isNull);
    });

    test('guardarTodos reemplaza lo que había', () async {
      final dao = ReporteDao(base);
      await dao.guardar(reporteDePrueba(id: 'viejo'));

      await dao.guardarTodos([
        reporteDePrueba(id: 'a'),
        reporteDePrueba(id: 'b'),
      ]);

      final ids = (await dao.obtenerTodos()).map((r) => r.id).toSet();
      expect(ids, {'a', 'b'});
    });

    test('borrarTodos deja la tabla vacía', () async {
      final dao = ReporteDao(base);
      await dao.guardarTodos([reporteDePrueba(id: 'a')]);

      await dao.borrarTodos();

      expect(await dao.contar(), 0);
    });
  });

  group('PuntoDao', () {
    test(
      'el booleano vuelve como booleano y las coordenadas también',
      () async {
        final dao = PuntoDao(base);

        await dao.guardarTodos(const [
          Punto(
            tipo: TipoPunto.obra,
            titulo: 'Mitre al 900',
            detalle: 'empieza el lunes',
            latitud: -32.8905,
            longitud: -68.8490,
            programado: true,
          ),
        ]);

        final leidos = await dao.obtenerTodos();

        expect(leidos.length, 1);
        expect(leidos.first.tipo, TipoPunto.obra);
        // SQLite no tiene booleanos: viajó como 1 y volvió como true.
        expect(leidos.first.programado, isTrue);
        expect(leidos.first.latitud, -32.8905);
        expect(leidos.first.longitud, -68.8490);
      },
    );

    test('una coordenada sin decimales vuelve como double', () async {
      // En SQLite, un REAL sin parte decimal puede volver como int. Por
      // eso el modelo lo lee con `as num` y no con `as double`, que
      // lanzaría una excepción en tiempo de ejecución.
      await base.insert('puntos', {
        'tipo': 'corte',
        'titulo': 'Redondo',
        'detalle': '',
        'latitud': -33,
        'longitud': -69,
        'programado': 0,
      });

      final leidos = await PuntoDao(base).obtenerTodos();

      expect(leidos.first.latitud, -33.0);
      expect(leidos.first.longitud, -69.0);
    });

    test('guardarTodos reemplaza la copia anterior', () async {
      final dao = PuntoDao(base);
      await dao.guardarTodos(const [
        Punto(
          tipo: TipoPunto.corte,
          titulo: 'Viejo',
          detalle: '',
          latitud: -32.89,
          longitud: -68.84,
        ),
      ]);

      await dao.guardarTodos(const [
        Punto(
          tipo: TipoPunto.corte,
          titulo: 'Nuevo',
          detalle: '',
          latitud: -32.88,
          longitud: -68.85,
        ),
      ]);

      final leidos = await dao.obtenerTodos();
      expect(leidos.length, 1);
      expect(leidos.first.titulo, 'Nuevo');
    });
  });
}
