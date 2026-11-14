import 'dart:typed_data';

import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/camara_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/nuevo_reporte/widgets/nuevo_reporte_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El diálogo de privacidad del formulario, visto desde la pantalla.
//
// La pregunta es de la vista (necesita un BuildContext) y por eso no la
// alcanza ninguna prueba del ViewModel: este es el único lugar donde se
// ve que, con la cámara apagada, sacar la foto pregunta primero.

const String _botonDeFoto = 'Sacar una foto (opcional)';
const String _pregunta = '¿Permitir que EcoRuta use la cámara?';

/// El formulario con sus dobles a la vista, con la cámara apagada salvo
/// que se pida [autorizada].
///
/// La cámara contesta `SinFoto`: lo que se prueba es que se la llame, y
/// una foto de mentira no se puede dibujar.
Future<({Preferencias preferencias, CamaraFalsa camara})> _abrirFormulario(
  WidgetTester tester, {
  bool autorizada = false,
}) async {
  final preferencias = preferenciasEnMemoria({
    if (autorizada) Preferencias.claveCamara: true,
  });
  final camara = CamaraFalsa(resultado: const SinFoto());
  final bus = BusDeEventos();
  addTearDown(bus.cerrar);

  await tester.pumpWidget(
    MaterialApp(
      home: NuevoReporteScreen(
        preferencias: preferencias,
        camara: camara,
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
        bus: bus,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (preferencias: preferencias, camara: camara);
}

/// Toca "Sacar una foto": el botón está al final de un formulario que
/// se desplaza, así que primero hay que traerlo a la vista.
Future<void> _tocarSacarFoto(WidgetTester tester) async {
  await tester.ensureVisible(find.text(_botonDeFoto));
  await tester.pumpAndSettle();
  await tester.tap(find.text(_botonDeFoto));
  await tester.pumpAndSettle();
}

void main() {
  group('sacar la foto con la cámara apagada', () {
    testWidgets('pregunta antes de abrirla', (tester) async {
      final dobles = await _abrirFormulario(tester);

      await _tocarSacarFoto(tester);

      expect(find.text(_pregunta), findsOneWidget);
      expect(dobles.camara.pedidos, 0);
    });

    testWidgets('al tocar Permitir guarda la preferencia y la usa', (
      tester,
    ) async {
      final dobles = await _abrirFormulario(tester);
      await _tocarSacarFoto(tester);

      await tester.tap(find.text('Permitir'));
      await tester.pumpAndSettle();

      expect(await dobles.preferencias.camaraActivada(), isTrue);
      expect(dobles.camara.pedidos, 1);
    });

    testWidgets('al tocar Ahora no no guarda nada ni la abre', (tester) async {
      final dobles = await _abrirFormulario(tester);
      await _tocarSacarFoto(tester);

      await tester.tap(find.text('Ahora no'));
      await tester.pumpAndSettle();

      expect(await dobles.preferencias.camaraActivada(), isFalse);
      expect(dobles.camara.pedidos, 0);
    });

    testWidgets('unos bytes que no son una imagen no rompen la vista previa', (
      tester,
    ) async {
      final dobles = await _abrirFormulario(tester, autorizada: true);
      // [1, 2, 3] no es una imagen: es lo que prepararFoto devuelve sin
      // tocar cuando no puede decodificar.
      dobles.camara.resultado = FotoTomada(Uint8List.fromList([1, 2, 3]));

      await _tocarSacarFoto(tester);
      // La decodificación corre en el motor, fuera del reloj falso.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('No pudimos leer esa foto'), findsOneWidget);
      expect(find.textContaining('Sacala de nuevo'), findsOneWidget);
      expect(find.text('Sin foto'), findsNothing);
    });

    testWidgets('ya autorizada, no vuelve a preguntar', (tester) async {
      final dobles = await _abrirFormulario(tester, autorizada: true);

      await _tocarSacarFoto(tester);

      expect(find.text(_pregunta), findsNothing);
      expect(dobles.camara.pedidos, 1);
    });
  });
}
