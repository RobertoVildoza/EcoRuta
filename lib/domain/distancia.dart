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
/// Aproximación plana: a escala de cuadras el error es de centímetros (a
/// cientos de km habría que usar Haversine).
///
/// La longitud se corrige: en Mendoza un grado mide ~93 km, no 111; sin
/// eso, 100 m al este parecerían 120.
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
