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

  /// El id del aviso: el número que le dio el municipio.
  ///
  /// Es el mismo para todos los avisos de un mismo reporte, así el
  /// segundo reemplaza al primero y la bandeja no se llena con el
  /// historial completo de un solo caso.
  ///
  /// Devuelve `null` mientras el municipio no haya asignado número: sin
  /// número no hay nada que avisar todavía.
  int? idDeAviso(Reporte reporte) => int.tryParse(reporte.numero);

  /// Lo que viaja con el aviso y vuelve cuando el vecino lo toca.
  String payloadPara(Reporte reporte) => '$_prefijoDePayload${reporte.id}';

  static const String _prefijoDePayload = 'reporte:';

  /// El id del reporte que viaja en un [payload], o `null` si no es de un
  /// reporte o no trae id. Es la inversa de [payloadPara].
  String? idDePayload(String payload) {
    if (!payload.startsWith(_prefijoDePayload)) return null;
    final String id = payload.substring(_prefijoDePayload.length);
    return id.isEmpty ? null : id;
  }
}
