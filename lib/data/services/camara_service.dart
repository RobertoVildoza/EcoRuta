import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/procesamiento_de_foto.dart';

// LA CÁMARA
//
// Igual que los otros cinco servicios: una clase abstracta con el
// contrato, la implementación de verdad y una simulada. El ViewModel
// depende de la abstracta, así que se puede probar el formulario sin
// una cámara.
//
// Acá no abrimos la cámara nosotros: `image_picker` le pide al sistema
// que abra LA SUYA y nos devuelve el archivo. Es el mismo patrón que el
// botón del 911, que abre el discador en lugar de llamar solo.

/// Qué pasó cuando le pedimos una foto al sistema.
///
/// Son tres y no seis como en la ubicación, y la diferencia tiene una
/// razón: `geolocator` informa explícitamente si el permiso está
/// negado, negado para siempre o si el GPS está apagado. `image_picker`
/// no distingue de forma confiable entre "el vecino salió sin sacar la
/// foto" y "el sistema no nos dejó". Modelar un caso que no podemos
/// detectar sería inventar: preferimos tres que sí sabemos distinguir.
sealed class ResultadoDeFoto {
  const ResultadoDeFoto();
}

/// Salió bien y estos son los bytes, ya procesados.
class FotoTomada extends ResultadoDeFoto {
  const FotoTomada(this.bytes);

  final Uint8List bytes;
}

/// Volvió sin foto: canceló, o el sistema no se la dio.
///
/// Es un final normal, no un error: el vecino puede arrepentirse, y la
/// foto es opcional.
class SinFoto extends ResultadoDeFoto {
  const SinFoto();
}

/// Falló por algo que no previmos.
///
/// El [detalle] no se le muestra a nadie: queda para la consola, que es
/// donde sirve cuando hay que averiguar qué pasó.
class NoSePudoSacarFoto extends ResultadoDeFoto {
  const NoSePudoSacarFoto({this.detalle = ''});

  final String detalle;
}

abstract class ServicioDeCamara {
  /// Pide una foto y la devuelve lista para enviar.
  ///
  /// Nunca lanza: todos los finales posibles son un [ResultadoDeFoto],
  /// así quien llama no puede olvidarse de uno.
  Future<ResultadoDeFoto> sacarFoto();
}

/// La implementación de verdad.
class CamaraConImagePicker implements ServicioDeCamara {
  CamaraConImagePicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ResultadoDeFoto> sacarFoto() async {
    try {
      final XFile? archivo = await _picker.pickImage(
        source: ImageSource.camera,
      );
      if (archivo == null) return const SinFoto();

      final Uint8List original = await archivo.readAsBytes();

      // ACÁ ESTÁ EL ISOLATE.
      //
      // `compute` es el atajo de Flutter para correr una función en otro
      // isolate: le pasa el argumento, espera, y devuelve el resultado.
      //
      // Elegimos `compute` y no `Isolate.run` por la web: ahí no hay
      // isolates, y `compute` en el navegador corre la función
      // directamente en lugar de romper. Así la app sigue compilando
      // para todas las plataformas, que es la misma razón por la que
      // usamos `defaultTargetPlatform` y no `dart:io`.
      //
      // Y por eso `prepararFoto` es una función de nivel superior: el
      // isolate nuevo no comparte memoria, así que no puede recibir un
      // closure con estado capturado.
      final Uint8List lista = await compute(prepararFoto, original);

      debugPrint('[camara] foto de ${original.length} bytes → ${lista.length}');
      return FotoTomada(lista);
    } catch (error) {
      debugPrint('[camara] falló: $error');
      return NoSePudoSacarFoto(detalle: error.toString());
    }
  }
}

/// Implementación simulada: no abre nada y devuelve lo que se le diga.
///
/// Por defecto contesta que no hay foto, que es lo que de verdad pasa
/// donde no hay cámara —la web, una PC de escritorio—. Las pruebas le
/// pasan el resultado que necesiten verificar.
class CamaraSimulada implements ServicioDeCamara {
  const CamaraSimulada({this.respuesta = const SinFoto()});

  final ResultadoDeFoto respuesta;

  @override
  Future<ResultadoDeFoto> sacarFoto() async {
    debugPrint('[camara] simulada: no se abre la cámara');
    return respuesta;
  }
}
