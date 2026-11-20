import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/repositories/reporte_repository.dart';
import '../../../data/services/conectividad_service.dart';
import '../../../data/services/notificaciones_service.dart';
import '../../../data/services/reloj.dart';
import '../../../data/services/tareas_service.dart';
import '../../../domain/deteccion_de_parecidos.dart';
import '../../../domain/eventos.dart';
import '../../../domain/models/punto.dart';
import '../../../domain/models/reporte.dart';
import '../../../domain/politica_de_avisos.dart';
import '../../core/estado_carga.dart';

// VIEWMODEL de "Mis reportes".
//
// Importa foundation.dart por ChangeNotifier, no material.dart: no
// conoce widgets ni BuildContext, así que se puede probar sin levantar
// una pantalla.
//
// Recibe cinco dependencias. El repositorio es obligatorio; las otras
// cuatro son opcionales y, si faltan, el ViewModel funciona igual sin
// avisar, sin encargar tareas y sin publicar eventos. Eso es lo que
// permite que las pruebas de la lista no tengan que armar media app.

class ReportesViewModel extends ChangeNotifier {
  ReportesViewModel({
    required ReporteRepository repositorio,
    ServicioDeNotificaciones? notificaciones,
    Preferencias? preferencias,
    ServicioDeTareas? tareas,
    BusDeEventos? bus,
    ServicioDeConectividad? conectividad,
    PoliticaDeAvisos politicaDeAvisos = const PoliticaDeAvisos(),
    DetectorDeParecidos detector = const DetectorDeParecidos(),
    Reloj reloj = const RelojDelSistema(),
    this.demoraDeEnvio = const Duration(seconds: 4),
    this.esperaTrasVolverLaRed = const Duration(seconds: 5),
  }) : _repositorio = repositorio,
       _detector = detector,
       _reloj = reloj,
       _notificaciones = notificaciones,
       _preferencias = preferencias,
       _tareas = tareas,
       _bus = bus,
       _conectividad = conectividad,
       _politicaDeAvisos = politicaDeAvisos {
    _escucharLaRed(conectividad);
  }

  /// Cuánto se espera, después de cargar un reporte, para el primer intento
  /// de envío con la app abierta.
  ///
  /// Llega por constructor para que las pruebas puedan ponerla en cero
  /// en vez de esperar cuatro segundos de verdad.
  final Duration demoraDeEnvio;

  /// Cuánto se espera, después de que vuelve la red, para reintentar.
  ///
  /// La interfaz de red vuelve ANTES que la conexión utilizable:
  /// connectivity_plus avisa, pero el cliente de Firestore todavía se cree
  /// offline y el envío falla. Se espera ese tiempo y, si igual falla, se
  /// vuelve a intentar una vez más tras otra espera igual.
  final Duration esperaTrasVolverLaRed;

  final ReporteRepository _repositorio;
  final ServicioDeNotificaciones? _notificaciones;
  final Preferencias? _preferencias;
  final ServicioDeTareas? _tareas;
  final BusDeEventos? _bus;
  final ServicioDeConectividad? _conectividad;
  final PoliticaDeAvisos _politicaDeAvisos;
  final DetectorDeParecidos _detector;
  final Reloj _reloj;

  EstadoCarga _estado = EstadoCarga.cargando;
  EstadoCarga get estado => _estado;

  List<Reporte> _reportes = [];
  List<Reporte> get reportes => List.unmodifiable(_reportes);

  String _idDestacado = '';
  String get idDestacado => _idDestacado;

  /// Los temporizadores de la cola sin conexión, para poder cancelarlos.
  final List<Timer> _timers = [];

  /// La suscripción a los cambios de red. Se cancela en `dispose`.
  StreamSubscription<bool>? _suscripcionDeRed;

  /// Los reportes que se están enviando ahora, para que el temporizador y
  /// el reintento por red no manden el mismo dos veces a la vez.
  final Set<String> _enviando = {};

  /// Las suscripciones al seguimiento, por id de reporte.
  ///
  /// Un mapa y no una lista: así un reporte no se sigue dos veces. Toda
  /// suscripción que se abre se cancela (al resolverse el reporte, al
  /// borrar todo o en `dispose`): si no, el Stream sigue emitiendo y
  /// avisando a un ViewModel que ya no existe.
  final Map<String, StreamSubscription<EstadoReporte>> _seguidos = {};

