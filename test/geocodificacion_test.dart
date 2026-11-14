import 'dart:async';
import 'dart:convert';

import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/geocodificacion_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/core/version.dart';
import 'package:ecoruta/ui/nuevo_reporte/widgets/nuevo_reporte_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fakes.dart';

// La calle que reemplaza a la coordenada.
//
// Dos cosas se prueban: el servicio (con un cliente HTTP de mentira, sin
// salir a internet) y la regla del formulario: la coordenada sale en el
// acto, la calle llega después, y nunca pisa lo que escribió el vecino.

const String _coordenada = '-32.890200, -68.846200';
const String _calle = 'Calle Lavalle 450';

GeocodificacionConNominatim _servicio(
  Future<http.Response> Function(http.Request) responder,
) {
  return GeocodificacionConNominatim(
    identificacion: identificacionDeLaApp,
    cliente: MockClient(responder),
  );
}

Future<ResultadoDeGeocodificacion> _preguntar(
  GeocodificacionConNominatim servicio,
) {
  return servicio.direccionDe(latitud: -32.8902, longitud: -68.8462);
}

http.Response _json(Object cuerpo, [int estado = 200]) {
  return http.Response(
    jsonEncode(cuerpo),
    estado,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// El formulario con la ubicación autorizada, para tocar "Usar mi
/// ubicación" sin diálogos de por medio.
Future<GeocodificacionFalsa> _abrirFormulario(
  WidgetTester tester, {
  required GeocodificacionFalsa geocodificacion,
}) async {
  final bus = BusDeEventos();
  addTearDown(bus.cerrar);

  await tester.pumpWidget(
    MaterialApp(
      home: NuevoReporteScreen(
        preferencias: preferenciasEnMemoria({
          Preferencias.claveUbicacion: true,
        }),
        camara: CamaraFalsa(),
        geocodificacion: geocodificacion,
        ubicacion: UbicacionFalsa(),
        bus: bus,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return geocodificacion;
}

final Finder _campoDeDireccion = find.widgetWithText(
  TextField,
  'Ubicación (calle y altura)',
);

String _textoDelCampo(WidgetTester tester) =>
    tester.widget<TextField>(_campoDeDireccion).controller!.text;

Future<void> _tocarUsarMiUbicacion(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Usar mi ubicación'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Usar mi ubicación'));
  await tester.pump();
  await tester.pump();
}

void main() {
  group('GeocodificacionConNominatim', () {
    test('encuentra la calle con su altura', () async {
      final servicio = _servicio(
        (_) async => _json({
          'address': {'road': 'Calle Lavalle', 'house_number': '450'},
        }),
      );

      final resultado = await _preguntar(servicio);

      expect(resultado, isA<DireccionEncontrada>());
      expect((resultado as DireccionEncontrada).direccion, _calle);
    });

    test('sin altura devuelve solo la calle', () async {
      final servicio = _servicio(
        (_) async => _json({
          'address': {'road': 'Calle Lavalle'},
        }),
      );

      final resultado = await _preguntar(servicio) as DireccionEncontrada;

      expect(resultado.direccion, 'Calle Lavalle');
    });

    test('cuando no hay nada para esa coordenada es SinDireccion', () async {
      final servicio = _servicio(
        (_) async => _json({'error': 'Unable to geocode'}),
      );

      expect(await _preguntar(servicio), isA<SinDireccion>());
    });

    test('una respuesta sin calle es SinDireccion', () async {
      final servicio = _servicio(
        (_) async => _json({
          'address': {'country': 'Argentina'},
        }),
      );

      expect(await _preguntar(servicio), isA<SinDireccion>());
    });

    test('un error del servidor es NoSePudoConsultar', () async {
      final servicio = _servicio((_) async => _json({'error': 'x'}, 503));

      expect(await _preguntar(servicio), isA<NoSePudoConsultar>());
    });

    test('sin red es NoSePudoConsultar y no lanza', () async {
      final servicio = _servicio(
        (_) async => throw http.ClientException('sin red'),
      );

      expect(await _preguntar(servicio), isA<NoSePudoConsultar>());
    });

    test('una respuesta que no es JSON es NoSePudoConsultar', () async {
      final servicio = _servicio((_) async => http.Response('<html>', 200));

      expect(await _preguntar(servicio), isA<NoSePudoConsultar>());
    });

    testWidgets('si Nominatim no contesta en 5 segundos se rinde', (
      tester,
    ) async {
      final servicio = _servicio((_) => Completer<http.Response>().future);

      final futuro = _preguntar(servicio);
      await tester.pump(limiteDeGeocodificacion + const Duration(seconds: 1));

      expect(await futuro, isA<NoSePudoConsultar>());
    });

    test(
      'se identifica con el User-Agent de la app y pide lo acordado',
      () async {
        late http.Request pedido;
        final servicio = _servicio((request) async {
          pedido = request;
          return _json({'error': 'x'});
        });

        await _preguntar(servicio);

        expect(pedido.headers['User-Agent'], identificacionDeLaApp);
        expect(pedido.url.host, 'nominatim.openstreetmap.org');
        expect(pedido.url.path, '/reverse');
        expect(pedido.url.queryParameters['format'], 'jsonv2');
        expect(pedido.url.queryParameters['lat'], '-32.8902');
        expect(pedido.url.queryParameters['lon'], '-68.8462');
      },
    );
  });

  group('la calle en el formulario', () {
    testWidgets('la coordenada sale en el acto, sin esperar a Nominatim', (
      tester,
    ) async {
      final espera = Completer<void>();
      final geo = await _abrirFormulario(
        tester,
        geocodificacion: GeocodificacionFalsa(
          resultado: const DireccionEncontrada(_calle),
          espera: espera,
        ),
      );

      await _tocarUsarMiUbicacion(tester);

      expect(_textoDelCampo(tester), _coordenada);
      expect(geo.pedidos, 1);

      espera.complete(); // para que no quede nada pendiente
      await tester.pumpAndSettle();
    });

    testWidgets('cuando llega la calle reemplaza a la coordenada', (
      tester,
    ) async {
      final espera = Completer<void>();
      await _abrirFormulario(
        tester,
        geocodificacion: GeocodificacionFalsa(
          resultado: const DireccionEncontrada(_calle),
          espera: espera,
        ),
      );
      await _tocarUsarMiUbicacion(tester);

      espera.complete();
      await tester.pumpAndSettle();

      expect(_textoDelCampo(tester), _calle);
      // La coordenada sigue a la vista como respaldo.
      expect(find.text(_coordenada), findsOneWidget);
    });

    testWidgets('si el vecino escribió en el medio, la calle no lo pisa', (
      tester,
    ) async {
      final espera = Completer<void>();
      await _abrirFormulario(
        tester,
        geocodificacion: GeocodificacionFalsa(
          resultado: const DireccionEncontrada(_calle),
          espera: espera,
        ),
      );
      await _tocarUsarMiUbicacion(tester);

      await tester.enterText(_campoDeDireccion, 'Frente al kiosco');
      espera.complete();
      await tester.pumpAndSettle();

      expect(_textoDelCampo(tester), 'Frente al kiosco');
    });

    testWidgets('si ya había texto antes de tocar el botón, no se pisa', (
      tester,
    ) async {
      final geo = await _abrirFormulario(
        tester,
        geocodificacion: GeocodificacionFalsa(
          resultado: const DireccionEncontrada(_calle),
        ),
      );
      await tester.enterText(_campoDeDireccion, 'Mi casa');

      await _tocarUsarMiUbicacion(tester);
      await tester.pumpAndSettle();

      expect(_textoDelCampo(tester), 'Mi casa');
      expect(geo.pedidos, 1);
    });

    testWidgets('si la consulta falla, queda la coordenada', (tester) async {
      await _abrirFormulario(
        tester,
        geocodificacion: GeocodificacionFalsa(
          resultado: const NoSePudoConsultar(detalle: 'sin red'),
        ),
      );

      await _tocarUsarMiUbicacion(tester);
      await tester.pumpAndSettle();

      expect(_textoDelCampo(tester), _coordenada);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si no hay calle para ese punto, queda la coordenada', (
      tester,
    ) async {
      await _abrirFormulario(tester, geocodificacion: GeocodificacionFalsa());

      await _tocarUsarMiUbicacion(tester);
      await tester.pumpAndSettle();

      expect(_textoDelCampo(tester), _coordenada);
    });

    testWidgets('Quitar vacía el campo y una respuesta tardía no vuelve', (
      tester,
    ) async {
      final espera = Completer<void>();
      await _abrirFormulario(
        tester,
        geocodificacion: GeocodificacionFalsa(
          resultado: const DireccionEncontrada(_calle),
          espera: espera,
        ),
      );
      await _tocarUsarMiUbicacion(tester);

      await tester.tap(find.text('Quitar'));
      await tester.pump();
      espera.complete();
      await tester.pumpAndSettle();

      expect(_textoDelCampo(tester), isEmpty);
    });
  });
}
