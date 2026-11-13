import 'dart:async';

import 'models/reporte.dart';

// EL BUS DE EVENTOS: un Stream global para lo que le interesa a varias
// pantallas a la vez.
//
// El caso concreto de EcoRuta: cuando el vecino carga un reporte, el
// mapa tiene que mostrar un punto nuevo. Pero el mapa y "Mis reportes"
// tienen cada uno su ViewModel y no se conocen. Sin bus habría que
// pasarle a uno una referencia del otro, que es justo lo que la
// arquitectura en capas trata de evitar.
//
// Con el bus, quien publica no sabe quién escucha y quien escucha no
// sabe quién publicó.
//
// La advertencia: un bus global es cómodo, pero si todo pasa por ahí se
// vuelve difícil seguir quién provoca qué. Es buena idea para avisos que
// cruzan la app; para el estado de una pantalla sigue siendo mejor un
// ViewModel con ChangeNotifier.

/// Algo que pasó adentro de la app y le puede interesar a otra pantalla.
///
/// sealed: un switch sobre EventoDeApp tiene que cubrir todos los casos.
/// Si mañana se agrega uno nuevo, el compilador marca cada switch
/// que se lo olvidó.
sealed class EventoDeApp {
  const EventoDeApp();
}

/// El vecino cargó un reporte nuevo.
class ReporteCreado extends EventoDeApp {
  const ReporteCreado(this.reporte);

  final Reporte reporte;
}

/// El municipio le cambió el estado a un reporte.
class ReporteCambioDeEstado extends EventoDeApp {
  const ReporteCambioDeEstado(this.reporte);

  final Reporte reporte;
}

/// Las funciones del teléfono que el vecino puede autorizar o no.
enum FuncionDePrivacidad { camara, ubicacion }

/// El vecino cambió si la app puede usar la cámara o la ubicación.
///
/// Lo publica quien guarda la preferencia (el formulario, cuando el vecino
/// acepta el diálogo; Ajustes, cuando mueve el interruptor) y lo escucha
/// el resto. Ajustes vive en un IndexedStack y lee las preferencias una
/// sola vez: sin este aviso su interruptor quedaría con un valor viejo.
class PrivacidadCambio extends EventoDeApp {
  const PrivacidadCambio(this.funcion, {required this.activada});

  final FuncionDePrivacidad funcion;
  final bool activada;
}

class BusDeEventos {
  // broadcast y no StreamController() a secas: un controlador común
  // admite UN solo oyente, y acá escuchan varias pantallas. Con el
  // común, el segundo listen tira un error.
  final StreamController<EventoDeApp> _controlador =
      StreamController<EventoDeApp>.broadcast();

  /// Todos los eventos.
  ///
  /// La clase expone el Stream y no el controlador: desde afuera se
  /// puede escuchar, pero no emitir eventos por cuenta propia. Es el
  /// mismo criterio del `List.unmodifiable` de los ViewModels.
  Stream<EventoDeApp> get eventos => _controlador.stream;

  /// Solo los eventos de un tipo: `bus.de<ReporteCreado>()`.
  Stream<T> de<T extends EventoDeApp>() =>
      eventos.where((evento) => evento is T).cast<T>();

  void publicar(EventoDeApp evento) => _controlador.add(evento);

  /// Un controlador que no se cierra deja oyentes esperando para
  /// siempre. Se cierra al terminar la app.
  Future<void> cerrar() => _controlador.close();
}
