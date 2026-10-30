import 'package:sqflite/sqflite.dart';

import '../../domain/models/punto.dart';

// DAO de la tabla `puntos`: la copia local de lo último que mandó el
// municipio para el mapa.
//
// Es una caché en disco, no la fuente de verdad: el municipio sigue
// siendo el que manda. Sirve para que el vecino vea algo cuando abre la
// app sin señal, en vez de una pantalla de error.

class PuntoDao {
  PuntoDao(this._db);

  static const String tabla = 'puntos';

  final Database _db;

  Future<List<Punto>> obtenerTodos() async {
    final List<Map<String, Object?>> filas = await _db.query(tabla);
    return filas.map(Punto.desdeFila).toList();
  }

  Future<int> contar() async {
    final List<Map<String, Object?>> filas = await _db.rawQuery(
      'SELECT COUNT(*) FROM $tabla',
    );
    return Sqflite.firstIntValue(filas) ?? 0;
  }

  /// Reemplaza la copia local por [puntos].
  ///
  /// Los puntos no tienen un id propio que venga del municipio, así que
  /// no tiene sentido actualizarlos uno por uno: se borra todo y se
  /// vuelve a escribir lo que llegó.
  Future<void> guardarTodos(List<Punto> puntos) async {
    final Batch lote = _db.batch();
    lote.delete(tabla);
    for (final Punto punto in puntos) {
      lote.insert(tabla, punto.aFila());
    }
    await lote.commit(noResult: true);
  }

  Future<void> borrarTodos() async {
    await _db.delete(tabla);
  }
}
