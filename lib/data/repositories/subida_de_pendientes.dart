import 'package:flutter/foundation.dart';

import '../../domain/models/reporte.dart';
import '../db/reporte_dao.dart';
import '../services/reporte_service.dart';

// SUBIR LOS PENDIENTES
//
// Juntar la base local con el servicio para cumplir un trabajo es
// orquestación, y eso es trabajo de repositorio. La tarea en segundo plano
// (`tarea_de_fondo.dart`) la usa; recibe el DAO y el servicio por
// parámetro para poder probarla con dobles.

/// Lo que pasó al subir los pendientes.
class ResultadoDeSubida {
  const ResultadoDeSubida({required this.subidos, required this.fallidos});

  final int subidos;
  final int fallidos;

  bool get salioBien => fallidos == 0;
}

/// Sube los reportes que están `pendiente` en la base local y les anota el
/// estado nuevo en la base, para que la app lo vea al abrir.
///
/// IDEMPOTENTE, por dos lados. El documento de Firestore se llama como el
/// reporte, así que subir dos veces escribe el mismo documento. Y como
/// cada subida anota `recibido` en la base, si el sistema reintenta la
/// tarea esa lista ya no los trae: solo vuelve a subir los que fallaron
/// (o los que se cortaron justo entre subir y anotar, que es inofensivo
/// por lo anterior).
///
/// NO espera ni reintenta por su cuenta. La app sí lo hace porque ahí no
/// hay nadie que reintente por ella; en segundo plano el reintento lo hace
/// el sistema cuando la tarea devuelve `false`, y con su propio criterio de
/// espera. Duplicarlo acá solo gastaría batería con el isolate vivo.
///
/// Un reporte que falla no frena a los demás: uno inválido sería, si no,
/// un pendiente que bloquea la cola para siempre.
Future<ResultadoDeSubida> subirPendientes(
  ReporteDao dao,
  ReporteService servicio,
) async {
  final List<Reporte> pendientes = [
    for (final Reporte reporte in await dao.obtenerTodos())
      if (reporte.estado == EstadoReporte.pendiente) reporte,
  ];

  int subidos = 0;
  int fallidos = 0;
  for (final Reporte reporte in pendientes) {
    try {
      final String numero = await servicio.enviarReporte(reporte.aJson());
      await dao.actualizarEstado(
        reporte.copiarCon(estado: EstadoReporte.recibido, numero: numero),
      );
      subidos++;
    } catch (error) {
      fallidos++;
      debugPrint('[tareas] ${reporte.id} sigue pendiente: $error');
    }
  }
  return ResultadoDeSubida(subidos: subidos, fallidos: fallidos);
}
