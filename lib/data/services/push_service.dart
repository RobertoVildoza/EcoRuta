import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

// PUSH
//
// Un aviso push lo manda un servidor y llega aunque la app no sepa nada:
// no es lo mismo que el aviso local de notificaciones_service.dart, que la
// app decide mostrar cuando ve que un reporte cambió.
//
// Un topic es un buzón compartido: el municipio escribe una vez y le llega
// a todos los teléfonos suscriptos. No hay lista de destinatarios en la
// app ni en el servidor propio, y por eso no hay nada que guardar acá.
//
// El ViewModel depende de esta clase abstracta y no del plugin, como con
// las notificaciones.

/// El topic al que se suscribe quien activa los avisos.
const String topicDeReportes = 'reportes';

abstract class ServicioDePush {
  /// Empieza a recibir los mensajes del [topic].
  Future<void> suscribirse(String topic);

  /// Deja de recibir los mensajes del [topic].
  Future<void> desuscribirse(String topic);
}

/// Implementación simulada: anota las suscripciones y las escribe en la
/// consola.
///
/// Es la que usan las pruebas, sin red: cumple el mismo contrato que
/// [PushConFirebase]. La que arma la app es la real, en main.dart.
class PushSimulado implements ServicioDePush {
  /// Los topics a los que está suscripto ahora, para mirarlos mientras se
  /// prueba.
  final Set<String> suscritos = {};

  @override
  Future<void> suscribirse(String topic) async {
    suscritos.add(topic);
    debugPrint('[push] suscripto a "$topic"');
  }

  @override
  Future<void> desuscribirse(String topic) async {
    suscritos.remove(topic);
    debugPrint('[push] desuscripto de "$topic"');
  }
}

/// Implementación real, con `firebase_messaging`. Solo Android: en las
/// demás plataformas no hace nada.
class PushConFirebase implements ServicioDePush {
  /// Recibe la instancia de afuera en vez de pedir `FirebaseMessaging.instance`
  /// acá: el único lugar que la toca es main.dart.
  PushConFirebase(this._mensajeria);

  final FirebaseMessaging _mensajeria;

  /// Sin esto, un pedido sin red o sin Google Play Services podría no
  /// terminar nunca.
  static const Duration _limiteDeEspera = Duration(seconds: 10);

  /// En la web `subscribeToTopic` no existe: tira un error en vez de
  /// suscribir.
  static bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> suscribirse(String topic) async {
    if (!_esAndroid) return;
    await _mensajeria.subscribeToTopic(topic).timeout(_limiteDeEspera);
  }

  @override
  Future<void> desuscribirse(String topic) async {
    if (!_esAndroid) return;
    await _mensajeria.unsubscribeFromTopic(topic).timeout(_limiteDeEspera);
  }
}
