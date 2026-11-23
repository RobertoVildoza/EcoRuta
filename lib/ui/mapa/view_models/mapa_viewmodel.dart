import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/reporte_repository.dart';
import '../../../domain/eventos.dart';
import '../../../domain/models/punto.dart';
import '../../../domain/models/reporte.dart';
import '../../core/estado_carga.dart';
import '../../core/formato.dart';
import '../../core/mendoza.dart';

/// Qué se está mirando en el mapa. Vigentes y programados nunca se
/// muestran juntos: es un pedido explícito del municipio.
enum FiltroMapa { vigentes, programados }

// VIEWMODEL del mapa. Guarda qué se está filtrando y cuándo fue la
// última actualización, y entrega la lista de puntos ya filtrada.
//
// Escucha el bus de eventos para enterarse de los reportes que carga el
// vecino. El mapa y "Mis reportes" tienen cada uno su ViewModel y no se
// conocen: el bus es lo que permite que uno reaccione a lo que hizo el
// otro sin que ninguno de los dos tenga una referencia del otro.

class MapaViewModel extends ChangeNotifier {
  MapaViewModel({required ReporteRepository repositorio, BusDeEventos? bus})
    : _repositorio = repositorio,
      _bus = bus {
    _escucharElBus();
  }

  /// Cada cuánto se recalcula el texto de "hace X min".
  static const Duration intervaloDelReloj = Duration(seconds: 30);

  final ReporteRepository _repositorio;
  final BusDeEventos? _bus;

  EstadoCarga _estado = EstadoCarga.cargando;
  EstadoCarga get estado => _estado;

  List<Punto> _puntos = [];

  FiltroMapa _filtro = FiltroMapa.vigentes;
  FiltroMapa get filtro => _filtro;

  bool _verVecinos = true;
  bool get verVecinos => _verVecinos;

  DateTime _actualizado = DateTime.now();

  Timer? _reloj;
  StreamSubscription<ReporteCreado>? _suscripcion;
  final Random _azar = Random();
  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    _reloj?.cancel();
    // Toda suscripción que se abre, se cierra. Es la misma regla del
    // removeListener de ChangeNotifier.
    _suscripcion?.cancel();
    super.dispose();
  }

  void _avisar() {
    if (!_descartado) notifyListeners();
  }

  // Lo que la vista lee

  /// Si hay algún punto, sin mirar el filtro.
  ///
  /// Distinto de `puntosVisibles.isEmpty`: un filtro que no devuelve nada
  /// es un estado normal, y un mapa sin ningún punto, no.
  bool get hayPuntos => _puntos.isNotEmpty;

  /// Los puntos que corresponden al filtro actual.
  List<Punto> get puntosVisibles {
    return _puntos.where((punto) {
      if (punto.esDeVecino) return _verVecinos;
      return punto.programado == (_filtro == FiltroMapa.programados);
    }).toList();
  }

  /// "En vivo" o "Actualizado hace X min", según la antigüedad del dato.
  String get antiguedad =>
      antiguedadTexto(DateTime.now().difference(_actualizado));

  bool get enVivo =>
      DateTime.now().difference(_actualizado).inMinutes < minutosEnVivo;

  // Comandos

  Future<void> cargar() async {
    _estado = EstadoCarga.cargando;
    _avisar();
    try {
      _puntos = await _repositorio.obtenerPuntos();
      _actualizado = DateTime.now();
      _estado = EstadoCarga.exito;
      _arrancarReloj();
    } catch (_) {
      _estado = EstadoCarga.error;
    } finally {
      _avisar();
    }
  }

  void cambiarFiltro(FiltroMapa nuevo) {
    _filtro = nuevo;
    _avisar();
  }

  void alternarVecinos(bool mostrar) {
    _verVecinos = mostrar;
    _avisar();
  }

  /// Se suscribe a los reportes que va cargando el vecino.
  ///
  /// `de<ReporteCreado>()` filtra el bus: de todos los eventos de la
  /// app, solo nos interesan estos.
  void _escucharElBus() {
    _suscripcion = _bus?.de<ReporteCreado>().listen(
      (evento) => _agregarPuntoDelVecino(evento.reporte),
      onError: (Object _) {},
    );
  }

  /// Dibuja en el mapa el reporte que el vecino acaba de cargar.
  ///
  /// Si el reporte trae coordenada —porque el vecino tocó "usar mi
  /// ubicación"— el punto va exactamente ahí. Si no la trae, cae en un
  /// lugar al azar cerca del centro: es mentira, pero una dirección
  /// escrita a mano no se puede convertir en coordenada sin un servicio
  /// de geocodificación que todavía no tenemos, y dejar el reporte
  /// afuera del mapa sería peor.
  ///
  /// El punto no sale del repositorio, y es a propósito: así el vecino ve
  /// su reporte sin esperar al refresco. El siguiente `cargar()` lo
  /// reemplaza por lo que traiga Firestore.
  void _agregarPuntoDelVecino(Reporte reporte) {
    _puntos = [
      ..._puntos,
      Punto(
        tipo: TipoPunto.vecino,
        titulo: reporte.titulo,
        detalle: 'Lo acabás de reportar · ${reporte.direccion}',
        latitud: reporte.latitud ?? latitudCentroMendoza + _desvio(),
        longitud: reporte.longitud ?? longitudCentroMendoza + _desvio(),
      ),
    ];
    _avisar();
  }

  /// Un desvío de hasta unas quince cuadras para los dos lados.
  double _desvio() => (_azar.nextDouble() - 0.5) * 0.02;

  /// Redibuja cada medio minuto para recalcular "hace X min".
  ///
  /// No vuelve a pedir datos: solo cambia el texto. Se arranca una sola
  /// vez y se cancela en dispose.
  void _arrancarReloj() {
    _reloj ??= Timer.periodic(intervaloDelReloj, (_) => _avisar());
  }
}
