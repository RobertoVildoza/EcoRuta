import 'package:flutter/foundation.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/llamada_service.dart';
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
// Recibe sus tres dependencias por constructor, con el valor verdadero
// como valor por defecto. Ninguna tiene configuración, así que el valor
// por defecto alcanza para la app, y el parámetro deja la puerta abierta
// para pasarle versiones falsas en una prueba sin tener que arrastrarlas
// por cuatro constructores.
//
// La pantalla no pregunta nunca "¿es Android?": le pregunta a este
// ViewModel si se puede llamar.

class NuevoReporteViewModel extends ChangeNotifier {
  NuevoReporteViewModel({
    LlamadaService llamadaService = const LlamadaService(),
    Capacidades capacidades = const Capacidades(),
    Politicas politicas = const Politicas(),
    Preferencias? preferencias,
  }) : _llamadaService = llamadaService,
       _capacidades = capacidades,
       _politicas = politicas,
       _preferencias = preferencias;

  final LlamadaService _llamadaService;
  final Capacidades _capacidades;
  final Politicas _politicas;
  final Preferencias? _preferencias;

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
    notifyListeners();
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
      notifyListeners();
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
  /// La ubicación es opcional porque todavía no hay GPS, y porque aun
  /// cuando lo haya el vecino puede negar el permiso. Cuando entre
  /// `geolocator`, la pantalla se la pasa acá y no cambia nada más.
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
      latitud: latitud,
      longitud: longitud,
      descripcion: comentario.trim(),
    );
  }
}
