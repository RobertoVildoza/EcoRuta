import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/notificaciones_service.dart';
import '../../../data/services/tareas_service.dart';
import '../../../domain/eventos.dart';

// VIEWMODEL de Ajustes.
//
// Guarda la preferencia de avisos y, al activarla, pide el permiso: en
// contexto (el vecino acaba de tocar el interruptor), no al abrir la app.
// En iOS el cuadro aparece una sola vez; si lo rechaza, solo se cambia
// desde Ajustes del teléfono.

class AjustesViewModel extends ChangeNotifier {
  AjustesViewModel({
    required Preferencias preferencias,
    required ServicioDeNotificaciones notificaciones,
    required ServicioDeTareas tareas,
    BusDeEventos? bus,
  }) : _preferencias = preferencias,
       _notificaciones = notificaciones,
       _tareas = tareas,
       _bus = bus {
    _escucharElBus();
  }

  final Preferencias _preferencias;
  final ServicioDeNotificaciones _notificaciones;
  final ServicioDeTareas _tareas;
  final BusDeEventos? _bus;

  StreamSubscription<PrivacidadCambio>? _suscripcion;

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

  // Apagadas hasta que `cargar()` lea lo guardado, por la misma razón que
  // los avisos.
  bool _camaraActivada = false;
  bool get camaraActivada => _camaraActivada;

  bool _ubicacionActivada = false;
  bool get ubicacionActivada => _ubicacionActivada;

  /// Cuándo corrió la última tarea en segundo plano; `null` si nunca.
  DateTime? _ultimaTarea;
  DateTime? get ultimaTarea => _ultimaTarea;

  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    // Toda suscripción que se abre, se cierra.
    _suscripcion?.cancel();
    super.dispose();
  }

  /// Ajustes vive en un IndexedStack y lee las preferencias una sola vez:
  /// si el vecino autoriza la cámara desde el formulario, la copia de
  /// acá queda vieja. El bus es lo que la actualiza.
  void _escucharElBus() {
    _suscripcion = _bus?.de<PrivacidadCambio>().listen(
      _alCambiarLaPrivacidad,
      onError: (Object _) {},
    );
  }

  /// Si el valor que llega ya es el que tenemos, no se avisa: es el mismo
  /// criterio del `.distinct()` de conectividad_service.dart, no anunciar
  /// un cambio que no es un cambio. Pasa, por ejemplo, con el eco de lo
  /// que este mismo ViewModel publicó.
  void _alCambiarLaPrivacidad(PrivacidadCambio evento) {
    switch (evento.funcion) {
      case FuncionDePrivacidad.camara:
        if (_camaraActivada == evento.activada) return;
        _camaraActivada = evento.activada;
      case FuncionDePrivacidad.ubicacion:
        if (_ubicacionActivada == evento.activada) return;
        _ubicacionActivada = evento.activada;
    }
    _avisar();
  }

  void _avisar() {
    if (!_descartado) notifyListeners();
  }

  Future<void> cargar() async {
    _avisosActivados = await _preferencias.avisosActivados();
    _camaraActivada = await _preferencias.camaraActivada();
    _ubicacionActivada = await _preferencias.ubicacionActivada();
    _hayPermiso = await _notificaciones.hayPermiso();
    _ultimaTarea = await _preferencias.ultimaTarea();
    _avisar();
  }

  /// Apagar la cámara no pide nada; encenderla tampoco: el diálogo del
  /// sistema, si hace falta, sale recién al sacar la foto.
  Future<void> cambiarCamara(bool activada) async {
    _camaraActivada = activada;
    _avisar();
    await _preferencias.guardarCamara(activada);
    _bus?.publicar(
      PrivacidadCambio(FuncionDePrivacidad.camara, activada: activada),
    );
  }

  Future<void> cambiarUbicacion(bool activada) async {
    _ubicacionActivada = activada;
    _avisar();
    await _preferencias.guardarUbicacion(activada);
    _bus?.publicar(
      PrivacidadCambio(FuncionDePrivacidad.ubicacion, activada: activada),
    );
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
