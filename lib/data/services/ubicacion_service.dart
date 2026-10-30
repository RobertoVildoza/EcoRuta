import 'package:flutter/foundation.dart';

// UBICACIÓN
//
// Pedirle al teléfono dónde está parado el vecino. Es el servicio con
// más formas de salir mal de toda la app, y por eso el que más conviene
// modelar con cuidado: el permiso puede estar negado, puede estar negado
// para siempre, el GPS puede estar apagado aunque el permiso esté dado,
// y la primera lectura bajo techo puede no llegar nunca.
//
// Igual que con las notificaciones y la conectividad, el ViewModel
// depende de la clase abstracta y no del plugin. Eso es lo que permite
// probar los cuatro casos malos sin conseguir cuatro teléfonos.

/// Cuánto esperamos antes de rendirnos.
///
/// Sin un límite, el vecino se queda mirando un cartel que no se va. Con
/// uno, a los ocho segundos le decimos qué pasó y le dejamos escribir la
/// dirección a mano.
const Duration limiteDeEspera = Duration(seconds: 8);

/// Qué pasó cuando le pedimos la ubicación al teléfono.
///
/// Es una clase `sealed`: las únicas respuestas posibles son las de este
/// archivo, y el compilador obliga a que un `switch` las cubra todas. Si
/// mañana aparece un caso nuevo, el análisis estático marca cada lugar
/// que quedó incompleto en vez de fallar callado en el teléfono.
sealed class ResultadoDeUbicacion {
  const ResultadoDeUbicacion();
}

/// Salió bien y estas son las coordenadas.
class UbicacionObtenida extends ResultadoDeUbicacion {
  const UbicacionObtenida({required this.latitud, required this.longitud});

  final double latitud;
  final double longitud;
}

/// El vecino tiene la ubicación apagada en el teléfono.
///
/// No es lo mismo que el permiso negado: el permiso puede estar dado y
/// el GPS apagado igual. Se arreglan de maneras distintas, así que son
/// dos casos distintos y no uno solo de "no se pudo".
class GpsApagado extends ResultadoDeUbicacion {
  const GpsApagado();
}

/// El vecino dijo que no, pero se le puede volver a preguntar.
class PermisoNegado extends ResultadoDeUbicacion {
  const PermisoNegado();
}

/// El vecino dijo que no de forma definitiva.
///
/// Android deja de mostrar el cuadro después del segundo rechazo y en
/// iOS aparece una sola vez. Desde la app ya no se puede preguntar más:
/// lo único que queda es ofrecerle abrir los ajustes del sistema.
class PermisoNegadoParaSiempre extends ResultadoDeUbicacion {
  const PermisoNegadoParaSiempre();
}

/// El teléfono no contestó dentro del límite.
///
/// Pasa de verdad: bajo techo, o con el GPS recién encendido, la primera
/// lectura puede tardar muchísimo.
class UbicacionTardoDemasiado extends ResultadoDeUbicacion {
  const UbicacionTardoDemasiado();
}

abstract class ServicioDeUbicacion {
  /// Pide la ubicación actual, esperando como mucho [limite].
  ///
  /// Nunca lanza: todos los finales posibles, incluidos los malos, son
  /// un [ResultadoDeUbicacion]. Así quien llama no puede olvidarse de
  /// uno, que es justamente lo que pasa con las excepciones.
  Future<ResultadoDeUbicacion> ubicacionActual({Duration limite});

  /// Abre los ajustes del sistema.
  ///
  /// Es lo único que sirve cuando el vecino negó el permiso para
  /// siempre: desde la app ya no se puede volver a preguntar.
  Future<void> abrirAjustesDelSistema();
}

/// Implementación simulada: devuelve siempre una esquina del microcentro.
///
/// Permite terminar y probar la pantalla sin el plugin instalado, igual
/// que hicimos con las notificaciones y con las tareas en segundo plano.
/// Cuando entre `geolocator`, se agrega la implementación de verdad al
/// lado de esta y se cambia la línea de main.dart que elige cuál usar.
class UbicacionSimulada implements ServicioDeUbicacion {
  const UbicacionSimulada();

  /// Una esquina del microcentro, fija a propósito: la prueba no tiene
  /// que depender de dónde esté parado el que la corre.
  static const double latitudSimulada = -32.8902;
  static const double longitudSimulada = -68.8462;

  @override
  Future<ResultadoDeUbicacion> ubicacionActual({
    Duration limite = limiteDeEspera,
  }) async {
    debugPrint('[ubicacion] simulada: una esquina del microcentro');
    return const UbicacionObtenida(
      latitud: latitudSimulada,
      longitud: longitudSimulada,
    );
  }

  @override
  Future<void> abrirAjustesDelSistema() async {
    debugPrint('[ubicacion] acá se abrirían los ajustes del sistema');
  }
}
