import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecoruta/data/db/base_ecoruta.dart';
import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/repositories/reporte_repository.dart';
import 'package:ecoruta/data/services/camara_service.dart';
import 'package:ecoruta/data/services/conectividad_service.dart';
import 'package:ecoruta/data/services/geocodificacion_service.dart';
import 'package:ecoruta/data/services/llamada_service.dart';
import 'package:ecoruta/data/services/notificaciones_service.dart';
import 'package:ecoruta/data/services/push_service.dart';
import 'package:ecoruta/data/services/reloj.dart';
import 'package:ecoruta/data/services/reporte_service.dart';
import 'package:ecoruta/data/services/tareas_service.dart';
import 'package:ecoruta/data/services/ubicacion_service.dart';
import 'package:ecoruta/domain/models/mensaje_de_push.dart';
import 'package:ecoruta/domain/models/punto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/plataforma/capacidades.dart';
import 'package:ecoruta/plataforma/politicas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' show join;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Piezas falsas para las pruebas. Funcionan porque cada clase recibe sus
// dependencias por constructor: en lugar de la real, le pasamos esta.
//
// Las que usan `implements` cumplen el mismo contrato que la clase
// verdadera, pero cada respuesta la decide la prueba. Un campo `final`
// alcanza para implementar un getter.

Reporte reporteDePrueba({
  String id = 'r1',
  String categoria = 'Semáforo roto',
  EstadoReporte estado = EstadoReporte.recibido,
  String numero = '1000',
  DateTime? fechaAlta,
  DateTime? fechaResolucion,
  String zona = 'Microcentro',
  String motivoBaja = '',
  double? latitud,
  double? longitud,
  Uint8List? foto,
}) {
  return Reporte(
    id: id,
    titulo: 'Un problema',
    direccion: 'Calle falsa 123',
    categoria: categoria,
    estado: estado,
    numero: numero,
    fechaAlta: fechaAlta ?? DateTime(2026, 10, 1),
    fechaResolucion: fechaResolucion,
    zona: zona,
    latitud: latitud,
    longitud: longitud,
    motivoBaja: motivoBaja,
    foto: foto,
  );
}

// ---------------------------------------------------------------------
// Almacenamiento en memoria
// ---------------------------------------------------------------------

/// Reemplaza el almacenamiento real de shared_preferences por uno en
/// memoria, para que las pruebas no necesiten un teléfono.
///
/// Se llama antes de crear las `Preferencias`.
Preferencias preferenciasEnMemoria([Map<String, Object> datos = const {}]) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(datos);
  return Preferencias(SharedPreferencesAsync());
}

/// Una base de EcoRuta nueva, en memoria, corriendo en la PC.
///
/// `sqflite_common_ffi` es la misma API de sqflite sobre la biblioteca
/// nativa, así que el DAO no se entera de la diferencia. Funciona porque
/// `abrirBaseEcoRuta` recibe la fábrica por parámetro.
Future<Database> baseEnMemoria() {
  sqfliteFfiInit();
  return databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: versionDelEsquema,
      // Cada prueba, una base vacía.
      singleInstance: false,
      onCreate: (db, version) async {
        await db.execute(sqlCrearReportes);
        await db.execute(sqlCrearPuntos);
      },
    ),
  );
}

/// Una base de EcoRuta en un archivo temporal.
///
/// La de memoria sirve para casi todo, pero no para probar una
/// migración: cada vez que se abre `inMemoryDatabasePath` se empieza de
/// cero, y una migración justamente necesita volver a abrir una base que
/// ya existía.
Future<String> rutaTemporalDeBase() async {
  final Directory carpeta = await Directory.systemTemp.createTemp('ecoruta');
  addTearDown(() async {
    if (carpeta.existsSync()) await carpeta.delete(recursive: true);
  });
  return join(carpeta.path, 'ecoruta_prueba.db');
}

// ---------------------------------------------------------------------
// Repositorio y servicio
// ---------------------------------------------------------------------

/// Repositorio falso: responde al instante y falla cuando se lo pedimos.
class RepositorioFalso implements ReporteRepository {
  RepositorioFalso({
    this.falla = false,
    List<Reporte>? reportes,
    this.estadosASeguir = const [],
  }) : _reportes = reportes ?? [reporteDePrueba()];

  final bool falla;
  final List<Reporte> _reportes;

  /// Lo que va a emitir `seguirEstado`, para poder probar el Stream sin
  /// esperar al municipio.
  final List<EstadoReporte> estadosASeguir;

  /// Los ids que se mandaron al municipio, para poder verificarlo.
  final List<String> enviados = [];

  /// Cuántas veces se pidió refrescar, para poder verificarlo.
  int refrescos = 0;

