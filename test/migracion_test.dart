import 'dart:typed_data';

import 'package:ecoruta/data/db/base_ecoruta.dart';
import 'package:ecoruta/data/db/punto_dao.dart';
import 'package:ecoruta/data/db/reporte_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

// Las migraciones del esquema.
//
// Son las únicas pruebas que necesitan un archivo de verdad y no una
// base en memoria: cada vez que se abre `inMemoryDatabasePath` se
// arranca de cero, y una migración justamente consiste en volver a
// abrir una base que ya existía.

/// La tabla de puntos de la versión 1, cuando eran proporciones sobre
/// una imagen en lugar de coordenadas.
const String sqlPuntosVersion1 = '''
CREATE TABLE puntos (
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  tipo       TEXT    NOT NULL,
  titulo     TEXT    NOT NULL,
  detalle    TEXT    NOT NULL,
  x          REAL    NOT NULL,
  y          REAL    NOT NULL,
  programado INTEGER NOT NULL
)
''';

/// La tabla de reportes de las versiones 1 y 2, sin coordenadas.
const String sqlReportesHastaVersion2 = '''
CREATE TABLE reportes (
  id               TEXT    PRIMARY KEY,
  titulo           TEXT    NOT NULL,
  direccion        TEXT    NOT NULL,
  categoria        TEXT    NOT NULL,
  estado           TEXT    NOT NULL,
  numero           TEXT    NOT NULL,
  fecha_alta       INTEGER NOT NULL,
  fecha_resolucion INTEGER,
  zona             TEXT    NOT NULL,
  descripcion      TEXT    NOT NULL DEFAULT '',
  motivo_baja      TEXT    NOT NULL DEFAULT ''
)
''';

/// La tabla de reportes de la versión 3: con coordenadas y sin foto.
const String sqlReportesVersion3 = '''
CREATE TABLE reportes (
  id               TEXT    PRIMARY KEY,
  titulo           TEXT    NOT NULL,
  direccion        TEXT    NOT NULL,
  categoria        TEXT    NOT NULL,
  estado           TEXT    NOT NULL,
  numero           TEXT    NOT NULL,
  fecha_alta       INTEGER NOT NULL,
  fecha_resolucion INTEGER,
  latitud          REAL,
  longitud         REAL,
  zona             TEXT    NOT NULL,
  descripcion      TEXT    NOT NULL DEFAULT '',
  motivo_baja      TEXT    NOT NULL DEFAULT ''
)
''';

