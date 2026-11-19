import 'dart:async'; // por el .wait de los records
import 'package:flutter/foundation.dart';

import '../../domain/models/punto.dart';
import '../../domain/models/reporte.dart';
import '../db/punto_dao.dart';
import '../db/reporte_dao.dart';
import '../services/conectividad_service.dart';
import '../services/reloj.dart';
import '../services/reporte_service.dart';
import 'reporte_repository.dart';

// REPOSITORIO (capa de datos)
// · Es la fuente de verdad de los reportes y de los puntos del mapa.
// · Recibe el servicio por constructor: no sabe si es la API del
//   municipio, un archivo local o una fuente que falla.
// · Es el único que ve el JSON y las filas de la base: convierte las dos
//   cosas en objetos de dominio.
// · Guarda una caché en memoria para no repetir pedidos, y una copia en
//   la base para que el vecino vea algo cuando abre la app sin señal.
// · Le pone un límite de espera a cada pedido: sin eso, con mala señal
//   la pantalla se queda cargando para siempre.
//
// Los DAO son opcionales a propósito. En la web no hay sqflite, así que
// ahí el repositorio corre sin ellos y funciona igual, solo que sin
// guardar nada. Quién decide eso es `Capacidades`, en main.dart.

/// El envío no salió porque el teléfono no tiene red.
class SinRedException implements Exception {
  const SinRedException();

  @override
  String toString() => 'SinRedException: sin red, el reporte sigue pendiente';
}

class ReporteRepositoryRemoto implements ReporteRepository {
  ReporteRepositoryRemoto(
    this._service, {
    ReporteDao? reporteDao,
    PuntoDao? puntoDao,
    ServicioDeConectividad? conectividad,
    Reloj reloj = const RelojDelSistema(),
  }) : _reporteDao = reporteDao,
       _puntoDao = puntoDao,
       _conectividad = conectividad,
       _reloj = reloj;

  /// Cuánto esperamos una respuesta antes de darla por perdida.
  ///
  /// Si se vence, `timeout` lanza y el ViewModel pasa al estado de error,
  /// que es lo mismo que hace cuando falla la red. Para el vecino es la
  /// misma cosa: no llegaron los datos.
  static const Duration limiteDeEspera = Duration(seconds: 6);

  final ReporteService _service;
  final ReporteDao? _reporteDao;
  final PuntoDao? _puntoDao;
  final ServicioDeConectividad? _conectividad;
  final Reloj _reloj;

  List<Reporte>? _reportes;
  List<Punto>? _puntos;

  /// Si esta copia de la app guarda los datos en el teléfono.
  bool get guardaLocalmente => _reporteDao != null;

  // Lectura

  @override
  Future<List<Reporte>> obtenerReportes() async {
    final List<Reporte>? enCache = _reportes;
    if (enCache != null) return List.unmodifiable(enCache);

    // Primero lo que ya está en el teléfono: es instantáneo y funciona
    // sin señal. Si no hay nada guardado todavía, vamos al servicio.
    final List<Reporte> guardados =
        await _reporteDao?.obtenerTodos() ?? const [];
    if (guardados.isNotEmpty) {
      _reportes = guardados;
      return List.unmodifiable(guardados);
    }

    return List.unmodifiable(await _pedirReportesAlServicio());
  }

  @override
  Future<List<Punto>> obtenerPuntos() async {
    final List<Punto>? enCache = _puntos;
    if (enCache != null) return List.unmodifiable(enCache);

    final List<Punto> guardados = await _puntoDao?.obtenerTodos() ?? const [];
    if (guardados.isNotEmpty) {
      _puntos = guardados;
      return List.unmodifiable(guardados);
    }

    return List.unmodifiable(await _pedirPuntosAlServicio());
  }

  @override
  Future<void> refrescar() async {
    // La caché de reportes NO se tira acá: `_pedirReportesAlServicio`
    // necesita saber qué teníamos para no perder lo del vecino.
    _puntos = null;

    // Los dos pedidos salen juntos, así la espera es la del más lento y
    // no la suma de los dos. Devuelven tipos distintos (reportes y
    // puntos), así que acá va `.wait` sobre un record: `Future.wait`
    // sobre una lista obligaría a tratarlos como un tipo común.
    //
    // Van directo al servicio y no a `obtenerReportes`: refrescar es
    // justamente pedirle al municipio lo último, salteando la copia
    // local.
    try {
      await (_pedirReportesAlServicio(), _pedirPuntosAlServicio()).wait;
    } catch (_) {
      // Si alguno falla, las cachés quedan vacías: la próxima lectura lo
      // vuelve a intentar y es el ViewModel el que muestra el error. Lo
      // del vecino no se pierde: sigue en la base, que solo se reescribe
      // cuando el pedido salió bien.
      _reportes = null;
      _puntos = null;
      return;
    }
  }

