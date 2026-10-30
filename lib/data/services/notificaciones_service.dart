import 'dart:async';

import 'package:flutter/foundation.dart';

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
  final StreamController<String> _toques = StreamController<String>.broadcast();

  bool _permiso = false;

  /// Lo que se fue mostrando, para poder mirarlo mientras se prueba.
  final List<String> mostrados = [];

  @override
  Future<bool> pedirPermiso() async {
    _permiso = true;
    debugPrint('[avisos] permiso concedido');
    return true;
  }

  @override
  Future<bool> hayPermiso() async => _permiso;

  @override
  Future<void> mostrar({
    required int id,
    required String titulo,
    required String cuerpo,
    String? payload,
  }) async {
    if (!_permiso) {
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
