import 'dart:math';

// SERVICIO (capa de datos, la más baja)
// · Habla con el "exterior": la API del municipio.
// · Devuelve los datos CRUDOS, tal como vendrían en un JSON: claves con
//   guion bajo y las fechas como texto.
// · No guarda nada entre llamadas: no tiene estado.
//
// El repositorio depende de esta clase abstracta y no de quién la
// implemente: [ReporteServiceSimulado] (datos de demostración, para correr
// la app sin backend) o `ReporteServiceFirestore` (el real).

abstract class ReporteService {
  Future<List<Map<String, dynamic>>> obtenerReportes();

  Future<List<Map<String, dynamic>>> obtenerPuntos();

  /// Manda un reporte al municipio y devuelve el número que le asignó.
  ///
  /// [reporte] es el reporte completo, con la forma de `Reporte.aJson`.
  Future<String> enviarReporte(Map<String, dynamic> reporte);

  /// Los cambios de estado que el municipio le va dando a un reporte,
  /// con el nombre del enum.
  ///
  /// Acá está la diferencia entre un Future y un Stream: `enviarReporte`
  /// pregunta una vez y recibe UNA respuesta; esto no pregunta nada y
  /// recibe MUCHAS, a medida que el municipio mueve el reporte.
  ///
  /// Puede emitir primero el estado que el reporte ya tiene. Quien
  /// escucha decide si eso es un cambio o no: comparar es cosa del
  /// repositorio, que es quien sabe qué estado tiene guardado.
  Stream<String> seguirReporte(String id);
}

/// La implementación de demostración: datos fijos y demoras simuladas, para
/// correr la app sin backend.
class ReporteServiceSimulado implements ReporteService {
  ReporteServiceSimulado({this.probabilidadDeFallo = 0.0});

  /// 0 nunca falla, 1 falla siempre. Sirve para ver el estado de error
  /// sin tener que desconectar el teléfono.
  final double probabilidadDeFallo;

  /// Demora simulada de la red.
  static const Duration demora = Duration(milliseconds: 800);

  final Random _azar = Random();