  @override
  Future<List<Reporte>> obtenerReportes() async {
    if (falla) throw Exception('sin conexión');
    return List.unmodifiable(_reportes);
  }

  @override
  Future<List<Punto>> obtenerPuntos() async {
    if (falla) throw Exception('sin conexión');
    return const [
      Punto(
        tipo: TipoPunto.corte,
        titulo: 'Un corte',
        detalle: 'hoy',
        latitud: -32.8900,
        longitud: -68.8450,
      ),
      Punto(
        tipo: TipoPunto.obra,
        titulo: 'Una obra',
        detalle: 'el lunes',
        latitud: -32.8880,
        longitud: -68.8420,
        programado: true,
      ),
      Punto(
        tipo: TipoPunto.vecino,
        titulo: 'Un reporte',
        detalle: 'hace 1 h',
        latitud: -32.8950,
        longitud: -68.8480,
      ),
    ];
  }

  @override
  Future<void> refrescar() async {
    refrescos++;
  }

  @override
  Future<void> agregar(Reporte nuevo) async {
    _reportes.insert(0, nuevo);
  }

  @override
  Future<void> enviarPendiente(String id) async {
    enviados.add(id);
    final int i = _reportes.indexWhere((reporte) => reporte.id == id);
    if (i == -1) return;
    _reportes[i] = _reportes[i].copiarCon(
      estado: EstadoReporte.recibido,
      numero: '9999',
    );
  }

  /// Los ids cuyo seguimiento se abrió, en orden y con repetidos: así se
  /// puede verificar que un reporte no se sigue dos veces.
  final List<String> seguimientos = [];

  /// Los ids cuyo seguimiento se canceló desde afuera.
  final List<String> cancelados = [];

  /// Si el seguimiento queda abierto después de emitir, como el de
  /// Firestore. Por defecto termina solo, y entonces no se puede ver si
  /// alguien lo canceló.
  bool seguimientoSinFin = false;

  @override
  Stream<EstadoReporte> seguirEstado(String id) {
    seguimientos.add(id);
    if (seguimientoSinFin) {
      final controlador = StreamController<EstadoReporte>(
        onCancel: () => cancelados.add(id),
      );
      Future<void>.microtask(() {
        for (final EstadoReporte estado in estadosASeguir) {
          _guardar(id, estado);
          controlador.add(estado);
        }
      });
      return controlador.stream;
    }
    return _emitir(id);
  }

  Stream<EstadoReporte> _emitir(String id) async* {
    for (final EstadoReporte estado in estadosASeguir) {
      _guardar(id, estado);
      yield estado;
    }
  }

  void _guardar(String id, EstadoReporte estado) {
    final int i = _reportes.indexWhere((reporte) => reporte.id == id);
    if (i == -1) return;
    // Como el repositorio real: al pasar a resuelto deja la fecha, una sola
    // vez, antes de que el estado llegue a quien lo sigue.
    _reportes[i] = _reportes[i].copiarCon(
      estado: estado,
      fechaResolucion:
          estado == EstadoReporte.resuelto &&
              _reportes[i].fechaResolucion == null
          ? fechaAlResolver
          : null,
    );
  }

  /// La fecha que este repositorio pone al pasar un reporte a resuelto.
  final DateTime fechaAlResolver = DateTime(2026, 10, 11);

  @override
  Future<void> borrarTodos() async {
    _reportes.clear();
  }
}

/// Servicio falso: responde al instante y cuenta cuántas veces le
/// pidieron cada cosa. Sirve para ver si el repositorio usó la caché.
class ServicioFalso implements ReporteService {
  ServicioFalso({this.estadosASeguir = const []});

  /// Lo que emite `seguirReporte`, con los nombres tal como vendrían del
  /// servidor.
  final List<String> estadosASeguir;

  int pedidosDeReportes = 0;
  int pedidosDePuntos = 0;

  /// Si se pone, `obtenerReportes` / `obtenerPuntos` devuelven esto en
  /// lugar de los datos fijos: sirve para meter un documento roto.
  List<Map<String, dynamic>>? reportesCrudos;
  List<Map<String, dynamic>>? puntosCrudos;

  /// El estado de 'r1' en el listado. Cambiarlo es como si el municipio
  /// lo moviera.
  String estadoDelListado = 'recibido';

  /// Si se completa tarde, `seguirReporte` no emite hasta entonces: deja
  /// que pase algo (un `refrescar`) entre suscribirse y recibir el dato.
  Future<void>? antesDeEmitir;

  /// Lo último que le mandaron a `enviarReporte`.
  Map<String, dynamic>? ultimoEnviado;

  /// Cuántas veces se llamó a `enviarReporte` y salió bien.
  int envios = 0;

