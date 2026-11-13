import 'package:path/path.dart' show join;
import 'package:sqflite/sqflite.dart';

// LA BASE DE DATOS LOCAL
//
// Un solo archivo adentro de la app, sin servidor. Acá vive el esquema
// —las tablas— y la función que abre la base; el SQL de todos los días
// vive en los DAO, al lado.
//
// SQLite tiene muy pocos tipos: INTEGER, REAL, TEXT, BLOB y NULL. No
// tiene booleanos ni fechas, así que hay que decidir cómo guardarlos.
// La decisión está escrita en cada tabla y la conversión, en el modelo
// (`aFila` y `desdeFila`).

/// Versión del esquema.
///
/// - La 1 guardaba los puntos del mapa como proporciones `x` / `y` sobre
///   una imagen.
/// - La 2 los pasó a latitud y longitud reales.
/// - La 3 le agregó latitud y longitud a los reportes, para cuando haya
///   GPS.
/// - La 4 le agregó la foto a los reportes.
///
/// Subir este número es lo que hace que sqflite llame a [_migrar] en los
/// teléfonos que ya tenían la base creada. Sin eso, la app nueva abriría
/// la tabla vieja y aparecería el error "no such column: latitud".
const int versionDelEsquema = 4;

/// Nombre del archivo de la base.
const String nombreDeLaBase = 'ecoruta.db';

/// Los reportes del vecino.
///
/// `fecha_alta` y `fecha_resolucion` van en INTEGER (milisegundos desde
/// 1970) y `estado` en TEXT con el nombre del valor del enum.
///
/// `latitud` y `longitud` admiten NULL: sin permiso de ubicación no hay
/// coordenada, y un 0 sería peor que un nulo.
///
/// `foto` es un BLOB (los bytes de la imagen ya comprimida) y admite NULL:
/// casi ningún reporte la tiene.
const String sqlCrearReportes = '''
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
  motivo_baja      TEXT    NOT NULL DEFAULT '',
  foto             BLOB
)
''';

/// Los cortes, obras y reportes de vecinos que se dibujan en el mapa.
///
/// Es una copia de lo último que mandó el municipio, para poder mostrar
/// el mapa cuando no hay señal. `programado` es un booleano, y como
/// SQLite no los tiene, va en INTEGER con 1 y 0.
const String sqlCrearPuntos = '''
CREATE TABLE puntos (
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  tipo       TEXT    NOT NULL,
  titulo     TEXT    NOT NULL,
  detalle    TEXT    NOT NULL,
  latitud    REAL    NOT NULL,
  longitud   REAL    NOT NULL,
  programado INTEGER NOT NULL
)
''';

/// Abre la base de EcoRuta, la crea la primera vez y la migra si hace
/// falta.
///
/// Recibe la fábrica por parámetro en lugar de usar la global: así la
/// app le pasa la del dispositivo y las pruebas, una en memoria o un
/// archivo temporal, sin cambiar ni una línea de acá.
Future<Database> abrirBaseEcoRuta(DatabaseFactory fabrica, String ruta) {
  return fabrica.openDatabase(
    ruta,
    options: OpenDatabaseOptions(
      version: versionDelEsquema,
      onCreate: _crear,
      onUpgrade: _migrar,
    ),
  );
}

/// Corre UNA sola vez: cuando el archivo de la base todavía no existía.
Future<void> _crear(Database db, int version) async {
  await db.execute(sqlCrearReportes);
  await db.execute(sqlCrearPuntos);
}

/// Corre cuando la app abre una base más vieja que [versionDelEsquema].
///
/// Los pasos van en `if` separados y de menor a mayor, no en un `else`:
/// un teléfono que venía de la versión 1 tiene que correr los dos, y uno
/// que venía de la 2, solo el segundo.
///
/// Las migraciones son de los dos tipos que existen, y conviene ver
/// la diferencia:
///
/// - **Tirar y recrear** sirve para `puntos`, porque es una copia de lo
///   que mandó el municipio. Se pierde, y la próxima vez que haya señal
///   se vuelve a bajar.
/// - **Agregar una columna** es lo que corresponde para `reportes`,
///   porque ahí está lo que cargó la persona. `ALTER TABLE ... ADD
///   COLUMN` deja las filas donde estaban y la columna nueva queda en
///   NULL. Una migración que se lleva puestos los datos del usuario es
///   el error clásico, y no se nota hasta que ya está publicada.
Future<void> _migrar(Database db, int anterior, int nueva) async {
  if (anterior < 2) {
    await db.execute('DROP TABLE IF EXISTS puntos');
    await db.execute(sqlCrearPuntos);
  }
  if (anterior < 3) {
    await db.execute('ALTER TABLE reportes ADD COLUMN latitud REAL');
    await db.execute('ALTER TABLE reportes ADD COLUMN longitud REAL');
  }
  if (anterior < 4) {
    // ADD COLUMN y no DROP: en `reportes` está lo que cargó la persona.
    await db.execute('ALTER TABLE reportes ADD COLUMN foto BLOB');
  }
}

/// La ruta del archivo de la base en este dispositivo.
///
/// `join` viene del paquete `path` y usa el separador que corresponde a
/// cada sistema.
Future<String> rutaDeLaBase(DatabaseFactory fabrica) async {
  return join(await fabrica.getDatabasesPath(), nombreDeLaBase);
}
