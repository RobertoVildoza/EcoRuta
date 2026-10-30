import 'package:flutter/foundation.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/notificaciones_service.dart';
import '../../../data/services/tareas_service.dart';

// VIEWMODEL de Ajustes.
//
// Hasta la versión anterior, el interruptor de notificaciones era un
// `bool` adentro de la pantalla: al cerrar la app se perdía y no hacía
// nada. Ahora la preferencia se guarda y, cuando el vecino la activa, es
// el momento de pedirle el permiso al sistema.
//
// Pedirlo acá y no al abrir la app es la buena práctica: el vecino
// acaba de tocar un interruptor que dice para qué sirve, así que
// entiende qué gana. En iOS el cuadro aparece UNA sola vez; si lo
// rechaza ahí, solo se cambia desde los ajustes del teléfono.

class AjustesViewModel extends ChangeNotifier {
  AjustesViewModel({
    required Preferencias preferencias,
    required ServicioDeNotificaciones notificaciones,
    required ServicioDeTareas tareas,
  }) : _preferencias = preferencias,
       _notificaciones = notificaciones,
       _tareas = tareas;

  final Preferencias _preferencias;
  final ServicioDeNotificaciones _notificaciones;
  final ServicioDeTareas _tareas;

  // Apagado hasta que `cargar()` lea la preferencia guardada. Si el
  // valor inicial fuera `true`, el interruptor se vería un instante en
  // verde antes de corregirse solo.
  bool _avisosActivados = false;
  bool get avisosActivados => _avisosActivados;

  /// Si el sistema nos dio permiso para mostrar avisos.
  bool _hayPermiso = false;
  bool get hayPermiso => _hayPermiso;

  /// El vecino quiere avisos pero el sistema no los permite.
  ///
  /// La app tiene que seguir siendo útil igual: el estado de los
  /// reportes se ve adentro de la app, el aviso es un extra.
  bool get faltaElPermiso => _avisosActivados && !_hayPermiso;

  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }

  void _avisar() {
    if (!_descartado) notifyListeners();
  }

  Future<void> cargar() async {
    _avisosActivados = await _preferencias.avisosActivados();
    _hayPermiso = await _notificaciones.hayPermiso();
    _avisar();
  }

  /// Guarda la preferencia y, si se activó, pide el permiso.
  ///
  /// Primero se actualiza la pantalla y recién después se escribe: el
  /// vecino ve el interruptor moverse al instante, no cuando el disco
  /// termine.
  Future<void> cambiarAvisos(bool activados) async {
    _avisosActivados = activados;
    _avisar();

    await _preferencias.guardarAvisos(activados);

    if (activados) {
      _hayPermiso = await _notificaciones.pedirPermiso();
      _avisar();
    }
  }

  /// Borra lo que la app guardó en este teléfono.
  ///
  /// Las preferencias se borran con `allowList`: `clear()` a secas
  /// borraría también las de otros paquetes.
  Future<void> borrarDatosLocales() async {
    await _preferencias.borrarTodo();
    await _tareas.cancelarTodo();
    await cargar();
  }
}