  // Si la pantalla se cierra mientras esperamos, el ViewModel se
  // descarta. Avisar después de eso es un error.
  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    _liberarEsperas();
    for (final Timer timer in _timers) {
      timer.cancel(); // si no, el Timer toca un modelo que ya no existe
    }
    _suscripcionDeRed?.cancel();
    _dejarDeSeguirATodos();
    super.dispose();
  }

  void _avisar() {
    if (_descartado) return;
    notifyListeners();
    if (_estado != EstadoCarga.cargando) _liberarEsperas();
  }

  /// Quienes esperan que la lista termine de cargar.
  final List<Completer<void>> _esperas = [];

  void _liberarEsperas() {
    for (final Completer<void> espera in _esperas) {
      if (!espera.isCompleted) espera.complete();
    }
    _esperas.clear();
  }

  // Lo que la vista lee

  int get pendientes => _reportes.where((r) => r.estaPendiente).length;

  bool get hayReportes => _reportes.isNotEmpty;

  /// Las categorías sin repetir, en el orden en que aparecen.
  List<String> get categorias =>
      _reportes.map((r) => r.categoria).toSet().toList();

  List<Reporte> deCategoria(String categoria) =>
      _reportes.where((r) => r.categoria == categoria).toList();

  /// Busca un reporte por id, esperando a que la lista termine de cargar.
  ///
  /// Hace falta por el arranque en frío: si el vecino toca un aviso con
  /// la app cerrada, el toque llega antes que los reportes. Devolver
  /// `null` en ese momento descartaría el toque en silencio. Si la carga
  /// no termina en 10 segundos o falla, devuelve `null`.
  Future<Reporte?> reportePorId(String id) async {
    if (_estado == EstadoCarga.cargando) {
      final Completer<void> espera = Completer<void>();
      _esperas.add(espera);
      await espera.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () {},
      );
    }
    return reporteActual(id);
  }

  /// La versión actual del reporte [id], o `null` si ya no está en la
  /// lista. Sin espera: es lo que lee una pantalla que ya está abierta.
  Reporte? reporteActual(String id) {
    for (final Reporte reporte in _reportes) {
      if (reporte.id == id) return reporte;
    }
    return null;
  }

  bool estaDestacado(Reporte reporte) => reporte.id == _idDestacado;

  // Comandos

  /// Busca si ya hay algo parecido a [nuevo] antes de guardarlo.
  ///
  /// Devuelve `null` cuando no hay nada parecido y se puede cargar sin
  /// más. Quien decide qué hacer con la respuesta es la pantalla: el
  /// ViewModel no abre diálogos.
  ///
  /// Mira dos fuentes: los reportes propios —que están en memoria— y los
  /// puntos del mapa, que son los que cargaron otros vecinos. Si el
  /// repositorio falla al traer los puntos, se sigue adelante: no vale
  /// la pena frenar una carga por esto.
  Future<Parecido?> buscarParecido(Reporte nuevo) async {
    List<Punto> puntos = const [];
    try {
      puntos = await _repositorio.obtenerPuntos();
    } catch (_) {
      // Sin puntos, igual se revisan los reportes propios.
    }

    return _detector.buscar(
      nuevo: nuevo,
      propios: _reportes,
      puntos: puntos,
      ahora: _reloj.ahora(),
    );
  }

  Future<void> cargar() async {
    _estado = EstadoCarga.cargando;
    _avisar();
    try {
      _reportes = await _repositorio.obtenerReportes();
      _estado = EstadoCarga.exito;
      _seguirALosAbiertos();
      unawaited(_reintentarSiHayRed());
    } catch (_) {
      _estado = EstadoCarga.error;
    } finally {
      // En el finally: la pantalla sale de "cargando" aunque el
      // repositorio haya fallado.
      _avisar();
    }
  }

  /// Guarda un reporte nuevo y programa su envío.
  ///
  /// Nace pendiente y sin número. Pasan tres cosas más:
  ///
  /// 1. Se le encarga al sistema que lo suba cuando haya red, aunque el
  ///    vecino cierre la app. Esa es la única forma de que un reporte
  ///    cargado en un subsuelo sin señal llegue al municipio.
  /// 2. Se avisa al resto de la app con el bus, para que el mapa muestre
  ///    el punto nuevo.
  /// 3. Con la app abierta, a los [demoraDeEnvio] se intenta enviarlo. El
  ///    repositorio pregunta antes si hay red: sin red el envío falla y el
  ///    reporte sigue pendiente, y lo reintenta la app cuando vuelve la
  ///    red o, con la app cerrada, la tarea del punto 1.
  Future<void> agregar(Reporte nuevo) async {
    await _repositorio.agregar(nuevo);
    _reportes = await _repositorio.obtenerReportes();
    _avisar();

    await _tareas?.registrarEnvioDePendientes();
    _bus?.publicar(ReporteCreado(nuevo));

    _timers.add(Timer(demoraDeEnvio, () => _enviarPendiente(nuevo.id)));
  }

  /// Reintenta los pendientes cuando vuelve la red con la app abierta.
  ///
  /// El Stream solo avisa de los CAMBIOS: para el pendiente que quedó de
  /// una sesión anterior, `cargar` pregunta cómo está la red ahora (ver
  /// `_reintentarSiHayRed`). Con la app cerrada los sube la tarea de fondo
  /// (ver `tarea_de_fondo.dart`).
  void _escucharLaRed(ServicioDeConectividad? conectividad) {
    _suscripcionDeRed = conectividad?.cambios.listen((bool hayRed) {
      if (hayRed) unawaited(_reintentarTrasVolverLaRed());
    }, onError: (Object _) {});
  }

  /// Al cargar la lista: si hay red, sube los pendientes que quedaron.
  ///
  /// Sin servicio de conectividad no se reintenta nada: no se puede saber
  /// si hay red, y mandar a ciegas es lo que este chequeo evita.
  Future<void> _reintentarSiHayRed() async {
    final ServicioDeConectividad? conectividad = _conectividad;
    if (conectividad == null) return;
    try {
      if (!await conectividad.hayRed().timeout(const Duration(seconds: 5))) {
        return;
      }
    } catch (error) {
      debugPrint('[envio] no se pudo saber si hay red: $error');
      return;
    }
    await _reintentarPendientes();
  }

  /// Espera, reintenta y, si algo falló, espera y reintenta UNA vez más.
  /// Dos intentos espaciados alcanzan: no es un sistema de reintentos.
  Future<void> _reintentarTrasVolverLaRed() async {
    for (int intento = 1; intento <= 2; intento++) {
      await _esperar(esperaTrasVolverLaRed);
      if (_descartado) return;

      debugPrint('[envio] volvió la red: intento $intento de 2');
      if (await _reintentarPendientes() == 0) return;
    }
  }

  /// Una espera que `dispose` puede cancelar: el temporizador está en
  /// `_timers`.
  Future<void> _esperar(Duration duracion) {
    final Completer<void> espera = Completer<void>();
    _timers.add(Timer(duracion, espera.complete));
    return espera.future;
  }

  /// Envía los pendientes y devuelve cuántos fallaron.
  Future<int> _reintentarPendientes() async {
    final List<String> ids = [
      for (final Reporte reporte in _reportes)
        if (reporte.estado == EstadoReporte.pendiente) reporte.id,
    ];
    debugPrint('[envio] ${ids.length} pendientes para enviar');
    int fallaron = 0;
    for (final String id in ids) {
      if (!await _enviarPendiente(id)) fallaron++;
    }
    return fallaron;
  }

  /// Envía el reporte [id]. Devuelve `false` solo si el envío falló: que
  /// ya hubiera salido, o estuviera saliendo, no es un fallo.
  Future<bool> _enviarPendiente(String id) async {
    if (_descartado || !_enviando.add(id)) return true;
    try {
      // Si ya salió (el temporizador y la red pueden llegar los dos), no
      // se manda otra vez.
      if (reporteActual(id)?.estado != EstadoReporte.pendiente) return true;

      await _repositorio.enviarPendiente(id);
      _reportes = await _repositorio.obtenerReportes();
    } catch (error) {
      // Sigue pendiente hasta que vuelva la red.
      debugPrint('[envio] $id sigue pendiente: $error');
      return false;
    } finally {
      _enviando.remove(id);
    }
    debugPrint('[envio] $id enviado');
    _avisar();
    _seguir(id);
    return true;
  }

  /// Sigue a todos los reportes que todavía pueden cambiar.
  ///
  /// Sin esto, solo se seguía a los creados en esta sesión: un reporte que
  /// viene de la base cambiaba en el servidor y nadie lo escuchaba, así
  /// que el estado se veía al actualizar pero el aviso nunca salía.
  ///
  /// Los pendientes se saltean: todavía no existen en el servidor, y se
  /// siguen cuando se envían.
  void _seguirALosAbiertos() {
    if (_descartado) return;
    for (final Reporte reporte in _reportes) {
      if (reporte.estaResuelto || reporte.estado == EstadoReporte.pendiente) {
        continue;
      }
      _seguir(reporte.id);
    }
  }

  void _dejarDeSeguirATodos() {
    for (final StreamSubscription<EstadoReporte> s in _seguidos.values) {
      s.cancel();
    }
    _seguidos.clear();
  }

  /// Se queda escuchando los cambios de estado del reporte [id].
  ///
  /// Acá está la diferencia con `cargar()`: eso es un Future, una
  /// respuesta y se terminó. Esto es un Stream, y la pantalla se va
  /// actualizando sola cada vez que el municipio mueve el reporte.
  void _seguir(String id) {
    // Un reporte se sigue una sola vez: `cargar` corre cada vez que se
    // actualiza la lista y `_enviarPendiente` también llega acá.
    if (_descartado || _seguidos.containsKey(id)) return;

    _seguidos[id] = _repositorio
        .seguirEstado(id)
        .listen(
          (estado) => _alCambiarEstado(id, estado),
          // Sin onError, un error del Stream queda sin atrapar y en modo
          // depuración puede cortar la app.
          onError: (Object _) {},
          // Si el Stream termina solo, ya no hay nada que cancelar.
          onDone: () => _seguidos.remove(id),
        );
  }

  Future<void> _alCambiarEstado(String id, EstadoReporte estado) async {
    int i = _reportes.indexWhere((reporte) => reporte.id == id);
    if (i == -1) return; // lo borraron mientras lo seguíamos

    // Al pasar a resuelto el repositorio guarda la fecha de resolución
    // antes de emitir el estado. Copiar solo el estado dejaba la lista sin
    // esa fecha hasta la próxima carga: las métricas y el detalle la usan.
    DateTime? fechaResolucion;
    if (estado == EstadoReporte.resuelto &&
        _reportes[i].fechaResolucion == null) {
      fechaResolucion = await _fechaDeResolucion(id);
      if (_descartado) return;
      // Mientras se esperaba, la lista pudo cambiar.
      i = _reportes.indexWhere((reporte) => reporte.id == id);
      if (i == -1) return;
    }

    // La lista que entrega el repositorio no se puede modificar, así que
    // armamos una nueva con el reporte cambiado.
    final Reporte actualizado = _reportes[i].copiarCon(
      estado: estado,
      fechaResolucion: fechaResolucion,
    );
    _reportes = [..._reportes]..[i] = actualizado;
    _avisar();

    _bus?.publicar(ReporteCambioDeEstado(actualizado));

    // Un reporte resuelto no cambia más: se deja de escuchar.
    if (estado == EstadoReporte.resuelto) {
      unawaited(_seguidos.remove(id)?.cancel());
    }

    // unawaited: el callback de listen no puede esperar y el aviso no debe
    // frenar la pantalla.
    unawaited(_avisarSiCorresponde(actualizado));
  }

  /// La fecha de resolución que el repositorio tiene de [id]. Se la pedimos
  /// a él y no al reloj: una segunda fecha calculada acá sería otra copia.
  /// Si no se puede leer devuelve `null`, y la próxima carga la trae.
  Future<DateTime?> _fechaDeResolucion(String id) async {
    try {
      final List<Reporte> reportes = await _repositorio.obtenerReportes();
      for (final Reporte reporte in reportes) {
        if (reporte.id == id) return reporte.fechaResolucion;
      }
    } catch (_) {
      // Sin la fecha el reporte igual pasa a resuelto.
    }
    return null;
  }

  /// Muestra la notificación, si corresponde mostrarla.
  ///
  /// Tres condiciones, y las tres son distintas: que esta copia de la
  /// app tenga con qué avisar, que la política diga que ese estado
  /// merece interrumpir, y que el vecino no haya apagado los avisos.
  Future<void> _avisarSiCorresponde(Reporte reporte) async {
    final ServicioDeNotificaciones? servicio = _notificaciones;
    final Preferencias? preferencias = _preferencias;
    // Cada `return` dice por qué: un aviso que no sale sin dejar rastro es
    // lo que hizo falta rastrear a mano.
    if (servicio == null || preferencias == null) {
      debugPrint('[avisos] ${reporte.id}: sin servicio de avisos inyectado');
      return;
    }

    if (!_politicaDeAvisos.debeAvisar(reporte.estado)) {
      debugPrint(
        '[avisos] ${reporte.id}: "${reporte.estado.name}" no merece '
        'interrumpir',
      );
      return;
    }
    if (!await preferencias.avisosActivados()) {
      debugPrint('[avisos] ${reporte.id}: el vecino apagó los avisos');
      return;
    }

    debugPrint('[avisos] ${reporte.id}: aviso de ${reporte.estado.name}');
    await servicio.mostrar(
      id: _politicaDeAvisos.idDeAviso(reporte),
      titulo: _politicaDeAvisos.tituloPara(reporte),
      cuerpo: _politicaDeAvisos.cuerpoPara(reporte),
      payload: _politicaDeAvisos.payloadPara(reporte),
    );
  }

  void alternarDestacado(String id) {
    _idDestacado = (_idDestacado == id) ? '' : id;
    _avisar();
  }

  Future<void> borrarTodo() async {
    // Los reportes ya no existen: nadie tiene que seguir escuchándolos.
    _dejarDeSeguirATodos();
    await _repositorio.borrarTodos();
    _reportes = await _repositorio.obtenerReportes();
    _idDestacado = '';
    _avisar();
  }
}
