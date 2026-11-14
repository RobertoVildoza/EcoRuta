import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../preferencias/preferencias.dart';

// NOTIFICACIONES
//
// Una notificación es un aviso que aparece FUERA de la app, aunque esté
// cerrada. Quien la muestra no es la app sino el sistema operativo: la
// app pide "mostrá este aviso" y el sistema decide si suena o si aparece
// arriba de la pantalla, según lo que configuró el vecino.
//
// Esto es un aviso LOCAL: la app ya sabe qué pasó y cuándo avisar, así
// que no hace falta ningún servidor. Un aviso push —"apareció un corte
// cerca tuyo"— sí lo necesitaría, y el municipio todavía no lo tiene.
//
// El ViewModel depende de esta clase abstracta y no del plugin. Gracias
// a eso se puede verificar sin un teléfono que la app avisa en los
// estados correctos y que no avisa cuando el vecino apagó los avisos.

abstract class ServicioDeNotificaciones {
  /// Pide el permiso del sistema. Devuelve si quedó concedido.
  ///
  /// Se pide EN CONTEXTO, cuando el vecino activa el interruptor de
  /// Ajustes y entiende qué gana, y no al abrir la app. En iOS el cuadro
  /// aparece una sola vez: si dice que no, solo se cambia desde Ajustes.
  Future<bool> pedirPermiso();

  /// Si ya tenemos permiso.
  Future<bool> hayPermiso();

  /// Muestra un aviso.
  ///
  /// El [id] identifica la notificación: mostrar otra con el mismo id la
  /// REEMPLAZA. Por eso un reporte que cambia de estado usa siempre el
  /// mismo id y la bandeja no se llena con tres avisos del mismo caso.
  ///
  /// El [payload] viaja con el aviso y vuelve cuando el vecino lo toca.
  /// Lleva un identificador —`reporte:1042`— para abrir la pantalla
  /// correcta en vez de la de inicio.
  Future<void> mostrar({
    required int id,
    required String titulo,
    required String cuerpo,
    String? payload,
  });

  Future<void> cancelar(int id);

  /// Los payloads de los avisos que el vecino fue tocando.
  Stream<String> get toques;

  /// Cierra el Stream de toques.
  Future<void> cerrar();
}

/// Implementación simulada: escribe el aviso en la consola.
///
/// La app queda armada igual que con el plugin de verdad —las mismas
/// capas, el mismo id, el mismo payload— pero sin tocar la
/// configuración de Android. En el README está el paso a paso para
/// reemplazarla por `flutter_local_notifications`: hay que cambiar esta
/// clase y la línea de main.dart que la crea, y nada más.
class NotificacionesSimuladas implements ServicioDeNotificaciones {
  NotificacionesSimuladas({Preferencias? preferencias})
    : _preferencias = preferencias;

  /// Dónde recordar el permiso entre un arranque y el siguiente.
  ///
  /// El sistema operativo recuerda lo que el vecino contestó, así que la
  /// simulada tiene que imitarlo. Sin esto, al reabrir la app el permiso
  /// volvía a cero mientras la preferencia seguía encendida, y Ajustes
  /// mostraba el interruptor en verde con un cartel diciendo que los
  /// avisos estaban bloqueados.
  ///
  /// Es opcional: cuando no viene, el permiso vive solo en memoria, que
  /// es lo que necesitan las pruebas.
  final Preferencias? _preferencias;

  final StreamController<String> _toques = StreamController<String>.broadcast();

  bool _permiso = false;

  /// Lo que se fue mostrando, para poder mirarlo mientras se prueba.
  final List<String> mostrados = [];

  @override
  Future<bool> pedirPermiso() async {
    _permiso = true;
    await _preferencias?.guardarPermisoDeAvisos(true);
    debugPrint('[avisos] permiso concedido');
    return true;
  }

  @override
  Future<bool> hayPermiso() async =>
      await _preferencias?.permisoDeAvisos() ?? _permiso;

