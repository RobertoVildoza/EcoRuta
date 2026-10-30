// Las medidas que deciden el diseño, en un solo lugar.
//
// Son anchos de VENTANA, no de dispositivo: la app puede estar en una
// ventana chica de una pantalla grande (multiventana, web, escritorio),
// así que preguntar "¿es tablet?" daría la respuesta equivocada.
//
// El valor de 600 es el primer breakpoint de Material 3.

/// Desde este ancho la navegación pasa de barra abajo a riel al costado.
const double anchoDeRiel = 600;

/// Ancho máximo que ocupa el contenido de una lista.
///
/// Sin esto, en una ventana ancha cada fila se estira de punta a punta y
/// el ojo pierde el renglón.
const double anchoMaximoDeContenido = 840;

/// Ancho máximo de cada tarjeta de métricas.
///
/// Se lo pasamos al GridView y Flutter calcula cuántas columnas entran.
const double anchoMaximoDeTarjeta = 240;
