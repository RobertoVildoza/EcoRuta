import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../domain/models/mensaje_de_push.dart';
import '../preferencias/preferencias.dart';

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
//
// Los mensajes que el municipio manda son de tipo "notification": con la
// app cerrada o en segundo plano los muestra el sistema solo, sin código
// nuestro. Con la app abierta no los muestra nadie: eso lo hace la app.

/// El topic al que se suscribe quien activa los avisos.
const String topicDeReportes = 'reportes';

/// La clave, dentro de los datos del mensaje, que trae el id del reporte.
const String claveDeReporteEnPush = 'reporteId';

abstract class ServicioDePush {
  /// Empieza a recibir los mensajes del [topic].
  Future<void> suscribirse(String topic);

  /// Deja de recibir los mensajes del [topic].
  Future<void> desuscribirse(String topic);

  /// Los mensajes que llegan con la app abierta.
  Stream<MensajeDePush> get recibidos;

  /// Los mensajes que el vecino tocó en la bandeja para abrir la app.
  ///
  /// Cubre la app en segundo plano y la app cerrada: el mensaje que la
  /// arrancó se entrega cuando alguien empieza a escuchar.
  Stream<MensajeDePush> get abiertos;
}

/// Deja la suscripción al topic como la preferencia de avisos.
///
/// Es idempotente: suscribir al ya suscripto, o desuscribir al que no lo
/// está, no cambia nada. Nunca lanza: un fallo (sin red, sin Google Play
/// Services) se anota y se reintenta la próxima vez que se llame, que es
/// al arrancar la app.
Future<void> aplicarAvisosAlPush(ServicioDePush push, bool avisos) async {
  try {
    if (avisos) {
      await push.suscribirse(topicDeReportes);
    } else {
      await push.desuscribirse(topicDeReportes);
    }
  } catch (error) {
    debugPrint('[push] no se pudo actualizar la suscripción: $error');
  }
}

/// Al arrancar: vuelve a aplicar lo que el vecino tiene guardado.
///
/// La suscripción vive en el servidor de Firebase y la preferencia en el
/// teléfono: pueden quedar distintas (avisos activados antes de que
/// existieran los push, un pedido que falló sin red). Esto las vuelve a
/// juntar en cada arranque.
Future<void> reconciliarPush(
  Preferencias preferencias,
  ServicioDePush push,
) async {
  try {
    await aplicarAvisosAlPush(push, await preferencias.avisosActivados());
  } catch (error) {
    debugPrint('[push] no se pudo reconciliar: $error');
  }
}

/// Implementación simulada: anota las suscripciones y las escribe en la
/// consola.
///
/// Es la que usan las pruebas, sin red: cumple el mismo contrato que
/// [PushConFirebase]. La que arma la app es la real, en main.dart.
class PushSimulado implements ServicioDePush {
  /// [alArrancar] es el mensaje que abrió la app estando cerrada.
  PushSimulado({MensajeDePush? alArrancar}) : _alArrancar = alArrancar {
    _abiertos = StreamController<MensajeDePush>.broadcast(
      onListen: _entregarElDelArranque,
    );
  }

  MensajeDePush? _alArrancar;
  final StreamController<MensajeDePush> _recibidos =
      StreamController<MensajeDePush>.broadcast();
  late final StreamController<MensajeDePush> _abiertos;

  /// Los topics a los que está suscripto ahora, para mirarlos mientras se
  /// prueba.
  final Set<String> suscritos = {};

  void _entregarElDelArranque() {
    final MensajeDePush? mensaje = _alArrancar;
    if (mensaje == null) return;
    _alArrancar = null;
    scheduleMicrotask(() => _abiertos.add(mensaje));
  }

  /// Simula un mensaje que llega con la app abierta.
  void simularRecibido(MensajeDePush mensaje) => _recibidos.add(mensaje);

  /// Simula que el vecino tocó un mensaje con la app en segundo plano.
  void simularAbierto(MensajeDePush mensaje) => _abiertos.add(mensaje);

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

  @override
  Stream<MensajeDePush> get recibidos => _recibidos.stream;

  @override
  Stream<MensajeDePush> get abiertos => _abiertos.stream;
}

/// Implementación real, con `firebase_messaging`. Solo Android: en las
/// demás plataformas no hace nada.
class PushConFirebase implements ServicioDePush {
  /// Recibe la instancia de afuera en vez de pedir `FirebaseMessaging.instance`
  /// acá: el único lugar que la toca es main.dart.
  PushConFirebase(this._mensajeria) {
    // `onListen` y no un `add` al crear: con la app cerrada el mensaje
    // que la abrió está listo antes de que PrincipalScreen escuche, y un
    // Stream broadcast tira lo que nadie escucha.
    _abiertos = StreamController<MensajeDePush>.broadcast(
      onListen: _empezarAEscucharLosToques,
    );
  }

  final FirebaseMessaging _mensajeria;
  late final StreamController<MensajeDePush> _abiertos;
  bool _escuchando = false;

  /// Sin esto, un pedido sin red o sin Google Play Services podría no
  /// terminar nunca.
  static const Duration _limiteDeEspera = Duration(seconds: 10);

  /// En la web `subscribeToTopic` no existe: tira un error en vez de
  /// suscribir.
  static bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static MensajeDePush _aMensaje(RemoteMessage mensaje) {
    final Object? id = mensaje.data[claveDeReporteEnPush];
    return MensajeDePush(
      titulo: mensaje.notification?.title,
      cuerpo: mensaje.notification?.body,
      idDeReporte: id is String ? id : null,
    );
  }

  void _empezarAEscucharLosToques() {
    if (_escuchando || !_esAndroid) return;
    _escuchando = true;
    // App en segundo plano.
    FirebaseMessaging.onMessageOpenedApp.listen(
      (RemoteMessage mensaje) => _abiertos.add(_aMensaje(mensaje)),
      onError: (Object error) => debugPrint('[push] toque con error: $error'),
    );
    // App cerrada: el toque la arrancó y hay que preguntarlo.
    unawaited(_entregarElDelArranque());
  }

  Future<void> _entregarElDelArranque() async {
    try {
      final RemoteMessage? inicial = await _mensajeria
          .getInitialMessage()
          .timeout(_limiteDeEspera);
      if (inicial != null) _abiertos.add(_aMensaje(inicial));
    } catch (error) {
      debugPrint('[push] no se pudo leer el mensaje del arranque: $error');
    }
  }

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

  @override
  Stream<MensajeDePush> get recibidos => _esAndroid
      ? FirebaseMessaging.onMessage.map(_aMensaje)
      : const Stream<MensajeDePush>.empty();

  @override
  Stream<MensajeDePush> get abiertos => _abiertos.stream;
}
