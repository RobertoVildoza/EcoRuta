import 'dart:math';

// Cuánto hay entre dos coordenadas, en metros.
//
// Dart puro, sin Flutter: se prueba como cualquier función.

/// Cuántos metros tiene un grado de latitud.
///
/// Es casi constante en todo el planeta, porque los meridianos son
/// círculos del mismo tamaño.
const double _metrosPorGradoDeLatitud = 111320;

/// La distancia entre dos puntos, en metros.
///
/// Usa la aproximación plana: se trata el pedazo de mundo como si fuera
/// una hoja de papel. A las distancias que nos importan —cuadras— el
/// error es de centímetros, y la fórmula se entiende de un vistazo.
/// Para distancias de cientos de kilómetros habría que usar Haversine,
/// que tiene en cuenta la curvatura.
///
/// La corrección que sí hace falta es la de la longitud: los meridianos
/// se juntan hacia los polos, así que un grado de longitud mide menos
/// cuanto más lejos del ecuador. En Mendoza, alrededor de 93 km en lugar
/// de 111. Sin esa corrección, un punto a 100 metros al este parecería
/// estar a 120.
double distanciaEnMetros({
  required double latitud1,
  required double longitud1,
  required double latitud2,
  required double longitud2,
}) {
  final double metrosPorGradoDeLongitud =
      _metrosPorGradoDeLatitud * cos(_enRadianes(latitud1));

  final double norteSur = (latitud1 - latitud2) * _metrosPorGradoDeLatitud;
  final double esteOeste = (longitud1 - longitud2) * metrosPorGradoDeLongitud;

  return sqrt(norteSur * norteSur + esteOeste * esteOeste);
}

double _enRadianes(double grados) => grados * pi / 180;
