import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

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
// probar los casos malos sin conseguir cinco teléfonos distintos.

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

/// Falló por algo que no previmos.
///
/// Este caso existe porque del otro lado hay código que no es nuestro:
/// un plugin que habla con el sistema operativo puede fallar por
/// motivos que no están en la lista de arriba. Sin este caso habría que
/// mentir y devolver uno de los otros, y el vecino leería un mensaje
/// que no tiene nada que ver con lo que le pasó.
///
/// El [detalle] no se le muestra a nadie: queda para la consola, que es
/// donde sirve cuando hay que averiguar qué pasó.
class NoSePudoUbicar extends ResultadoDeUbicacion {
  const NoSePudoUbicar({this.detalle = ''});

  final String detalle;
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

/// La implementación de verdad, con el GPS del teléfono.
///
/// Todo el método es la traducción de lo que dice el plugin a los seis
/// casos de arriba. Esa traducción vive acá y en ningún otro lado: ni
/// el ViewModel ni la pantalla saben que existe `LocationPermission`.
class UbicacionConGeolocator implements ServicioDeUbicacion {
  const UbicacionConGeolocator();

  @override
  Future<ResultadoDeUbicacion> ubicacionActual({
    Duration limite = limiteDeEspera,
  }) async {
    // 1. ¿Está prendida la ubicación del teléfono? Se pregunta primero
    //    porque con el GPS apagado pedir el permiso no sirve de nada:
    //    el vecino diría que sí y después igual no habría posición.
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const GpsApagado();
    }

    // 2. ¿Tenemos permiso? Si nunca se preguntó, se pregunta ahora.
    //    Este es el momento en contexto: el vecino acaba de tocar un
    //    botón que dice "usar mi ubicación", así que entiende para qué.
    LocationPermission permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }

    if (permiso == LocationPermission.deniedForever) {
      return const PermisoNegadoParaSiempre();
    }
    // Se pregunta por lo que SÍ sirve en lugar de listar lo que no: si
    // el plugin agrega mañana un estado nuevo, cae del lado seguro.
    if (permiso != LocationPermission.whileInUse &&
        permiso != LocationPermission.always) {
      return const PermisoNegado();
    }

    // 3. Pedir la posición, con el límite adentro del try. El plugin
    //    avisa que se pasó del tiempo lanzando TimeoutException, así
    //    que si el try no lo envolviera, la excepción se escaparía.
    try {
      final Position posicion = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: limite,
        ),
      );
      return UbicacionObtenida(
        latitud: posicion.latitude,
        longitud: posicion.longitude,
      );
    } on TimeoutException {
      return const UbicacionTardoDemasiado();
    } on LocationServiceDisabledException {
      // El vecino apagó la ubicación entre el paso 1 y este.
      return const GpsApagado();
    } on PermissionDeniedException {
      return const PermisoNegado();
    } catch (error) {
      debugPrint('[ubicacion] falló: $error');
      return NoSePudoUbicar(detalle: error.toString());
    }
  }

  @override
  Future<void> abrirAjustesDelSistema() async {
    // Los ajustes DE LA APP, no los del teléfono: ahí está el permiso
    // de ubicación de EcoRuta, que es lo que el vecino tiene que tocar.
    await Geolocator.openAppSettings();
  }
}

/// Implementación simulada: devuelve siempre una esquina del microcentro.
///
/// Sirve para probar la pantalla en la web o en una computadora, donde
/// no hay GPS, y quedó como referencia de lo que el servicio verdadero
/// tiene que cumplir.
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