  /// Cuántas veces se llamó, saliera bien o no.
  int intentos = 0;

  /// Cuántos de los próximos envíos fallan, como un cliente que todavía
  /// se cree offline.
  int fallosPorHacer = 0;

  @override
  Future<List<Map<String, dynamic>>> obtenerReportes() async {
    pedidosDeReportes++;
    if (reportesCrudos != null) return reportesCrudos!;
    return [
      {
        'id': 'r1',
        'titulo': 'Pozo',
        'direccion': 'Mitre 100',
        'categoria': 'Pozo o bache',
        'estado': estadoDelListado,
        'numero': '1000',
        'fecha_alta': '2026-10-01T10:00:00',
        'zona': 'Microcentro',
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerPuntos() async {
    pedidosDePuntos++;
    if (puntosCrudos != null) return puntosCrudos!;
    return const [
      {
        'tipo': 'corte',
        'titulo': 'Un corte',
        'detalle': 'hoy',
        'latitud': -32.8900,
        'longitud': -68.8450,
      },
    ];
  }

  @override
  Future<String> enviarReporte(Map<String, dynamic> reporte) async {
    intentos++;
    if (fallosPorHacer > 0) {
      fallosPorHacer--;
      throw Exception('client is offline');
    }
    ultimoEnviado = reporte;
    envios++;
    return '7777';
  }

  @override
  Stream<String> seguirReporte(String id) async* {
    await antesDeEmitir;
    for (final String estado in estadosASeguir) {
      yield estado;
    }
  }
}

// ---------------------------------------------------------------------
// Servicios de plataforma
// ---------------------------------------------------------------------

/// Discador falso: anota lo que se marcó, sin abrir nada.
class LlamadaFalsa implements LlamadaService {
  LlamadaFalsa({this.abre = true});

  /// Si el sistema "pudo" abrir el discador.
  final bool abre;

  /// Los números que se marcaron, para poder verificarlos.
  final List<String> marcados = [];

  @override
  Future<bool> abrirDiscador(String numero) async {
    marcados.add(numero);
    return abre;
  }
}

/// Avisos falsos: en vez de mostrar nada, los anota en una lista.
///
/// Es lo que permite verificar sin un teléfono que la app avisa en los
/// estados correctos, que no avisa cuando el vecino apagó los avisos y
/// que usa siempre el mismo id para un mismo reporte.
class NotificacionesFalsas implements ServicioDeNotificaciones {
  NotificacionesFalsas({this.concedePermiso = true});

  /// Qué contesta el sistema cuando le pedimos permiso.
  final bool concedePermiso;

  final List<AvisoMostrado> mostrados = [];
  final List<int> cancelados = [];
  final StreamController<String> _toques = StreamController<String>.broadcast();

  bool _permiso = false;
  int pedidosDePermiso = 0;

  @override
  Future<bool> pedirPermiso() async {
    pedidosDePermiso++;
    _permiso = concedePermiso;
    return _permiso;
  }

  @override
  Future<bool> hayPermiso() async => _permiso;

  @override
  Future<void> mostrar({
    required int id,
    required String titulo,
    required String cuerpo,
    String? payload,
  }) async {
    mostrados.add(AvisoMostrado(id: id, titulo: titulo, payload: payload));
  }

  @override
  Future<void> cancelar(int id) async => cancelados.add(id);

  @override
  Stream<String> get toques => _toques.stream;

  /// Simula que el vecino tocó un aviso.
  void simularToque(String payload) => _toques.add(payload);

  @override
  Future<void> cerrar() => _toques.close();
}

/// Un servicio de push que siempre falla, como sin red o sin Google Play
/// Services.
class PushQueFalla implements ServicioDePush {
  @override
  Future<void> suscribirse(String topic) async =>
      throw Exception('sin Google Play Services');

  @override
  Future<void> desuscribirse(String topic) async =>
      throw Exception('sin Google Play Services');

  @override
  Stream<MensajeDePush> get recibidos => const Stream.empty();

  @override
  Stream<MensajeDePush> get abiertos => const Stream.empty();
}

/// Un aviso que la app pidió mostrar.
class AvisoMostrado {
  const AvisoMostrado({required this.id, required this.titulo, this.payload});

  final int id;
  final String titulo;
  final String? payload;
}

/// Tareas falsas: anotan lo que se le habría encargado al sistema.
class TareasFalsas implements ServicioDeTareas {
  int encargos = 0;
  int cancelaciones = 0;

  @override
  Future<void> registrarEnvioDePendientes() async => encargos++;

  @override
  Future<void> cancelarTodo() async => cancelaciones++;
}

/// Conectividad falsa: la prueba decide si hay red y puede provocar un
/// corte cuando quiera.
class ConectividadFalsa implements ServicioDeConectividad {
  ConectividadFalsa({bool redInicial = true}) : _hayRed = redInicial;

  bool _hayRed;
  final StreamController<bool> _controlador =
      StreamController<bool>.broadcast();

  @override
  Future<bool> hayRed() async => _hayRed;

  @override
  Stream<bool> get cambios => _controlador.stream;

  /// Si alguien está escuchando.
  ///
  /// Es lo que permite PROBAR la baja: se crea el ViewModel, se verifica
  /// que hay oyente, se llama a dispose y se verifica que ya no hay.
  bool get tieneOyentes => _controlador.hasListener;

  /// Provoca un cambio de red desde la prueba.
  void cambiar(bool hayRed) {
    _hayRed = hayRed;
    _controlador.add(hayRed);
  }

  Future<void> cerrar() => _controlador.close();
}

/// Un reloj que siempre devuelve la misma hora.
///
/// La hora también es una dependencia: sin esto, una prueba que mira la
/// fecha de resolución daría distinto según cuándo se corra.
class RelojFijo implements Reloj {
  const RelojFijo(this._ahora);

  final DateTime _ahora;

  @override
  DateTime ahora() => _ahora;
}

// ---------------------------------------------------------------------
// Capacidades y políticas
// ---------------------------------------------------------------------

class CapacidadesFalsas implements Capacidades {
  const CapacidadesFalsas({
    this.puedeLlamar = true,
    this.puedeGuardarEnBase = true,
  });

  @override
  final bool puedeLlamar;

  @override
  final bool puedeGuardarEnBase;
}

class PoliticasFalsas implements Politicas {
  const PoliticasFalsas({
    this.numeroDeEmergencias = '112',
    this.avisoDeNoEmergencia = 'Aviso de prueba.',
  });

  @override
  final String numeroDeEmergencias;

  @override
  final String avisoDeNoEmergencia;
}

// ---------------------------------------------------------------------
// Ubicación
// ---------------------------------------------------------------------

/// Devuelve el resultado que la prueba le indique.
///
/// Con el servicio de verdad no se podría probar ninguno de los casos
/// malos: harían falta un teléfono con el GPS apagado, otro con el
/// permiso negado para siempre y un tercero bajo techo. Acá es un campo.
class UbicacionFalsa implements ServicioDeUbicacion {
  UbicacionFalsa({
    this.resultado = const UbicacionObtenida(
      latitud: UbicacionSimulada.latitudSimulada,
      longitud: UbicacionSimulada.longitudSimulada,
    ),
  });

  /// Qué va a contestar. La prueba lo cambia antes de pedir.
  ResultadoDeUbicacion resultado;

  /// Cuántas veces se le pidió la ubicación.
  int pedidos = 0;

  /// Cuántas veces se mandó al vecino a los ajustes del sistema.
  int aperturasDeAjustes = 0;

  @override
  Future<ResultadoDeUbicacion> ubicacionActual({
    Duration limite = limiteDeEspera,
  }) async {
    pedidos++;
    return resultado;
  }

  @override
  Future<void> abrirAjustesDelSistema() async => aperturasDeAjustes++;
}

// ---------------------------------------------------------------------
// Cámara
// ---------------------------------------------------------------------

/// Devuelve el resultado que la prueba le indique y cuenta cuántas veces
/// se la usó: es lo que permite verificar que, con la cámara apagada, ni
/// siquiera se intentó abrirla.
class CamaraFalsa implements ServicioDeCamara {
  CamaraFalsa({ResultadoDeFoto? resultado})
    : resultado = resultado ?? FotoTomada(Uint8List.fromList([1, 2, 3]));

  ResultadoDeFoto resultado;

  int pedidos = 0;

  @override
  Future<ResultadoDeFoto> sacarFoto() async {
    pedidos++;
    return resultado;
  }
}

// ---------------------------------------------------------------------
// Geocodificación
// ---------------------------------------------------------------------

/// Devuelve lo que la prueba le indique, y por defecto "sin calle": así
/// las pruebas que no hablan de la calle ven el campo como siempre.
///
/// Si la prueba pone un [espera], la respuesta no sale hasta que se
/// complete: es lo que permite escribir en el campo "mientras tanto".
class GeocodificacionFalsa implements ServicioDeGeocodificacion {
  GeocodificacionFalsa({this.resultado = const SinDireccion(), this.espera});

  ResultadoDeGeocodificacion resultado;
  final Completer<void>? espera;

  /// Cuántas veces se preguntó.
  int pedidos = 0;

  @override
  Future<ResultadoDeGeocodificacion> direccionDe({
    required double latitud,
    required double longitud,
  }) async {
    pedidos++;
    await espera?.future;
    return resultado;
  }
}