  /// Le pide los reportes al municipio y actualiza las dos copias.
  ///
  /// Lo que manda el municipio reemplaza a lo del municipio, pero los
  /// reportes del vecino se conservan: mientras no haya servidor al que
  /// subirlos, su lista no los puede traer, y pisarla encima los
  /// borraría de la base. Es lo que pasaba al tocar Actualizar o al
  /// volver a la app.
  ///
  /// Sin servidor no hay forma de distinguir un reporte del vecino de
  /// una copia vieja del municipio, así que el criterio es prudente: lo
  /// que la respuesta no trae, se conserva.
  Future<List<Reporte>> _pedirReportesAlServicio() async {
    final List<Reporte> teniamos =
        _reportes ?? await _reporteDao?.obtenerTodos() ?? const <Reporte>[];

    final List<Map<String, dynamic>> crudos = await _service
        .obtenerReportes()
        .timeout(limiteDeEspera);
    final List<Reporte> delMunicipio = _conservandoLasFotos(
      _convertir(crudos, Reporte.desdeJson, 'reporte'),
      teniamos,
    );

    final Set<String> idsDelMunicipio = {
      for (final Reporte reporte in delMunicipio) reporte.id,
    };
    final List<Reporte> propios = teniamos
        .where((reporte) => !idsDelMunicipio.contains(reporte.id))
        .toList();

    // Los propios van primero, igual que en `agregar`: son los más
    // nuevos y son los que el vecino quiere ver arriba.
    final List<Reporte> reportes = [...propios, ...delMunicipio];

    _reportes = reportes;
    await _reporteDao?.guardarTodos(reportes);
    return reportes;
  }

  /// Le devuelve a cada reporte del municipio la foto que teníamos acá.
  ///
  /// El JSON del municipio no trae fotos: la foto existe solo en este
  /// teléfono. Sin esto, en cuanto el municipio reconoce el reporte la
  /// versión nueva reemplaza a la local y la foto desaparece. Si la
  /// versión nueva trajera una propia, esa gana.
  List<Reporte> _conservandoLasFotos(
    Iterable<Reporte> delMunicipio,
    List<Reporte> locales,
  ) {
    final Map<String, Uint8List> fotosLocales = {
      for (final Reporte reporte in locales)
        if (reporte.foto != null) reporte.id: reporte.foto!,
    };
    return [
      for (final Reporte reporte in delMunicipio)
        if (reporte.foto == null && fotosLocales.containsKey(reporte.id))
          reporte.copiarCon(foto: fotosLocales[reporte.id])
        else
          reporte,
    ];
  }

  /// Convierte cada documento y se salta el que no se puede leer.
  ///
  /// Un solo documento mal escrito (un estado que no existe, un campo con
  /// el tipo equivocado) no puede dejar la pantalla vacía: se descarta ese
  /// y el resto se carga. Se atrapa `Object` y no `Exception` porque un
  /// tipo equivocado lanza `TypeError`, que es un `Error`.
  ///
  /// No se salta en silencio: cada descarte queda en el log con cuál fue y
  /// por qué.
  List<T> _convertir<T>(
    Iterable<Map<String, dynamic>> crudos,
    T Function(Map<String, dynamic>) convertir,
    String nombre,
  ) {
    final List<T> convertidos = [];
    for (final Map<String, dynamic> crudo in crudos) {
      try {
        convertidos.add(convertir(crudo));
      } catch (error) {
        debugPrint('[datos] $nombre salteado ($crudo): $error');
      }
    }
    return convertidos;
  }

  Future<List<Punto>> _pedirPuntosAlServicio() async {
    final List<Map<String, dynamic>> crudos = await _service
        .obtenerPuntos()
        .timeout(limiteDeEspera);
    final List<Punto> puntos = _convertir(crudos, Punto.desdeJson, 'punto');
    _puntos = puntos;
    await _puntoDao?.guardarTodos(puntos);
    return puntos;
  }

  // Escritura