  @override
  Future<void> mostrar({
    required int id,
    required String titulo,
    required String cuerpo,
    String? payload,
  }) async {
    // Por `hayPermiso` y no por `_permiso` a secas: así la respuesta
    // sale siempre del mismo lado, y no se pierde un aviso solo porque
    // el permiso se concedió en un arranque anterior.
    if (!await hayPermiso()) {
      debugPrint('[avisos] sin permiso: no se muestra "$titulo"');
      return;
    }
    mostrados.add(titulo);
    debugPrint('[avisos] ($id) $titulo — $cuerpo  [payload: $payload]');
  }

  @override
  Future<void> cancelar(int id) async {
    debugPrint('[avisos] cancelado el $id');
  }

  @override
  Stream<String> get toques => _toques.stream;

  @override
  Future<void> cerrar() => _toques.close();
}

/// Implementación real, con `flutter_local_notifications`. Solo Android:
/// en las demás plataformas no hay permiso y no muestra nada.
class NotificacionesConPlugin implements ServicioDeNotificaciones {
  NotificacionesConPlugin._(this._plugin) {
    // `onListen` y no un `add` en `crear`: el aviso que abrió la app
    // llega antes de que PrincipalScreen escuche, y un Stream broadcast
    // tira los eventos que nadie está escuchando.
    _toques = StreamController<String>.broadcast(onListen: _entregarPendiente);
  }

  static const String _canalId = 'estado_reportes';

  /// Importancia normal y no alta: derivado y resuelto informan, no
  /// urgen, y la alta hace sonar y asomar el aviso sobre lo que el
  /// vecino esté haciendo. El canal fija su importancia AL CREARSE:
  /// cambiarla acá después no tiene efecto, hay que desinstalar la app o
  /// usar otro id de canal.
  static const AndroidNotificationChannel _canal = AndroidNotificationChannel(
    _canalId,
    'Estado de tus reportes',
    description: 'Avisos cuando un reporte tuyo se deriva o se resuelve.',
    importance: Importance.defaultImportance,
  );

  final FlutterLocalNotificationsPlugin _plugin;
  late final StreamController<String> _toques;

  /// El payload del aviso que abrió la app, hasta que alguien escuche.
  String? _pendiente;

  static bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Prepara el plugin y el canal. Se espera antes de `runApp`.
  static Future<NotificacionesConPlugin> crear() async {
    final NotificacionesConPlugin servicio = NotificacionesConPlugin._(
      FlutterLocalNotificationsPlugin(),
    );
    if (!_esAndroid) return servicio;

    await servicio._plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      // Con la app abierta o en segundo plano.
      onDidReceiveNotificationResponse: (NotificationResponse respuesta) {
        final String? payload = respuesta.payload;
        if (payload != null) servicio._toques.add(payload);
      },
    );
    await servicio._android?.createNotificationChannel(_canal);

    // Con la app cerrada, el callback de arriba no alcanza: el toque la
    // arrancó y hay que preguntarlo.
    final NotificationAppLaunchDetails? detalles = await servicio._plugin
        .getNotificationAppLaunchDetails();
    if (detalles?.didNotificationLaunchApp ?? false) {
      servicio._pendiente = detalles?.notificationResponse?.payload;
    }
    return servicio;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  void _entregarPendiente() {
    final String? payload = _pendiente;
    if (payload == null) return;
    _pendiente = null;
    scheduleMicrotask(() => _toques.add(payload));
  }

  @override
  Future<bool> pedirPermiso() async {
    if (!_esAndroid) return false;
    await _android?.requestNotificationsPermission();
    // Se le pregunta al sistema y no se usa lo que devolvió el pedido:
    // el sistema es la fuente de verdad.
    return hayPermiso();
  }

  @override
  Future<bool> hayPermiso() async {
    if (!_esAndroid) return false;
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<void> mostrar({
    required int id,
    required String titulo,
    required String cuerpo,
    String? payload,
  }) async {
    if (!await hayPermiso()) return;
    await _plugin.show(
      id: id,
      title: titulo,
      body: cuerpo,
      payload: payload,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(_canalId, 'Estado de tus reportes'),
      ),
    );
  }

  @override
  Future<void> cancelar(int id) async {
    if (!_esAndroid) return;
    await _plugin.cancel(id: id);
  }

  @override
  Stream<String> get toques => _toques.stream;

  @override
  Future<void> cerrar() => _toques.close();
}
