import 'package:flutter/foundation.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/llamada_service.dart';
import '../../../data/services/ubicacion_service.dart';
import '../../../domain/models/borrador.dart';
import '../../../domain/models/reporte.dart';
import '../../../plataforma/capacidades.dart';
import '../../../plataforma/politicas.dart';

// VIEWMODEL del formulario de nuevo reporte.
//
// Guarda qué tipo eligió el vecino, valida lo que escribió y arma el
// Reporte. El texto de los campos se queda en la vista: es estado de
// interfaz puro y no le importa a nadie más.
//
// Recibe sus dependencias por constructor, con el valor verdadero como
// valor por defecto cuando lo tiene. Las que no lo tienen son opcionales
// y nulas: la pantalla pregunta antes de ofrecer el botón.
//
// La pantalla no pregunta nunca "¿es Android?": le pregunta a este
// ViewModel si se puede llamar y si se puede ubicar.

class NuevoReporteViewModel extends ChangeNotifier {
  NuevoReporteViewModel({
    LlamadaService llamadaService = const LlamadaService(),
    Capacidades capacidades = const Capacidades(),
    Politicas politicas = const Politicas(),
    Preferencias? preferencias,
    ServicioDeUbicacion? ubicacion,
  }) : _llamadaService = llamadaService,
       _capacidades = capacidades,
       _politicas = politicas,
       _preferencias = preferencias,
       _ubicacion = ubicacion;

  final LlamadaService _llamadaService;
  final Capacidades _capacidades;
  final Politicas _politicas;
  final Preferencias? _preferencias;
  final ServicioDeUbicacion? _ubicacion;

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

  // ------------------------------------------------------------------
  // La ubicación
  // ------------------------------------------------------------------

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
  /// mostró y se limpió.
  String? _mensajeDeUbicacion;
  String? get mensajeDeUbicacion => _mensajeDeUbicacion;

  /// Si esta app puede ofrecer el botón de "usar mi ubicación".
  ///
  /// Mientras no haya servicio enchufado, la pantalla no muestra el
  /// botón en lugar de mostrarlo roto.
  bool get puedeUbicar => _ubicacion != null;

  /// Le pide la ubicación al teléfono y la guarda para el reporte.
  ///
  /// Devuelve el resultado crudo por si la pantalla quiere hacer algo
  /// más con un caso puntual —ofrecer abrir los ajustes, por ejemplo—,
  /// pero deja listo el mensaje para el caso normal, que es mostrarlo
  /// y nada más.
  Future<ResultadoDeUbicacion?> ubicarme() async {
    final ServicioDeUbicacion? servicio = _ubicacion;
    if (servicio == null) return null;

    _buscandoUbicacion = true;
    _mensajeDeUbicacion = null;
    _avisar();

    final ResultadoDeUbicacion resultado = await servicio.ubicacionActual();

    // El switch es exhaustivo porque ResultadoDeUbicacion es `sealed`:
    // si mañana aparece un caso nuevo, el compilador avisa acá y no se
    // nos escapa un final sin mensaje.
    switch (resultado) {
      case UbicacionObtenida(:final latitud, :final longitud):
        _latitud = latitud;
        _longitud = longitud;
        _mensajeDeUbicacion = 'Listo, tomamos tu ubicación.';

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

      case UbicacionTardoDemasiado():
        _mensajeDeUbicacion =
            'El teléfono tardó demasiado en ubicarte. Probá de nuevo o '
            'escribí la dirección.';
    }

    _buscandoUbicacion = false;
    _avisar();
    return resultado;
  }

  /// Abre los ajustes del sistema, para el "no" definitivo.
  Future<void> abrirAjustesDeUbicacion() async {
    await _ubicacion?.abrirAjustesDelSistema();
  }

  /// Tira la ubicación tomada: el vecino prefiere escribir la dirección.
  void olvidarUbicacion() {
    _latitud = null;
    _longitud = null;
    _mensajeDeUbicacion = null;
    _avisar();
  }

  // ------------------------------------------------------------------
  // El borrador
  // ------------------------------------------------------------------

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
  String? validar(String direccion) {
    if (!hayTipoElegido) return 'Elegí qué tipo de problema es.';
    if (direccion.trim().isEmpty) return 'Indicá dónde está el problema.';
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

    return Reporte(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      titulo: tipoElegido,
      direccion: direccion.trim(),
      categoria: tipoElegido,
      estado: EstadoReporte.pendiente,
      numero: sinNumero,
      fechaAlta: DateTime.now(),
      zona: zonaSinDeterminar,
      latitud: latitud ?? _latitud,
      longitud: longitud ?? _longitud,
      descripcion: comentario.trim(),
    );
  }
}