  @override
  Future<void> agregar(Reporte nuevo) async {
    final List<Reporte> reportes = await _listaEditable();
    reportes.insert(0, nuevo);
    await _reporteDao?.guardar(nuevo);
  }

  @override
  Future<void> enviarPendiente(String id) async {
    final List<Reporte> reportes = await _listaEditable();
    final int i = reportes.indexWhere((reporte) => reporte.id == id);
    if (i == -1) return; // lo borraron mientras esperaba señal

    // Sin red Firestore no falla: encola la escritura y la da por buena,
    // y el reporte nunca se vería "pendiente de envío". Por eso se
    // pregunta ANTES de mandar, y sin red el envío falla y sigue pendiente.
    final ServicioDeConectividad? conectividad = _conectividad;
    if (conectividad != null &&
        !await conectividad.hayRed().timeout(limiteDeEspera)) {
      throw const SinRedException();
    }

    final String numero = await _service
        .enviarReporte(reportes[i].aJson())
        .timeout(limiteDeEspera);

    final Reporte actualizado = reportes[i].copiarCon(
      estado: EstadoReporte.recibido,
      numero: numero,
    );
    reportes[i] = actualizado;
    await _reporteDao?.actualizarEstado(actualizado);
  }

  @override
  Stream<EstadoReporte> seguirEstado(String id) async* {
    // Lo que ESTE seguimiento ya sabe. Arranca en lo que hay guardado al
    // suscribirse y avanza con cada dato que llega.
    //
    // No se compara contra la caché del repositorio, porque `refrescar`
    // la pisa con el estado nuevo sin avisarle a nadie: el dato que llega
    // después sería igual a la caché y el cambio —el aviso— se perdería.
    EstadoReporte? sabido = await _estadoActual(id);

    // await for recorre el Stream esperando cada dato; yield emite el
    // estado ya guardado.
    await for (final String nombre in _service.seguirReporte(id)) {
      final EstadoReporte estado = EstadoReporte.values.byName(nombre);

      // Un estado igual al que ya sabíamos no es un cambio: no se guarda
      // ni se propaga. Un servicio real emite el estado actual apenas uno
      // se suscribe; si el municipio lo movió con la app cerrada, ese
      // primer dato SÍ es distinto y llega. Mismo criterio que el
      // `distinct` de la conectividad.
      if (estado == sabido) {
        debugPrint('[seguimiento] $id sigue en ${estado.name}: no es cambio');
        continue;
      }
      sabido = estado;

      await _guardarEstado(id, estado);
      yield estado;
    }
  }

  /// El estado que tenemos guardado de [id], o `null` si ya no está.
  Future<EstadoReporte?> _estadoActual(String id) async {
    final List<Reporte> reportes = await _listaEditable();
    final int i = reportes.indexWhere((reporte) => reporte.id == id);
    return i == -1 ? null : reportes[i].estado;
  }

  /// Deja el estado nuevo en la caché y en la base.
  Future<void> _guardarEstado(String id, EstadoReporte estado) async {
    final List<Reporte> reportes = await _listaEditable();
    final int i = reportes.indexWhere((reporte) => reporte.id == id);
    if (i == -1) return;

    final Reporte actualizado = reportes[i].copiarCon(
      estado: estado,
      // La fecha de resolución se guarda una sola vez, cuando el reporte
      // pasa a resuelto: es la que alimenta el tiempo promedio de
      // resolución que pidió la clienta. Si ya la tiene (la trajo el
      // municipio), no se pisa: `copiarCon` con null conserva la que hay.
      fechaResolucion:
          estado == EstadoReporte.resuelto &&
              reportes[i].fechaResolucion == null
          ? _reloj.ahora()
          : null,
    );
    reportes[i] = actualizado;
    await _reporteDao?.actualizarEstado(actualizado);
  }

  @override
  Future<void> borrarTodos() async {
    final List<Reporte> reportes = await _listaEditable();
    reportes.clear();
    await _reporteDao?.borrarTodos();
  }

  /// La caché, en una versión que sí se puede modificar.
  ///
  /// `obtenerReportes` la expone con `List.unmodifiable` para que nadie
  /// la cambie desde afuera; adentro del repositorio trabajamos con la
  /// lista real.
  Future<List<Reporte>> _listaEditable() async {
    final List<Reporte>? enCache = _reportes;
    if (enCache != null) return enCache;

    await obtenerReportes();
    return _reportes ?? <Reporte>[];
  }
}
