import '../../domain/models/punto.dart';
import '../../domain/models/reporte.dart';

/// El contrato de la fuente de verdad de los reportes y los puntos.
///
/// Los ViewModels dependen de esta clase abstracta y no de la
/// implementación. Gracias a eso, en las pruebas se les pasa un
/// repositorio falso y no hace falta ni servidor ni demora.
abstract class ReporteRepository {
  Future<List<Reporte>> obtenerReportes();

  Future<List<Punto>> obtenerPuntos();

  /// Tira lo que tenga guardado y lo vuelve a pedir.
  ///
  /// Sin esto, el botón de actualizar no haría nada: la caché seguiría
  /// contestando lo mismo de antes.
  Future<void> refrescar();

  /// Guarda un reporte nuevo, que nace pendiente de envío.
  Future<void> agregar(Reporte nuevo);

  /// Manda al municipio el reporte [id] y le asigna el número que
  /// devuelve el servidor.
  Future<void> enviarPendiente(String id);

  /// Los cambios de estado que el municipio le va dando al reporte [id].
  ///
  /// Un `Future` entrega UNA respuesta; esto entrega muchas, a medida
  /// que van ocurriendo, así que es un `Stream`. Cada estado que llega
  /// se guarda antes de entregarlo, para que sobreviva a cerrar la app.
  ///
  /// Quien lo escuche tiene que cancelar la suscripción cuando ya no le
  /// interese: si no, sigue recibiendo eventos para una pantalla que ya
  /// no existe.
  Stream<EstadoReporte> seguirEstado(String id);

  /// Vacía la lista de reportes que tiene el repositorio.
  Future<void> borrarTodos();
}
