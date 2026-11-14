import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// GEOCODIFICACIÓN INVERSA
//
// Convertir una coordenada en una calle. Es una mejora y nunca un
// requisito: el formulario ya tiene la coordenada y el vecino puede
// reportar sin esto. Por eso el servicio no lanza: todos los finales,
// incluidos los malos, son un [ResultadoDeGeocodificacion].

/// Cuánto esperamos a Nominatim antes de rendirnos.
const Duration limiteDeGeocodificacion = Duration(seconds: 5);

/// Qué pasó cuando le preguntamos qué hay en una coordenada.
///
/// Es `sealed`, igual que [ResultadoDeUbicacion]: un `switch` que no cubra
/// los tres casos no compila.
sealed class ResultadoDeGeocodificacion {
  const ResultadoDeGeocodificacion();
}

/// Encontró una calle para esa coordenada.
class DireccionEncontrada extends ResultadoDeGeocodificacion {
  const DireccionEncontrada(this.direccion);

  final String direccion;
}

/// Se consultó bien, pero no hay una dirección para ese punto.
///
/// No es un error: pasa en un descampado o en el medio de un parque.
class SinDireccion extends ResultadoDeGeocodificacion {
  const SinDireccion();
}

/// No se pudo preguntar: sin red, vencido el plazo o respuesta rota.
///
/// El [detalle] no se le muestra a nadie; queda para la consola.
class NoSePudoConsultar extends ResultadoDeGeocodificacion {
  const NoSePudoConsultar({this.detalle = ''});

  final String detalle;
}

abstract class ServicioDeGeocodificacion {
  /// Busca la calle de una coordenada, esperando como mucho
  /// [limiteDeGeocodificacion]. Nunca lanza.
  Future<ResultadoDeGeocodificacion> direccionDe({
    required double latitud,
    required double longitud,
  });
}

/// La implementación de verdad, contra Nominatim de OpenStreetMap.
class GeocodificacionConNominatim implements ServicioDeGeocodificacion {
  GeocodificacionConNominatim({
    required String identificacion,
    http.Client? cliente,
  }) : _identificacion = identificacion,
       _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  /// Cómo se identifica EcoRuta. NO SACAR: la política de uso de Nominatim
  /// lo exige (los pedidos anónimos o con el identificador genérico de la
  /// librería pueden ser bloqueados). Lo pasa main.dart, que lo arma con
  /// la versión de la app.
  ///
  /// En la web el navegador no deja fijar este encabezado y lo ignora: el
  /// pedido sale igual, con el del navegador.
  final String _identificacion;

  @override
  Future<ResultadoDeGeocodificacion> direccionDe({
    required double latitud,
    required double longitud,
  }) async {
    final Uri direccion = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': '$latitud',
      'lon': '$longitud',
      'format': 'jsonv2',
    });

    try {
      final http.Response respuesta = await _cliente
          .get(direccion, headers: {'User-Agent': _identificacion})
          .timeout(limiteDeGeocodificacion);

      if (respuesta.statusCode != 200) {
        return NoSePudoConsultar(detalle: 'respondió ${respuesta.statusCode}');
      }
      return _interpretar(respuesta.body);
    } on TimeoutException {
      return const NoSePudoConsultar(detalle: 'se venció el plazo');
    } catch (error) {
      debugPrint('[geocodificacion] falló: $error');
      return NoSePudoConsultar(detalle: error.toString());
    }
  }

  /// Nominatim contesta 200 con `{"error": ...}` cuando no hay nada.
  ResultadoDeGeocodificacion _interpretar(String cuerpo) {
    final Object? json = jsonDecode(cuerpo);
    if (json is! Map<String, dynamic> || json.containsKey('error')) {
      return const SinDireccion();
    }

    final Object? direccion = json['address'];
    if (direccion is! Map<String, dynamic>) return const SinDireccion();

    final Object? calle = direccion['road'] ?? direccion['pedestrian'];
    if (calle is! String || calle.isEmpty) return const SinDireccion();

    final Object? numero = direccion['house_number'];
    return DireccionEncontrada(
      numero is String && numero.isNotEmpty ? '$calle $numero' : calle,
    );
  }
}

/// Implementación simulada: siempre encuentra la misma calle.
///
/// Sirve para la web o una computadora sin red.
class GeocodificacionSimulada implements ServicioDeGeocodificacion {
  const GeocodificacionSimulada();

  static const String direccionSimulada = 'Av. San Martín 1200';

  @override
  Future<ResultadoDeGeocodificacion> direccionDe({
    required double latitud,
    required double longitud,
  }) async {
    debugPrint('[geocodificacion] simulada: $direccionSimulada');
    return const DireccionEncontrada(direccionSimulada);
  }
}
