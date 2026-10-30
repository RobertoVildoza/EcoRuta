// Dónde queda Mendoza, para el mapa.
//
// Hasta la versión anterior este archivo se llamaba `area_mapa.dart` y
// tenía la cuenta para pasar de una coordenada a un píxel adentro de una
// imagen dibujada a mano. Esa cuenta ahora la hace flutter_map, así que
// de todo aquello quedan solo cuatro números: dónde centrar el mapa y
// hasta dónde dejar que el vecino se aleje o se acerque.
//
// Que el archivo se haya podido reducir a esto es la señal de que la
// conversión estaba bien aislada: no había una sola cuenta de píxeles
// desparramada por las pantallas.

/// El centro del microcentro de Mendoza, donde arranca el mapa.
const double latitudCentroMendoza = -32.8895;
const double longitudCentroMendoza = -68.8458;

/// Acercamiento inicial: entran unas veinte cuadras a la redonda.
const double zoomInicial = 14.5;

/// Hasta dónde se puede alejar.
///
/// Más lejos que esto ya no se ve la ciudad sino la provincia, y el mapa
/// deja de servir para lo que sirve.
const double zoomMinimo = 11;

/// Hasta dónde se puede acercar.
///
/// OpenStreetMap tiene imágenes hasta el nivel 19. Pedir más alto no da
/// más detalle: estira la misma imagen y se ve borrosa.
const double zoomMaximo = 18;
