// Modelo de dominio: la forma en que la APP entiende un reporte.
// Es Dart puro, no importa nada de Flutter. Por eso se puede probar sin
// levantar una pantalla, y por eso los colores y los íconos de cada
// estado no viven acá sino en ui/core/tema.dart.

import 'dart:typed_data'; // Uint8List es de Dart puro, no de Flutter.

/// Por dónde pasa un reporte desde que el vecino lo carga.
enum EstadoReporte { pendiente, recibido, enRevision, derivado, resuelto }

/// El tipo de incidente que exige llamar al 911 antes que reportar.
const String tipoAccidente = 'Accidente o siniestro';

/// Los tipos que acordamos con la clienta.
const List<String> tiposDeIncidente = [
  'Semáforo roto',
  'Pozo o bache',
  'Obra no señalizada',
  'Corte no informado',
  tipoAccidente,
  'Luminaria apagada',
  'Otro',
];

/// Lo que se muestra cuando el municipio todavía no asignó número.
const String sinNumero = '—';

/// La zona de un reporte cargado a mano.
///
/// Mientras el municipio no defina cómo se divide el mapa en zonas y la
/// app no tenga GPS, no hay forma de deducirla de una dirección escrita.
/// Queda explícito en el dato en lugar de inventar una zona.
const String zonaSinDeterminar = 'Sin determinar';

class Reporte {
  const Reporte({
    required this.id,
    required this.titulo,
    required this.direccion,
    required this.categoria,
    required this.estado,
    required this.numero,
    required this.fechaAlta,
    required this.zona,
    this.fechaResolucion,
    this.latitud,
    this.longitud,
    this.descripcion = '',
    this.motivoBaja = '',
    this.foto,
  });

  /// Único: dos vecinos pueden reportar lo mismo.
  final String id;
  final String titulo;
  final String direccion;
  final String categoria;
  final EstadoReporte estado;

  /// Lo asigna el municipio al recibirlo.
  final String numero;

  /// Cuándo lo cargó el vecino.
  ///
  /// Junto con [fechaResolucion] y [zona] es lo que permite calcular las
  /// métricas que pidió la clienta: reportes por mes, porcentaje resuelto
  /// y tiempo promedio de resolución. Se guarda desde el primer reporte
  /// porque después no hay forma de reconstruirla.
  final DateTime fechaAlta;

  /// Cuándo el municipio lo dio por resuelto, o `null` si sigue abierto.
  final DateTime? fechaResolucion;

  /// La zona del municipio a la que pertenece la dirección.
  ///
  /// Es texto y no un enum a propósito: el municipio todavía no definió
  /// cómo se divide el mapa en zonas. Cuando lo defina, esto pasa a ser
  /// un enum y el compilador marca cada lugar que hay que revisar.
  final String zona;

  /// Dónde está el problema, si el vecino dio permiso de ubicación.
  ///
  /// Es nula a propósito: mientras la app no tenga GPS, y también cuando
  /// el vecino niega el permiso, la dirección se escribe a mano y no hay
  /// forma de saber la coordenada. Un 0 ahí sería peor que un nulo: el
  /// reporte caería en el Golfo de Guinea.
  final double? latitud;

  final double? longitud;

  bool get tieneUbicacion => latitud != null && longitud != null;

  /// Opcional.
  final String descripcion;

  /// Vacío = no fue dado de baja.
  final String motivoBaja;

  /// La foto del incidente, ya comprimida, o `null` si el vecino no sacó
  /// ninguna.
  ///
  /// Es nula en casi todos los reportes. El JSON del municipio nunca la
  /// trae: la foto existe solo en este teléfono, y quien reemplaza un
  /// reporte local por el del municipio tiene que conservarla.
  final Uint8List? foto;

  bool get tieneFoto => foto != null;

  bool get dadoDeBaja => motivoBaja.isNotEmpty;

  bool get estaResuelto => estado == EstadoReporte.resuelto;

  /// Si cuenta como pendiente para el vecino.
  bool get estaPendiente => !estaResuelto && !dadoDeBaja;

  /// Cuántos días pasaron entre el alta y la resolución.
  ///
  /// Devuelve `null` mientras el reporte siga abierto. Es el dato que
  /// alimenta el tiempo promedio de resolución por tipo.
  int? get diasHastaResolver {
    final DateTime? resolucion = fechaResolucion;
    if (resolucion == null) return null;
    return resolucion.difference(fechaAlta).inDays;
  }

