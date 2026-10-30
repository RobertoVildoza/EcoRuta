import 'reporte.dart';

// MODELO: las métricas que pidió el municipio.
//
// Son las cuatro de la segunda respuesta de la clienta: reportes por mes,
// porcentaje resuelto, tiempo promedio de resolución por tipo y reportes
// por zona.
//
// Dart puro, sin Flutter: se calcula y se prueba sin levantar ninguna
// pantalla. El cálculo vive acá y no en el ViewModel porque no depende de
// la interfaz: es una regla del dominio.

class Metricas {
  const Metricas._({
    required this.total,
    required this.resueltos,
    required this.promedioDeDias,
    required this.porMes,
    required this.porZona,
    required this.promedioPorCategoria,
  });

  /// Calcula todas las métricas en una sola pasada por la lista.
  factory Metricas.de(List<Reporte> reportes) {
    final Map<String, int> porMes = {};
    final Map<String, int> porZona = {};
    final Map<String, List<int>> diasPorCategoria = {};
    int resueltos = 0;

    for (final Reporte reporte in reportes) {
      porMes.update(_mes(reporte.fechaAlta), _sumarUno, ifAbsent: _uno);
      porZona.update(reporte.zona, _sumarUno, ifAbsent: _uno);
      if (reporte.estaResuelto) resueltos++;

      final int? dias = reporte.diasHastaResolver;
      if (dias == null) continue; // sigue abierto: no aporta al promedio
      diasPorCategoria.putIfAbsent(reporte.categoria, _listaVacia).add(dias);
    }

    final List<int> todosLosDias = [
      for (final List<int> dias in diasPorCategoria.values) ...dias,
    ];

    return Metricas._(
      total: reportes.length,
      resueltos: resueltos,
      promedioDeDias: _promedio(todosLosDias),
      porMes: Map.unmodifiable(porMes),
      porZona: Map.unmodifiable(porZona),
      promedioPorCategoria: Map.unmodifiable({
        for (final MapEntry<String, List<int>> par in diasPorCategoria.entries)
          par.key: _promedioDe(par.value),
      }),
    );
  }

  /// Cuántos reportes hay en total.
  final int total;

  /// Cuántos están resueltos.
  final int resueltos;

  /// Días promedio hasta resolver, o `null` si todavía no se resolvió
  /// ninguno. `null` y no 0: son cosas distintas y el cartel lo dice.
  final double? promedioDeDias;

  /// Cuántos reportes se cargaron en cada mes, con la clave "2026-10".
  final Map<String, int> porMes;

  /// Cuántos reportes hay en cada zona.
  final Map<String, int> porZona;

  /// Días promedio hasta resolver, por tipo de incidente.
  final Map<String, double> promedioPorCategoria;

  /// Cuántos siguen sin resolver.
  int get sinResolver => total - resueltos;

  /// Qué porcentaje está resuelto, de 0 a 100.
  ///
  /// Con la lista vacía devuelve 0 y no una división por cero.
  double get porcentajeResuelto {
    if (total == 0) return 0;
    return resueltos * 100 / total;
  }

  bool get hayDatos => total > 0;

  bool get hayPromedio => promedioDeDias != null;
}

int _sumarUno(int cuantos) => cuantos + 1;

int _uno() => 1;

List<int> _listaVacia() => [];

String _mes(DateTime fecha) {
  final String mes = fecha.month.toString().padLeft(2, '0');
  return '${fecha.year}-$mes';
}

/// El promedio de una lista, o `null` si está vacía.
double? _promedio(List<int> numeros) {
  if (numeros.isEmpty) return null;
  return _promedioDe(numeros);
}

/// El promedio de una lista que ya se sabe que tiene elementos.
double _promedioDe(List<int> numeros) {
  int suma = 0;
  for (final int numero in numeros) {
    suma += numero;
  }
  return suma / numeros.length;
}
