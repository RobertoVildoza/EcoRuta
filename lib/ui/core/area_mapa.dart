// Cómo se ubica una coordenada real dentro del rectángulo del mapa.
//
// Los puntos ahora tienen latitud y longitud de verdad, pero el mapa
// todavía es una imagen: hay que traducir de coordenadas a una posición
// dentro del rectángulo que ocupa esa imagen.
//
// Es matemática pura, sin Flutter, así que se prueba sin levantar una
// pantalla. Cuando entre el mapa real, este archivo desaparece: el mapa
// recibe la latitud y la longitud directamente y la proyección la hace
// él. Que se vaya de un solo archivo es justamente la idea.

/// El pedazo de mundo que muestra el mapa.
class AreaDelMapa {
  const AreaDelMapa({
    required this.norte,
    required this.sur,
    required this.oeste,
    required this.este,
  });

  /// Latitud del borde superior (la menos negativa en el hemisferio sur).
  final double norte;

  /// Latitud del borde inferior.
  final double sur;

  /// Longitud del borde izquierdo.
  final double oeste;

  /// Longitud del borde derecho.
  final double este;

  double get alto => norte - sur;

  double get ancho => este - oeste;

  /// Dónde cae [longitud] de izquierda a derecha, de 0 a 1.
  double proporcionX(double longitud) =>
      _entreCeroYUno((longitud - oeste) / ancho);

  /// Dónde cae [latitud] de arriba hacia abajo, de 0 a 1.
  ///
  /// Se invierte respecto de la latitud: en pantalla el 0 es arriba, y
  /// arriba es el norte.
  double proporcionY(double latitud) =>
      _entreCeroYUno((norte - latitud) / alto);

  /// Si la coordenada cae adentro del área que se está mostrando.
  bool contiene({required double latitud, required double longitud}) {
    return latitud <= norte &&
        latitud >= sur &&
        longitud >= oeste &&
        longitud <= este;
  }

  /// Un punto fuera del área se pega al borde en lugar de dibujarse
  /// afuera de la pantalla.
  static double _entreCeroYUno(double valor) => valor.clamp(0.0, 1.0);
}

/// El microcentro de Mendoza, que es lo que muestra el mapa por ahora.
///
/// Cubre desde Las Heras hasta Godoy Cruz de norte a sur, y el ancho de
/// la ciudad de este a oeste. Cuando entre el mapa real, esto pasa a ser
/// el encuadre inicial en lugar de una proyección.
const AreaDelMapa areaDeMendoza = AreaDelMapa(
  norte: -32.875,
  sur: -32.920,
  oeste: -68.860,
  este: -68.830,
);

/// El centro del área, que es donde arranca el mapa.
const double latitudCentroMendoza = -32.8895;
const double longitudCentroMendoza = -68.8458;