  @override
  Future<List<Map<String, dynamic>>> obtenerReportes() async {
    await Future<void>.delayed(demora);
    _fallarAVeces();
    return _reportes;
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerPuntos() async {
    await Future<void>.delayed(demora);
    _fallarAVeces();
    return _puntos;
  }

  @override
  Future<String> enviarReporte(Map<String, dynamic> reporte) async {
    await Future<void>.delayed(demora);
    _fallarAVeces();
    _ultimoNumero++;
    return '$_ultimoNumero';
  }

  /// Es una función `async*`: cada `yield` emite un dato y la función
  /// sigue. Cuando termina, el Stream emite el evento de fin. Y no
  /// arranca sola: recién se ejecuta cuando alguien la escucha.
  ///
  /// En una app real esto vendría del servidor. Acá lo simulamos, igual
  /// que la demora de la red.
  @override
  Stream<String> seguirReporte(String id) async* {
    for (final String estado in estadosDelSeguimiento) {
      await Future<void>.delayed(demoraDelSeguimiento);
      yield estado;
    }
  }

  /// Por dónde lo va moviendo el municipio después de recibirlo.
  ///
  /// "recibido" no está porque ese lo asigna `enviarReporte` junto con
  /// el número.
  static const List<String> estadosDelSeguimiento = [
    'enRevision',
    'derivado',
    'resuelto',
  ];

  /// Cuánto tarda el municipio en pasar de un estado al siguiente.
  static const Duration demoraDelSeguimiento = Duration(seconds: 6);

  int _ultimoNumero = 1043;

  void _fallarAVeces() {
    if (_azar.nextDouble() < probabilidadDeFallo) {
      throw Exception('No se pudo conectar con el servidor del municipio');
    }
  }

  // Datos de demostración, con la forma del JSON real.

  static const List<Map<String, dynamic>> _reportes = [
    {
      'id': 'r1',
      'titulo': 'Semáforo sin funcionar',
      'direccion': 'Av. San Martín y Belgrano',
      'categoria': 'Semáforo roto',
      'estado': 'derivado',
      'numero': '1042',
      'fecha_alta': '2026-09-28T09:15:00',
      'fecha_resolucion': null,
      'zona': 'Microcentro',
      'descripcion': 'Está en amarillo intermitente desde ayer.',
    },
    {
      'id': 'r2',
      'titulo': 'Pozo en la calzada',
      'direccion': 'Rivadavia 800',
      'categoria': 'Pozo o bache',
      'estado': 'resuelto',
      'numero': '0987',
      'fecha_alta': '2026-09-15T18:40:00',
      'fecha_resolucion': '2026-09-22T11:00:00',
      'zona': 'Acceso Este',
      'descripcion': 'Pozo profundo cerca del cordón, entra una rueda entera.',
    },
    {
      'id': 'r3',
      'titulo': 'Zanja sin vallado',
      'direccion': 'Mitre 450',
      'categoria': 'Obra no señalizada',
      'estado': 'pendiente',
      'numero': '—',
      'fecha_alta': '2026-10-06T20:05:00',
      'fecha_resolucion': null,
      'zona': 'Microcentro',
    },
    {
      'id': 'r4',
      'titulo': 'Calle cortada sin aviso',
      'direccion': 'Godoy Cruz 120',
      'categoria': 'Corte no informado',
      'estado': 'enRevision',
      'numero': '1039',
      'fecha_alta': '2026-10-02T07:30:00',
      'fecha_resolucion': null,
      'zona': 'Acceso Sur',
      'descripcion': 'Pusieron conos y no hay ningún cartel de desvío.',
    },
    {
      'id': 'r5',
      'titulo': 'Semáforo apagado',
      'direccion': 'San Martín y Belgrano',
      'categoria': 'Semáforo roto',
      'estado': 'recibido',
      'numero': '1041',
      'fecha_alta': '2026-09-29T08:00:00',
      'fecha_resolucion': null,
      'zona': 'Microcentro',
      'motivo_baja':
          'Reporte duplicado: el problema ya estaba informado '
          'con el N.° 1042, que está siendo atendido.',
    },
  ];

  /// Los cortes, obras y reportes que manda el municipio.
  ///
  /// Las coordenadas son del microcentro de Mendoza y son aproximadas:
  /// alcanzan para que el mapa se vea creíble, pero el dato bueno tiene
  /// que venir de la fuente de Tránsito, que sigue pendiente (A-02).
  static const List<Map<String, dynamic>> _puntos = [
    {
      'tipo': 'corte',
      'titulo': 'Av. San Martín',
      'detalle':
          'Entre Belgrano y Rivadavia · Repavimentación · hoy de 7 a 18 h',
      'latitud': -32.8869,
      'longitud': -68.8403,
    },
    {
      'tipo': 'obra',
      'titulo': 'Colón al 500',
      'detalle': 'Cambio de cañerías · hasta el viernes',
      'latitud': -32.8938,
      'longitud': -68.8440,
    },
    {
      'tipo': 'corte',
      'titulo': 'Godoy Cruz y Perú',
      'detalle': 'Feria del sábado · de 8 a 14 h',
      'latitud': -32.9120,
      'longitud': -68.8430,
      'programado': true,
    },
    {
      'tipo': 'obra',
      'titulo': 'Mitre al 900',
      'detalle': 'Arreglo de veredas · empieza el lunes',
      'latitud': -32.8905,
      'longitud': -68.8490,
      'programado': true,
    },
    {
      'tipo': 'vecino',
      'titulo': 'Semáforo roto',
      'detalle': 'Reportado por un vecino · hace 20 min',
      'latitud': -32.8920,
      'longitud': -68.8470,
    },
    {
      'tipo': 'vecino',
      'titulo': 'Pozo o bache',
      'detalle': 'Reportado por un vecino · hace 1 h',
      'latitud': -32.8850,
      'longitud': -68.8440,
    },
  ];
}
