import 'models/mensaje_de_push.dart';
import 'models/reporte.dart';

// LA POLÍTICA DE AVISOS: qué merece interrumpir al vecino.
//
// La pregunta de diseño no es "¿puedo avisar?" sino "¿esto merece
// interrumpir?". Que el teléfono pueda mostrar un aviso es una
// CAPACIDAD; decidir cuándo conviene es una POLÍTICA de la app, y por
// eso vive separada del servicio que los muestra.
//
// Una app que avisa de más termina silenciada, y entonces el aviso que
// importaba también se pierde.

class PoliticaDeAvisos {
  const PoliticaDeAvisos();

  /// Si este estado merece sacar al vecino de lo que está haciendo.
  ///
  /// Avisamos en "derivado" y en "resuelto", que es cuando algo cambió
  /// de verdad para él. No avisamos en "recibido" —el vecino acaba de
  /// cargarlo y ya lo sabe— ni en "en revisión", que no le cambia nada.
  bool debeAvisar(EstadoReporte estado) =>
      estado == EstadoReporte.derivado || estado == EstadoReporte.resuelto;

  String tituloPara(Reporte reporte) => switch (reporte.estado) {
    EstadoReporte.resuelto => 'Resolvieron tu reporte',
    _ => 'Tu reporte avanzó',
  };

  String cuerpoPara(Reporte reporte) => switch (reporte.estado) {
    EstadoReporte.resuelto =>
      '${reporte.titulo} en ${reporte.direccion} figura como resuelto.',
    _ =>
      '${reporte.titulo} en ${reporte.direccion} pasó al área que lo '
          'resuelve.',
  };

  /// El id del aviso, que tiene que ser ESTABLE por reporte: así el
  /// segundo aviso de un mismo reporte reemplaza al primero y la bandeja
  /// no se llena con el historial completo de un solo caso.
  ///
  /// Si el municipio ya asignó número, es ese. Si no, se deriva del id
  /// del reporte: hasta que el municipio lo asigne el número es
  /// [sinNumero], y sin id el aviso no se podría mostrar.
  int idDeAviso(Reporte reporte) {
    return int.tryParse(reporte.numero) ?? _idDerivadoDe(reporte.id);
  }

  /// Un entero determinista a partir de un texto.
  ///
  /// NO es `hashCode`: Dart no garantiza que dé lo mismo entre
  /// ejecuciones, y un id que cambia entre sesiones haría que el aviso
  /// nuevo no reemplace al viejo. Es un hash polinómico de 30 bits: los
  /// productos nunca pasan de 2^35, así que da lo mismo en el teléfono y
  /// en la web (donde los enteros son doubles), y el resultado entra de
  /// sobra en los 32 bits con signo que acepta Android.
  ///
  /// Se le prende el bit 30 para quedar por encima de cualquier número
  /// de reporte del municipio (son de pocos dígitos) y no pisar un aviso
  /// ajeno.
  static int _idDerivadoDe(String id) {
    int hash = 0;
    for (final int unidad in id.codeUnits) {
      hash = (hash * 31 + unidad) & _mascara;
    }
    return hash | _bitAlto;
  }

  static const int _mascara = 0x3FFFFFFF;
  static const int _bitAlto = 0x40000000;

  /// Lo que viaja con el aviso y vuelve cuando el vecino lo toca.
  String payloadPara(Reporte reporte) => payloadParaId(reporte.id);

  String payloadParaId(String idDeReporte) => '$_prefijoDePayload$idDeReporte';

  /// El payload de un aviso que vino de un push: el mismo formato que el
  /// de los avisos locales, así el toque se enruta igual. `null` si el
  /// mensaje no trae reporte.
  String? payloadDePush(MensajeDePush mensaje) {
    final String? id = mensaje.idDeReporte;
    if (id == null || id.isEmpty) return null;
    return payloadParaId(id);
  }

  /// El id del aviso de un push: estable por reporte, como [idDeAviso].
  /// Los que no traen reporte comparten uno, para no apilarse.
  int idDeAvisoDePush(MensajeDePush mensaje) {
    final String? id = mensaje.idDeReporte;
    if (id == null || id.isEmpty) return _bitAlto;
    return _idDerivadoDe(id);
  }

  static const String _prefijoDePayload = 'reporte:';

  /// El id del reporte que viaja en un [payload], o `null` si no es de un
  /// reporte o no trae id. Es la inversa de [payloadPara].
  String? idDePayload(String payload) {
    if (!payload.startsWith(_prefijoDePayload)) return null;
    final String id = payload.substring(_prefijoDePayload.length);
    return id.isEmpty ? null : id;
  }
}