  /// Arma un reporte a partir de los datos crudos del servidor.
  factory Reporte.desdeJson(Map<String, dynamic> json) {
    final String? resuelto = json['fecha_resolucion'] as String?;

    return Reporte(
      id: json['id'] as String,
      titulo: json['titulo'] as String,
      direccion: json['direccion'] as String,
      categoria: json['categoria'] as String,
      estado: EstadoReporte.values.byName(json['estado'] as String),
      numero: json['numero'] as String,
      fechaAlta: DateTime.parse(json['fecha_alta'] as String),
      zona: json['zona'] as String,
      fechaResolucion: resuelto == null ? null : DateTime.parse(resuelto),
      latitud: (json['latitud'] as num?)?.toDouble(),
      longitud: (json['longitud'] as num?)?.toDouble(),
      descripcion: json['descripcion'] as String? ?? '',
      motivoBaja: json['motivo_baja'] as String? ?? '',
    );
  }

  /// El reporte con la forma del JSON de `desdeJson`: las mismas claves,
  /// las fechas como texto y el estado con el nombre del enum.
  ///
  /// Es la inversa de `desdeJson`, y tienen que cambiar juntas. La foto no
  /// va: el JSON nunca la trae (ver [foto]).
  Map<String, dynamic> aJson() {
    return {
      'id': id,
      'titulo': titulo,
      'direccion': direccion,
      'categoria': categoria,
      'estado': estado.name,
      'numero': numero,
      'fecha_alta': fechaAlta.toIso8601String(),
      'fecha_resolucion': fechaResolucion?.toIso8601String(),
      'zona': zona,
      'latitud': latitud,
      'longitud': longitud,
      'descripcion': descripcion,
      'motivo_baja': motivoBaja,
    };
  }

  /// Desde una fila de SQLite: fechas como INTEGER (ms), estado como TEXT.
  factory Reporte.desdeFila(Map<String, Object?> fila) {
    final int? resolucion = fila['fecha_resolucion'] as int?;

    return Reporte(
      id: fila['id'] as String,
      titulo: fila['titulo'] as String,
      direccion: fila['direccion'] as String,
      categoria: fila['categoria'] as String,
      estado: EstadoReporte.values.byName(fila['estado'] as String),
      numero: fila['numero'] as String,
      fechaAlta: DateTime.fromMillisecondsSinceEpoch(fila['fecha_alta'] as int),
      zona: fila['zona'] as String,
      fechaResolucion: resolucion == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(resolucion),
      latitud: (fila['latitud'] as num?)?.toDouble(),
      longitud: (fila['longitud'] as num?)?.toDouble(),
      descripcion: fila['descripcion'] as String? ?? '',
      motivoBaja: fila['motivo_baja'] as String? ?? '',
      foto: fila['foto'] as Uint8List?,
    );
  }

  /// El reporte en la forma que entiende la base: un mapa donde cada
  /// clave es el nombre de una columna.
  Map<String, Object?> aFila() {
    return {
      'id': id,
      'titulo': titulo,
      'direccion': direccion,
      'categoria': categoria,
      'estado': estado.name,
      'numero': numero,
      'fecha_alta': fechaAlta.millisecondsSinceEpoch,
      'fecha_resolucion': fechaResolucion?.millisecondsSinceEpoch,
      'latitud': latitud,
      'longitud': longitud,
      'zona': zona,
      'descripcion': descripcion,
      'motivo_baja': motivoBaja,
      'foto': foto,
    };
  }

  /// Los campos son final: para cambiar algo se crea una copia.
  Reporte copiarCon({
    EstadoReporte? estado,
    String? numero,
    DateTime? fechaResolucion,
    Uint8List? foto,
  }) {
    return Reporte(
      id: id,
      titulo: titulo,
      direccion: direccion,
      categoria: categoria,
      estado: estado ?? this.estado,
      numero: numero ?? this.numero,
      fechaAlta: fechaAlta,
      zona: zona,
      fechaResolucion: fechaResolucion ?? this.fechaResolucion,
      latitud: latitud,
      longitud: longitud,
      descripcion: descripcion,
      motivoBaja: motivoBaja,
      // Sin esto, cada cambio de estado se llevaría la foto puesta.
      foto: foto ?? this.foto,
    );
  }
}