void main() {
  setUpAll(sqfliteFfiInit);

  /// Deja un teléfono "con la app vieja instalada", en la [version] que
  /// se le pida, con un reporte del vecino adentro.
  Future<void> crearBaseVieja(String ruta, {required int version}) async {
    final Database vieja = await databaseFactoryFfi.openDatabase(
      ruta,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (db, _) async {
          await db.execute(
            version >= 3 ? sqlReportesVersion3 : sqlReportesHastaVersion2,
          );
          await db.execute(version == 1 ? sqlPuntosVersion1 : sqlCrearPuntos);
        },
      ),
    );

    await vieja.insert('reportes', {
      'id': 'mio',
      'titulo': 'Un problema',
      'direccion': 'Calle falsa 123',
      'categoria': 'Semáforo roto',
      'estado': 'recibido',
      'numero': '1000',
      'fecha_alta': DateTime(2026, 10, 1).millisecondsSinceEpoch,
      'zona': 'Microcentro',
      if (version >= 3) ...{'latitud': -32.89, 'longitud': -68.84},
    });

    if (version == 1) {
      await vieja.insert('puntos', {
        'tipo': 'corte',
        'titulo': 'Un corte viejo',
        'detalle': '',
        'x': 0.5,
        'y': 0.5,
        'programado': 0,
      });
    }

    await vieja.close();
  }

  group('de la versión 1 a la actual', () {
    test('no se lleva puestos los reportes del vecino', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 1);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // Esto es lo que de verdad importa: lo que cargó la persona sigue
      // ahí. Una migración que borra los datos del usuario es el error
      // clásico, y no se nota hasta que ya está publicada.
      final reportes = await ReporteDao(base).obtenerTodos();
      expect(reportes.length, 1);
      expect(reportes.first.id, 'mio');

      await base.close();
    });

    test('la tabla de puntos queda con el esquema nuevo', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 1);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // Antes de la migración, esta consulta daría "no such column".
      final nombres = await _columnas(base, 'puntos');

      expect(nombres, contains('latitud'));
      expect(nombres, contains('longitud'));
      expect(nombres, isNot(contains('x')));

      await base.close();
    });

    test('los puntos viejos se descartan y se vuelven a pedir', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 1);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // El punto viejo no se convierte: no hay forma de sacar una
      // coordenada real de una proporción sobre una imagen. Y está bien
      // tirarlo, porque es una copia de lo que manda el municipio.
      expect(await PuntoDao(base).contar(), 0);

      await base.close();
    });

    test('corre los dos pasos, no solo el último', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 1);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // Un teléfono que venía de la 1 tiene que pasar por la 2 Y por la
      // 3. Por eso los pasos van en `if` separados y no en un `else`.
      expect(await _columnas(base, 'puntos'), contains('latitud'));
      expect(await _columnas(base, 'reportes'), contains('latitud'));

      await base.close();
    });
  });

  group('de la versión 2 a la 3', () {
    test('agrega las coordenadas sin tocar las filas', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 2);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // ALTER TABLE ADD COLUMN deja las filas donde estaban: el reporte
      // sigue ahí y la columna nueva queda en NULL.
      final reportes = await ReporteDao(base).obtenerTodos();
      expect(reportes.length, 1);
      expect(reportes.first.id, 'mio');
      expect(reportes.first.latitud, isNull);
      expect(reportes.first.tieneUbicacion, isFalse);

      await base.close();
    });
  });

  group('de la versión 3 a la 4', () {
    test('agrega la columna de la foto', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 3);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      expect(await _columnas(base, 'reportes'), contains('foto'));

      await base.close();
    });

    test('los reportes del vecino siguen ahí, con sus datos', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 3);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // Es la prueba de que la migración es ADD COLUMN y no un DROP: lo
      // que cargó la persona, con su coordenada, sigue donde estaba.
      final reportes = await ReporteDao(base).obtenerTodos();
      expect(reportes.length, 1);
      expect(reportes.first.id, 'mio');
      expect(reportes.first.direccion, 'Calle falsa 123');
      expect(reportes.first.latitud, -32.89);
      expect(reportes.first.longitud, -68.84);
      expect(reportes.first.foto, isNull);

      await base.close();
    });

    test('un reporte viejo admite una foto después', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 3);
      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);
      final dao = ReporteDao(base);

      await dao.guardar(reporteDePrueba(id: 'nuevo', foto: Uint8List(4)));

      final nuevo = (await dao.obtenerTodos()).firstWhere(
        (r) => r.id == 'nuevo',
      );
      expect(nuevo.foto, Uint8List(4));

      await base.close();
    });

    test('desde la versión 2 corre el paso 3 y el 4', () async {
      final String ruta = await rutaTemporalDeBase();
      await crearBaseVieja(ruta, version: 2);

      final Database base = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

      // Si el paso 4 fuera un `else` del 3, un teléfono que viene de la 2
      // quedaría sin la columna.
      final columnas = await _columnas(base, 'reportes');
      expect(columnas, contains('latitud'));
      expect(columnas, contains('foto'));

      await base.close();
    });
  });

  test('abrir dos veces la base nueva no rompe nada', () async {
    final String ruta = await rutaTemporalDeBase();

    final Database primera = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);
    await ReporteDao(primera).guardar(reporteDePrueba(id: 'mio'));
    await primera.close();

    // La segunda apertura no dispara ni onCreate ni onUpgrade: la
    // versión ya coincide.
    final Database segunda = await abrirBaseEcoRuta(databaseFactoryFfi, ruta);

    expect((await ReporteDao(segunda).obtenerTodos()).length, 1);

    await segunda.close();
  });
}

/// Los nombres de las columnas de [tabla], para poder verificar el
/// esquema después de una migración.
Future<Set<String>> _columnas(Database base, String tabla) async {
  final filas = await base.rawQuery('PRAGMA table_info($tabla)');
  return filas.map((c) => c['name'] as String).toSet();
}
