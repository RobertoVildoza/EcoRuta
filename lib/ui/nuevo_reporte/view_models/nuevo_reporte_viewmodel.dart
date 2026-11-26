import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/camara_service.dart';
import '../../../data/services/geocodificacion_service.dart';
import '../../../data/services/llamada_service.dart';
import '../../../data/services/ubicacion_service.dart';
import '../../../domain/eventos.dart';
import '../../../domain/models/borrador.dart';
import '../../../domain/models/reporte.dart';
import '../../../plataforma/capacidades.dart';
import '../../../plataforma/politicas.dart';

// VIEWMODEL del formulario de nuevo reporte.
//
// Guarda el tipo elegido, valida y arma el Reporte. El texto de los campos
// queda en la vista (estado de interfaz puro).
//
// Las dependencias sin configuración (discador, capacidades, políticas,
// ubicación) traen la real por defecto y se reemplazan en una prueba; las
// que tienen configuración (preferencias) vienen de afuera.
//
// La pantalla nunca pregunta "¿es Android?": pregunta si se puede llamar y
// pide la ubicación sin saber de dónde sale.

class NuevoReporteViewModel extends ChangeNotifier {
  NuevoReporteViewModel({
    LlamadaService llamadaService = const LlamadaService(),
    Capacidades capacidades = const Capacidades(),
    Politicas politicas = const Politicas(),
    // Sin valor por defecto a propósito: con una simulada, olvidarse de
    // inyectar la real dejaría la app andando con un botón que no abre
    // nada. Que no compile es mejor que fallar sin aviso.
    required ServicioDeCamara camara,
    // Sin valor por defecto, por la misma razón: una simulada que se
    // cuela en producción devuelve siempre la misma calle.
    required ServicioDeGeocodificacion geocodificacion,
    // Sin valor por defecto, por la misma razón: solo main.dart sabe cómo
    // está armada la app, y un GPS real por defecto abriría el permiso y
    // el hardware sin que nadie lo haya decidido.
    required ServicioDeUbicacion ubicacion,
    Preferencias? preferencias,
    BusDeEventos? bus,
  }) : _llamadaService = llamadaService,
       _capacidades = capacidades,
       _politicas = politicas,
       _ubicacion = ubicacion,
       _camara = camara,
       _geocodificacion = geocodificacion,
       _preferencias = preferencias,
       _bus = bus;

