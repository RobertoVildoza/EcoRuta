import 'package:sqflite/sqflite.dart';

import '../../domain/models/reporte.dart';

// DAO (Data Access Object) de la tabla `reportes`.
//
// Todo el SQL de los reportes vive acá y en ningún otro lado: ninguna
// pantalla ni ningún ViewModel escribe una consulta. El repositorio le
// pide datos a este DAO igual que se los pide al servicio.
//
// Recibe la base por constructor: la app le pasa la del teléfono y las
// pruebas, una en memoria.

class ReporteDao {
  ReporteDao(this._db);

  static const String tabla = 'reportes';

  final Database _db;

  /// Todos los reportes, del más nuevo al más viejo.
  Future<List<Reporte>> obtenerTodos() async {
    final List<Map<String, Object?>> filas = await _db.query(
      tabla,
      orderBy: 'fecha_alta DESC',
    );
    return filas.map(Reporte.desdeFila).toList();
  }

  Future<int> contar() async {
    final List<Map<String, Object?>> filas = await _db.rawQuery(
      'SELECT COUNT(*) FROM $tabla',
    );
    return Sqflite.firstIntValue(filas) ?? 0;
  }

  /// Guarda un reporte. Si ya existía uno con ese id, lo reemplaza.
  Future<void> guardar(Reporte reporte) async {
    await _db.insert(
      tabla,
      reporte.aFila(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Reemplaza el contenido de la tabla por [reportes].
  ///
  /// Se usa cuando llega la lista del municipio. Va en un `batch` para
  /// que las escrituras salgan todas juntas en lugar de una por una.
  Future<void> guardarTodos(List<Reporte> reportes) async {
    final Batch lote = _db.batch();
    lote.delete(tabla);
    for (final Reporte reporte in reportes) {
      lote.insert(tabla, reporte.aFila());
    }
    await lote.commit(noResult: true);
  }

  /// Actualiza el estado de un reporte y, si corresponde, su número y su
  /// fecha de resolución.
  ///
  /// El id viaja en `whereArgs` y no pegado adentro del SQL: así SQLite
  /// lo recibe como dato y nunca como código. Pegarlo sería una puerta
  /// abierta a la inyección SQL.
  Future<void> actualizarEstado(Reporte reporte) async {
    await _db.update(
      tabla,
      {
        'estado': reporte.estado.name,
        'numero': reporte.numero,
        'fecha_resolucion': reporte.fechaResolucion?.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [reporte.id],
    );
  }

  /// Vacía la tabla.
  ///
  /// Sin `where`, `delete` borra TODAS las filas. Acá es lo que
  /// queremos; en cualquier otro caso, revisar dos veces el `where`.
  Future<void> borrarTodos() async {
    await _db.delete(tabla);
  }
}
