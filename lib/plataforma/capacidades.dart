import 'package:flutter/foundation.dart';

// CAPACIDADES: lo que el dispositivo PUEDE hacer.
//
// Cada getter es una pregunta de sí o no con un nombre que significa algo
// para EcoRuta ("¿se puede llamar?") y nunca "¿es Android?". Si mañana
// cambia la respuesta para alguna plataforma, se cambia solo acá.
//
// Usamos `defaultTargetPlatform` y `kIsWeb` (de `flutter/foundation.dart`)
// y no `Platform.isIOS` (de `dart:io`): `dart:io` no existe en la web y la
// app no compilaría para el navegador.

class Capacidades {
  const Capacidades();

  /// Si el dispositivo puede abrir el discador del teléfono.
  ///
  /// De esto depende que el botón del 911 sirva de algo: en la web y en
  /// escritorio no hay discador, así que ahí mostramos el número para
  /// marcarlo a mano en vez de un botón que no va a hacer nada.
  bool get puedeLlamar {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Si esta plataforma tiene base de datos local.
  ///
  /// sqflite existe en Android, iOS y macOS; en la web no hay. Donde no
  /// hay, la app corre igual pero sin guardar nada entre sesiones, y es
  /// el repositorio el que se arregla con eso.
  ///
  /// Es una capacidad de libro: describe lo que el dispositivo PUEDE
  /// hacer, no lo que la app debe hacer.
  bool get puedeGuardarEnBase {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  /// Si el sistema muestra un diálogo de permiso antes de dar la
  /// ubicación o la cámara.
  ///
  /// Simplificación: lo decidimos por plataforma. En una app real se le
  /// pregunta al plugin, y esa consulta devuelve un `Future`.
  bool get requiereDialogoDePermiso {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }
}
