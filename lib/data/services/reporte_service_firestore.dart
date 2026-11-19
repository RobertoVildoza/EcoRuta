import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../domain/models/reporte.dart' show sinNumero;
import 'reporte_service.dart';

// SERVICIO REAL, CONTRA FIRESTORE
//
// Habla con la misma forma que el simulado: cada documento de la
// colección `reportes` tiene las claves del JSON de `ReporteService`
// (`fecha_alta` como texto, `estado` con el nombre del enum, etc.). Por
// eso `Reporte.desdeJson` y el repositorio no se enteran de que cambió la
// fuente.
//
// El id del documento ES el id del reporte: no lo genera Firestore. Así
// el vecino y el municipio hablan del mismo documento y reenviar un
// reporte lo pisa en lugar de duplicarlo.
//
// Nunca lanza algo que rompa la app: los errores salen como excepciones
// de los Future (que el repositorio y el ViewModel ya convierten en
// estado de error) y el Stream termina sin lanzar.

/// Cuánto esperamos a Firestore antes de rendirnos.
///
/// Menor que el límite del repositorio (6 s) a propósito: si el servicio
/// se rinde primero, el error es el nuestro y dice qué pasó.
const Duration limiteDeFirestore = Duration(seconds: 5);

class ReporteServiceFirestore implements ReporteService {
  ReporteServiceFirestore({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _reportes =>
      _firestore.collection('reportes');

  CollectionReference<Map<String, dynamic>> get _puntos =>
      _firestore.collection('puntos');

  @override
  Future<List<Map<String, dynamic>>> obtenerReportes() async {
    final QuerySnapshot<Map<String, dynamic>> consulta = await _reportes
        .get()
        .timeout(limiteDeFirestore);

    // El id del documento manda (lo pone `conLosDatosDelMunicipio`): si el
    // contenido trajera otro `id`, el repositorio reemplazaría o
    // duplicaría reportes sin que se note.
    return [
      for (final QueryDocumentSnapshot<Map<String, dynamic>> documento
          in consulta.docs)
        conLosDatosDelMunicipio(documento.data(), documento.id),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerPuntos() async {
    final QuerySnapshot<Map<String, dynamic>> consulta = await _puntos
        .get()
        .timeout(limiteDeFirestore);
    return [for (final documento in consulta.docs) documento.data()];
  }

  /// Guarda el reporte con su id como id del documento y devuelve su
  /// número.
  ///
  /// `reporte` es el JSON completo (`Reporte.aJson`). La guarda es por si
  /// alguien vuelve a mandar menos: un documento con solo el `id` rompería
  /// `Reporte.desdeJson` para TODA la lista, no solo para ese reporte. Si
  /// falta algo se lanza antes de escribir.
  ///
  /// Escribe con `merge` y solo los campos del vecino ([datosDelVecino]).
  /// El estado, el número y la fecha de resolución son del municipio: al
  /// no mandarlos, un reenvío no los pisa. Y como no hace falta leer el
  /// documento antes, el envío no depende de que el cliente de Firestore
  /// se crea online (la lectura previa fallaba con `unavailable`).
  ///
  /// El número lo asigna el municipio, así que acá no se conoce: se
  /// devuelve [sinNumero] y el real llega con el próximo `refrescar`.
  ///
  /// OJO con el timeout: sin señal, Firestore deja la escritura en cola y
  /// la manda cuando vuelve la red, así que puede terminar guardándose
  /// aunque acá se haya dado por perdida. No duplica nada (el id del
  /// documento es el del reporte).
  @override
  Future<String> enviarReporte(Map<String, dynamic> reporte) async {
    final Object? id = reporte['id'];
    if (id is! String || id.isEmpty) {
      throw ArgumentError('El reporte no trae id');
    }
    final List<String> faltan = [
      for (final String clave in _clavesObligatorias)
        if (reporte[clave] == null) clave,
    ];
    if (faltan.isNotEmpty) {
      throw ArgumentError('Al reporte $id le faltan: ${faltan.join(', ')}');
    }

    // La foto NO viaja (`aJson` no la incluye). Iría a Firebase Storage y
    // acá quedaría solo su dirección: en Firestore no, porque un documento
    // admite 1 MiB como máximo (una foto comprimida se acerca o lo pasa) y
    // cada lectura de la lista bajaría todas las fotos, cuando la lista
    // solo necesita texto. El repositorio conserva la foto local, así que
    // no se pierde.
    await _reportes
        .doc(id)
        .set(datosDelVecino(reporte), SetOptions(merge: true))
        .timeout(limiteDeFirestore);
    return sinNumero;
  }

  /// Los campos que escribe el vecino: el reporte sin lo que decide el
  /// municipio (`estado`, `numero`, `fecha_resolucion`).
  ///
  /// Con `merge`, un campo que se manda se pisa; por eso estos tres no
  /// viajan: reenviar un reporte que el municipio ya movió le devolvería
  /// el estado a "pendiente" y le borraría el número y la fecha.
  @visibleForTesting
  static Map<String, dynamic> datosDelVecino(Map<String, dynamic> reporte) {
    return {
      for (final MapEntry<String, dynamic> campo in reporte.entries)
        if (!_camposDelMunicipio.contains(campo.key)) campo.key: campo.value,
    };
  }

  /// Completa lo que un documento recién creado todavía no tiene.
  ///
  /// Como `enviarReporte` no escribe `estado` ni `numero`, el documento
  /// nuevo no los trae hasta que el municipio los carga. Que el documento
  /// exista ya significa "recibido" y sin número.
  @visibleForTesting
  static Map<String, dynamic> conLosDatosDelMunicipio(
    Map<String, dynamic> datos,
    String id,
  ) {
    return {'estado': 'recibido', 'numero': sinNumero, ...datos, 'id': id};
  }

  static const Set<String> _camposDelMunicipio = {
    'estado',
    'numero',
    'fecha_resolucion',
  };

  /// Los cambios de estado de un reporte, alimentados por la base.
  ///
  /// `snapshots()` emite el estado actual apenas uno se suscribe y
  /// después cada vez que el documento cambia. El primer dato NO se
  /// descarta: si el municipio movió el reporte con la app cerrada, es
  /// justamente el cambio que el vecino tiene que ver. Decidir si es un
  /// cambio le toca al repositorio, que es quien sabe qué estado tiene
  /// guardado. Lo único que se filtra acá es la repetición: un cambio en
  /// otro campo del documento despierta el Stream sin que el estado haya
  /// cambiado, y eso no es un dato nuevo.
  ///
  /// No lleva `timeout`: es un Stream que vive mientras el reporte esté
  /// abierto, y un reporte puede pasar días en el mismo estado. Lo que sí
  /// hace es no lanzar: ante un error de la base el Stream termina y el
  /// vecino conserva el último estado que vio.
  @override
  Stream<String> seguirReporte(String id) async* {
    try {
      yield* _reportes
          .doc(id)
          .snapshots()
          .map((instantanea) => instantanea.data()?['estado'])
          .where((estado) => estado is String)
          .cast<String>()
          .distinct();
    } catch (error) {
      debugPrint('[reportes] se cortó el seguimiento de $id: $error');
    }
  }

  /// Lo mínimo que `Reporte.desdeJson` necesita para no romperse.
  static const List<String> _clavesObligatorias = [
    'titulo',
    'direccion',
    'categoria',
    'fecha_alta',
    'zona',
  ];
}
