import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/detalle/widgets/detalle_screen.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:ecoruta/ui/reportes/widgets/chip_estado.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El detalle observa al ViewModel. Antes recibía un Reporte por
// constructor, una copia congelada en el estado con que se abrió, y
// seguía mostrando "pendiente" aunque el municipio ya lo hubiera movido.

/// El texto de la etiqueta de estado de la pantalla.
String _etiquetaDeEstado(WidgetTester tester) {
  final chip = find.byType(ChipEstado);
  return tester
      .widget<Text>(find.descendant(of: chip, matching: find.byType(Text)))
      .data!;
}

Future<ReportesViewModel> _abrirDetalle(WidgetTester tester) async {
  final vm = ReportesViewModel(
    repositorio: RepositorioFalso(
      reportes: [],
      estadosASeguir: const [EstadoReporte.derivado],
    ),
    // Un segundo, y no cero: la prueba avanza el reloj a mano para que
    // la cola "recupere señal" y el municipio mueva el reporte.
    demoraDeEnvio: const Duration(seconds: 1),
  );
  await vm.cargar();
  await vm.agregar(
    reporteDePrueba(id: 'a', estado: EstadoReporte.pendiente, numero: '—'),
  );

  await tester.pumpWidget(
    MaterialApp(
      home: DetalleScreen(idDelReporte: 'a', viewModel: vm),
    ),
  );
  return vm;
}

void main() {
  testWidgets('muestra el estado con que se abrió', (tester) async {
    final vm = await _abrirDetalle(tester);

    expect(_etiquetaDeEstado(tester), 'Pendiente de envío');

    vm.dispose(); // cancela la cola: un Timer pendiente rompe la prueba
  });

  testWidgets('un cambio de estado en el ViewModel se ve en pantalla', (
    tester,
  ) async {
    final vm = await _abrirDetalle(tester);
    expect(_etiquetaDeEstado(tester), 'Pendiente de envío');

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(_etiquetaDeEstado(tester), 'Derivado al área');
    expect(find.text('Reporte N.° 9999'), findsOneWidget);

    vm.dispose();
  });

  testWidgets('si el reporte desaparece de la lista no se rompe', (
    tester,
  ) async {
    final vm = await _abrirDetalle(tester);

    await vm.borrarTodo();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Este reporte ya no está.'), findsOneWidget);

    vm.dispose();
  });
}
