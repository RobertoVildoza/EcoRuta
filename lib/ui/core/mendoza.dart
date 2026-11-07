// Dónde centrar el mapa y hasta dónde alejar o acercar.
// Antes (area_mapa.dart) hacía la cuenta coordenada→píxel; ahora la hace
// flutter_map.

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
