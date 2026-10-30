import 'distancia.dart';
import 'models/punto.dart';
import 'models/reporte.dart';

// DETECCIÓN DE PARECIDOS
//
// La clienta aprobó dos cosas que en el fondo son la misma: detectar
// duplicados, y un límite para que un mismo vecino no cargue el mismo
// caso diez veces. Las dos se resuelven con una sola pregunta: ¿ya hay
// un reporte de esto, acá, hace poco?
//
// Lo que cambia es de quién es ese reporte, y por eso hay dos
// respuestas posibles.
//
// Es Dart puro: no sabe de pantallas ni de la base, recibe las listas y
// contesta. Por eso se prueba sin levantar nada.

/// Algo parecido a lo que el vecino está por cargar.
///
/// `sealed` obliga al `switch` de la pantalla a cubrir los dos casos, y
/// si mañana aparece un tercero el compilador marca dónde falta.
sealed class Parecido {
  const Parecido();
}

/// El propio vecino ya cargó esto hace poco.
///
/// Es el "enfriamiento": en lugar de un tope de N reportes por día, que
/// castigaría al vecino que ve tres cosas distintas, lo que se limita es
/// repetir el MISMO caso. Que alguien reporte cinco problemas reales en
/// una tarde es exactamente lo que queremos.
class YaLoReportaste extends Parecido {
  const YaLoReportaste(this.reporte);

  final Reporte reporte;
}

/// Ya hay un reporte de otro vecino en ese lugar.
///
/// Acá no corresponde bloquear sino ofrecer sumarse: tres vecinos
/// reportando el mismo pozo es información más valiosa para el municipio
/// que uno solo, y le ahorra cerrar duplicados a mano.
class LoReportoOtroVecino extends Parecido {
  const LoReportoOtroVecino(this.punto);

  final Punto punto;
}

class DetectorDeParecidos {
  const DetectorDeParecidos({
    this.radioEnMetros = 120,
    this.enfriamiento = const Duration(hours: 12),
  });

  /// Qué tan cerca tiene que estar para contar como el mismo caso.
  ///
  /// 120 metros es alrededor de una cuadra y media: un pozo reportado
  /// desde la esquina de enfrente es el mismo pozo.
  final double radioEnMetros;

  /// Cuánto tiene que pasar para que reportar lo mismo vuelva a tener
  /// sentido.
  final Duration enfriamiento;

  /// Qué hay parecido a [nuevo], o `null` si no hay nada.
  ///
  /// Mira primero los reportes propios, porque esa respuesta es más
  /// específica: no es lo mismo "ya lo reportaste vos" que "lo reportó
  /// alguien".
  Parecido? buscar({
    required Reporte nuevo,
    required List<Reporte> propios,
    required List<Punto> puntos,
    required DateTime ahora,
  }) {
    final Reporte? mio = _buscarEntreLosPropios(nuevo, propios, ahora);
    if (mio != null) return YaLoReportaste(mio);

    final Punto? ajeno = _buscarEntreLosPuntos(nuevo, puntos);
    if (ajeno != null) return LoReportoOtroVecino(ajeno);

    return null;
  }

  Reporte? _buscarEntreLosPropios(
    Reporte nuevo,
    List<Reporte> propios,
    DateTime ahora,
  ) {
    for (final Reporte viejo in propios) {
      if (viejo.id == nuevo.id) continue; // no se compara consigo mismo
      if (viejo.categoria != nuevo.categoria) continue;

      // Un reporte ya resuelto o dado de baja no bloquea nada: si el
      // pozo volvió a aparecer, el vecino tiene que poder avisar.
      if (!viejo.estaPendiente) continue;

      if (ahora.difference(viejo.fechaAlta) > enfriamiento) continue;
      if (!_estanCerca(nuevo, viejo.latitud, viejo.longitud)) continue;

      return viejo;
    }
    return null;
  }

  Punto? _buscarEntreLosPuntos(Reporte nuevo, List<Punto> puntos) {
    for (final Punto punto in puntos) {
      // Solo los reportes de otros vecinos: un corte o una obra que
      // informó el municipio no es un duplicado de nada.
      if (!punto.esDeVecino) continue;

      // Los puntos de vecinos llevan el tipo de problema como título.
      // Cuando haya servidor va a venir la categoría en un campo propio
      // y esta comparación se vuelve directa.
      if (punto.titulo != nuevo.categoria) continue;

      if (!_estanCerca(nuevo, punto.latitud, punto.longitud)) continue;

      return punto;
    }
    return null;
  }

  /// Si [nuevo] cae dentro del radio de esa coordenada.
  ///
  /// Sin ubicación no hay forma de comparar: dos direcciones escritas a
  /// mano —"Mitre 450" y "mitre al 450"— no se parecen en nada para una
  /// computadora. Mientras no haya GPS, esto devuelve `false` y la app
  /// no molesta a nadie con un aviso que no puede sostener.
  bool _estanCerca(Reporte nuevo, double? latitud, double? longitud) {
    if (!nuevo.tieneUbicacion || latitud == null || longitud == null) {
      return false;
    }

    final double metros = distanciaEnMetros(
      latitud1: nuevo.latitud!,
      longitud1: nuevo.longitud!,
      latitud2: latitud,
      longitud2: longitud,
    );
    return metros <= radioEnMetros;
  }
}
