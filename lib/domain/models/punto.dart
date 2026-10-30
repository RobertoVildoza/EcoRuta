// Modelo de dominio: lo que se dibuja en el mapa.
// Dart puro, igual que Reporte.

enum TipoPunto { corte, obra, vecino }

class Punto {
  const Punto({
    required this.tipo,
    required this.titulo,
    required this.detalle,
    required this.latitud,
    required this.longitud,
    this.programado = false,
  });

  final TipoPunto tipo;
  final String titulo;
  final String detalle;

  /// Latitud real del punto.
  ///
  /// Hasta la versión 3.0 esto era una proporción de 0 a 1 sobre una
  /// imagen. Ahora son coordenadas de verdad: es lo que permite que el
  /// mismo dato sirva para el mapa simulado y para el mapa real, sin
  /// volver a tocar el modelo ni la base cuando entre el segundo.
  final double latitud;

  /// Longitud real del punto.
  final double longitud;

  /// `false` = vigente hoy.
  final bool programado;

  bool get esDeVecino => tipo == TipoPunto.vecino;

  factory Punto.desdeJson(Map<String, dynamic> json) {
    return Punto(
      tipo: TipoPunto.values.byName(json['tipo'] as String),
      titulo: json['titulo'] as String,
      detalle: json['detalle'] as String,
      // `as num` y no `as double`: un valor sin decimales puede llegar
      // como int y `as double` lanzaría una excepción.
      latitud: (json['latitud'] as num).toDouble(),
      longitud: (json['longitud'] as num).toDouble(),
      programado: json['programado'] as bool? ?? false,
    );
  }

  /// Arma un punto a partir de una fila de la base local.
  ///
  /// Dos conversiones que SQLite obliga a hacer a mano: no tiene
  /// booleanos —`programado` viaja como 1 o 0— y un número sin decimales
  /// puede volver como `int`, así que se lee con `as num` y no con
  /// `as double`.
  factory Punto.desdeFila(Map<String, Object?> fila) {
    return Punto(
      tipo: TipoPunto.values.byName(fila['tipo'] as String),
      titulo: fila['titulo'] as String,
      detalle: fila['detalle'] as String,
      latitud: (fila['latitud'] as num).toDouble(),
      longitud: (fila['longitud'] as num).toDouble(),
      programado: fila['programado'] == 1,
    );
  }

  /// El punto en la forma que entiende la base.
  Map<String, Object?> aFila() {
    return {
      'tipo': tipo.name,
      'titulo': titulo,
      'detalle': detalle,
      'latitud': latitud,
      'longitud': longitud,
      'programado': programado ? 1 : 0,
    };
  }
}