  final LlamadaService _llamadaService;
  final Capacidades _capacidades;
  final Politicas _politicas;
  final ServicioDeUbicacion _ubicacion;
  final ServicioDeCamara _camara;
  final ServicioDeGeocodificacion _geocodificacion;
  final Preferencias? _preferencias;
  final BusDeEventos? _bus;

  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }

  /// Avisa solo si la pantalla sigue viva.
  ///
  /// Hace falta porque `ubicarme` espera al teléfono: si el vecino
  /// cierra el formulario mientras tanto, avisarle a un ChangeNotifier
  /// ya descartado lanza una excepción.
  void _avisar() {
    if (!_descartado) notifyListeners();
  }

  String? _tipo;
  String? get tipo => _tipo;

  /// Sin valor por defecto: que nadie mande un tipo sin mirarlo.
  bool get hayTipoElegido => _tipo != null;

  /// Si el tipo elegido es el que exige llamar al 911 antes que reportar.
  bool get esAccidente => _tipo == tipoAccidente;

  String get numeroDeEmergencias => _politicas.numeroDeEmergencias;

  String get avisoDeNoEmergencia => _politicas.avisoDeNoEmergencia;

  /// Si tiene sentido ofrecer el botón de llamar en este dispositivo.
  ///
  /// Donde no hay discador, la vista muestra el número para marcarlo a
  /// mano: es mejor eso que un botón que no hace nada.
  bool get puedeLlamar => _capacidades.puedeLlamar;

  void elegirTipo(String nuevo) {
    _tipo = nuevo;
    _avisar();
  }

  // Lo que el vecino autorizó
  //
  // Apagadas hasta que `cargarAutorizaciones` lea lo guardado: la app no
  // usa la cámara ni la ubicación sin autorización. Es una preferencia de
  // la app y no el permiso del sistema. Y como el ViewModel no tiene
  // BuildContext, no puede preguntar: expone si está habilitada y la
  // pantalla es la que pregunta y después llama a `habilitar...`.

  bool _camaraActivada = false;
  bool get camaraActivada => _camaraActivada;

  bool _ubicacionActivada = false;
  bool get ubicacionActivada => _ubicacionActivada;

  Future<void> cargarAutorizaciones() async {
    final Preferencias? preferencias = _preferencias;
    if (preferencias == null) return;

    _camaraActivada = await preferencias.camaraActivada();
    _ubicacionActivada = await preferencias.ubicacionActivada();
    _avisar();
  }

  Future<void> habilitarCamara() async {
    _camaraActivada = true;
    _avisar();
    await _preferencias?.guardarCamara(true);
    // Ajustes lee las preferencias una sola vez: este aviso lo actualiza.
    _bus?.publicar(
      const PrivacidadCambio(FuncionDePrivacidad.camara, activada: true),
    );
  }

  Future<void> habilitarUbicacion() async {
    _ubicacionActivada = true;
    _avisar();
    await _preferencias?.guardarUbicacion(true);
    _bus?.publicar(
      const PrivacidadCambio(FuncionDePrivacidad.ubicacion, activada: true),
    );
  }

  // La ubicación

  double? _latitud;
  double? get latitud => _latitud;

  double? _longitud;
  double? get longitud => _longitud;

  bool get hayUbicacion => _latitud != null && _longitud != null;

  bool _buscandoUbicacion = false;
  bool get buscandoUbicacion => _buscandoUbicacion;

  /// Qué contarle al vecino de lo último que pasó con la ubicación.
  ///
  /// Null significa "no hay nada que decir": ni se intentó, o ya se
  /// limpió. El texto lo arma el ViewModel y la pantalla solo lo
  /// muestra; decidir qué decir es una regla, no una decoración.
  String? _mensajeDeUbicacion;
  String? get mensajeDeUbicacion => _mensajeDeUbicacion;

  /// Si lo único que queda es que el vecino lo habilite a mano.
  ///
  /// Es cierto en un solo caso: el permiso negado para siempre. En los
  /// otros tres volver a tocar el botón puede funcionar, así que ofrecer
  /// los ajustes sería mandarlo a dar una vuelta al pedo.
  bool _necesitaAjustes = false;
  bool get necesitaAjustes => _necesitaAjustes;

  /// La coordenada escrita, o null si todavía no hay ninguna.
  ///
  /// Seis decimales son unos diez centímetros: de sobra para que la
  /// cuadrilla encuentre el pozo, y corto como para que entre en una
  /// línea.
  ///
  /// La coordenada sale en el acto; la calle llega después, si llega
  /// (ver [calle]). La coordenada igual es el dato más útil de los dos:
  /// con ella se llega al lugar exacto.
  String? get ubicacionComoTexto {
    if (!hayUbicacion) return null;
    return '${_latitud!.toStringAsFixed(6)}, ${_longitud!.toStringAsFixed(6)}';
  }

  /// La calle de la coordenada, o null si todavía no llegó o no hay.
  ///
  /// Llega sola, después de [ubicarme]: nada espera por ella.
  String? _calle;
  String? get calle => _calle;

  /// Cuál es el pedido de calle vigente. Sirve para descartar la
  /// respuesta de uno viejo: si el vecino quitó la ubicación mientras
  /// Nominatim pensaba, esa calle ya no corresponde a nada.
  int _pedidoDeCalle = 0;

  /// Le pide la ubicación al teléfono y la guarda para el reporte.
  ///
  /// Devuelve el resultado crudo por si la pantalla quiere hacer algo
  /// más con un caso puntual, pero deja listo el mensaje para el caso
  /// normal, que es mostrarlo y nada más.
  ///
  /// Devuelve null, sin pedir nada, si el vecino no autorizó la
  /// ubicación: la pantalla tendría que haber preguntado antes.
  Future<ResultadoDeUbicacion?> ubicarme() async {
    if (!_ubicacionActivada) return null;

    _buscandoUbicacion = true;
    _mensajeDeUbicacion = null;
    _necesitaAjustes = false;
    _avisar();

    final ResultadoDeUbicacion resultado = await _ubicacion.ubicacionActual();

    // El switch es exhaustivo porque ResultadoDeUbicacion es `sealed`:
    // si mañana aparece un caso nuevo, el compilador avisa acá y no se
    // nos escapa un final sin mensaje.
    switch (resultado) {
      case UbicacionObtenida(:final latitud, :final longitud):
        _latitud = latitud;
        _longitud = longitud;
        _mensajeDeUbicacion = 'Listo, tomamos tu ubicación.';
        // Sin await a propósito: el formulario no espera a Nominatim.
        unawaited(_buscarCalle(latitud, longitud));

      case GpsApagado():
        _mensajeDeUbicacion =
            'Tenés la ubicación apagada en el teléfono. Prendela y '
            'probá de nuevo.';

      case PermisoNegado():
        _mensajeDeUbicacion =
            'Sin permiso de ubicación no podemos saber dónde estás. '
            'Podés escribir la dirección a mano.';

      case PermisoNegadoParaSiempre():
        _mensajeDeUbicacion =
            'Bloqueaste la ubicación para EcoRuta. Se vuelve a habilitar '
            'desde los ajustes del teléfono.';
        _necesitaAjustes = true;

      case UbicacionTardoDemasiado():
        _mensajeDeUbicacion =
            'El teléfono tardó demasiado en ubicarte. Probá de nuevo o '
            'escribí la dirección.';

      case NoSePudoUbicar():
        // El detalle no se muestra: al vecino no le sirve de nada leer
        // una excepción. Queda en la consola, que es donde sirve.
        _mensajeDeUbicacion =
            'No pudimos ubicarte. Probá de nuevo, o escribí la dirección '
            'a mano.';
    }

    _buscandoUbicacion = false;
    _avisar();
    return resultado;
  }

  /// Un solo pedido por cada ubicación tomada. Si falla o no hay calle,
  /// no pasa nada: la coordenada ya está.
  Future<void> _buscarCalle(double latitud, double longitud) async {
    final int pedido = ++_pedidoDeCalle;
    _calle = null;

    final ResultadoDeGeocodificacion resultado = await _geocodificacion
        .direccionDe(latitud: latitud, longitud: longitud);

    // Cerró el formulario o quitó la ubicación mientras esperaba.
    if (_descartado || pedido != _pedidoDeCalle) return;

    switch (resultado) {
      case DireccionEncontrada(:final direccion):
        _calle = direccion;
        _avisar();
      case SinDireccion():
        break;
      case NoSePudoConsultar(:final detalle):
        debugPrint('[geocodificacion] sin calle: $detalle');
    }
  }

  /// Abre los ajustes del sistema, para el "no" definitivo.
  Future<void> abrirAjustesDeUbicacion() {
    return _ubicacion.abrirAjustesDelSistema();
  }

  /// Tira la ubicación tomada: el vecino prefiere escribir la dirección.
  void olvidarUbicacion() {
    _latitud = null;
    _longitud = null;
    _calle = null;
    _pedidoDeCalle++;
    _mensajeDeUbicacion = null;
    _necesitaAjustes = false;
    _avisar();
  }

  // La foto

  Uint8List? _foto;
  Uint8List? get foto => _foto;

  bool get hayFoto => _foto != null;

  bool _sacandoFoto = false;
  bool get sacandoFoto => _sacandoFoto;

  /// Qué contarle al vecino si la foto falló. Null si no hay nada que
  /// decir.
  String? _mensajeDeFoto;
  String? get mensajeDeFoto => _mensajeDeFoto;

  /// Le pide una foto al sistema y la guarda para el reporte.
  ///
  /// Si el vecino cancela, o si la cámara falla, la foto anterior se
  /// queda: perder la que ya tenía por un intento fallido sería peor que
  /// no haber intentado.
  ///
  /// Devuelve null, sin abrir la cámara, si el vecino no la autorizó.
  Future<ResultadoDeFoto?> sacarFoto() async {
    if (!_camaraActivada) return null;

    _sacandoFoto = true;
    _mensajeDeFoto = null;
    _avisar();

    final ResultadoDeFoto resultado = await _camara.sacarFoto();

    switch (resultado) {
      case FotoTomada(:final bytes):
        _foto = bytes;

      case SinFoto():
        // Cancelar no es un error: no hay nada que mostrar.
        break;

      case NoSePudoSacarFoto():
        // El detalle queda en la consola, no se le muestra al vecino.
        _mensajeDeFoto =
            'No pudimos sacar la foto. Probá de nuevo; la foto es '
            'opcional.';
    }

    _sacandoFoto = false;
    _avisar();
    return resultado;
  }

  /// Tira la foto tomada: el reporte sale sin ninguna.
  void olvidarFoto() {
    _foto = null;
    _mensajeDeFoto = null;
    _avisar();
  }

  // El borrador

  /// Lee lo que el vecino había dejado escrito la última vez.
  ///
  /// Si recupera un tipo, lo deja elegido: la pantalla solo tiene que
  /// poner los dos textos en sus campos.
  Future<Borrador> recuperarBorrador() async {
    final Borrador? guardado = await _preferencias?.leerBorrador();
    if (guardado == null || guardado.estaVacio) return const Borrador();

    if (guardado.tipo.isNotEmpty) {
      _tipo = guardado.tipo;
      _avisar();
    }
    return guardado;
  }

  /// Guarda lo escrito, sin enviar nada.
  ///
  /// La pantalla llama a esto cuando la app deja de verse. Es el momento
  /// correcto: cuando el sistema la cierra ya no llega ningún aviso, y
  /// "al ocultarse" es lo único que pasa en todas las plataformas.
  Future<void> guardarBorrador({
    required String direccion,
    required String comentario,
  }) async {
    final Borrador borrador = Borrador(
      tipo: _tipo ?? '',
      direccion: direccion,
      comentario: comentario,
    );
    if (borrador.estaVacio) return;

    await _preferencias?.guardarBorrador(borrador);
  }

  /// Tira el borrador: el reporte ya se envió o el vecino lo descartó.
  Future<void> descartarBorrador() async {
    await _preferencias?.borrarBorrador();
  }

  /// Abre el discador con el número de emergencias cargado.
  ///
  /// Devuelve `false` si el sistema no pudo abrirlo; la vista decide qué
  /// mostrar en ese caso.
  Future<bool> llamarAEmergencias() {
    return _llamadaService.abrirDiscador(_politicas.numeroDeEmergencias);
  }

  /// El mensaje de error del formulario, o `null` si está completo.
  ///
  /// Haber tomado la ubicación alcanza: pedirle además que escriba la
  /// dirección sería pedirle dos veces lo mismo, y encima la segunda
  /// peor, porque lo que escriba a mano puede estar mal y la coordenada
  /// no.
  String? validar(String direccion) {
    if (!hayTipoElegido) return 'Elegí qué tipo de problema es.';
    if (direccion.trim().isEmpty && !hayUbicacion) {
      return 'Indicá dónde está el problema, o tomá tu ubicación.';
    }
    return null;
  }

  /// Arma el reporte, que nace pendiente y sin número.
  ///
  /// La fecha de alta se guarda acá, en el momento en que el vecino lo
  /// carga: es el dato que después alimenta las métricas del municipio.
  ///
  /// La ubicación sigue siendo opcional aunque haya GPS, porque el
  /// vecino puede negar el permiso o puede estar cargando desde su casa
  /// un problema que vio en otro lado. Si no se pasa una a mano, se usa
  /// la que haya tomado `ubicarme`.
  Reporte crearReporte({
    required String direccion,
    required String comentario,
    double? latitud,
    double? longitud,
  }) {
    final String tipoElegido = _tipo!;

    // Si no escribió nada pero tomó la ubicación, la dirección es la
    // coordenada: el reporte nunca sale sin un dónde.
    final String donde = direccion.trim().isEmpty
        ? (ubicacionComoTexto ?? '')
        : direccion.trim();

    return Reporte(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      titulo: tipoElegido,
      direccion: donde,
      categoria: tipoElegido,
      estado: EstadoReporte.pendiente,
      numero: sinNumero,
      fechaAlta: DateTime.now(),
      zona: zonaSinDeterminar,
      latitud: latitud ?? _latitud,
      longitud: longitud ?? _longitud,
      descripcion: comentario.trim(),
      foto: _foto,
    );
  }
}
