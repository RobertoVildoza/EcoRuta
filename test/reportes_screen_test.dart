import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:ecoruta/ui/reportes/widgets/reportes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Las primeras pruebas que levantan una pantalla.
//
// El ViewModel y el repositorio ya están cubiertos sin widgets; lo que
// estas ven es lo que solo existe en el árbol: qué se dibuja para cada
// estado y qué pasa al tocar. La lógica sigue en el ViewModel y los
// dobles salen de fakes.dart.

/// La pantalla de "Mis reportes" con un reporte de "Semáforo roto".
Future<ReportesViewModel> _armarPantalla(
  WidgetTester tester, {
  bool falla = false,
  bool cargar = true,
}) async {
  final vm = ReportesViewModel(repositorio: RepositorioFalso(falla: falla));
  if (cargar) await vm.cargar();
  addTearDown(vm.dispose);

  await tester.pumpWidget(MaterialApp(home: ReportesScreen(viewModel: vm)));
  return vm;
}

void main() {
  group('el menú de acciones de la fila', () {
    /// Abre la categoría y toca los tres puntos del primer reporte.
    Future<void> abrirElMenu(WidgetTester tester) async {
      await _armarPantalla(tester);
      await tester.tap(find.text('Semáforo roto'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Acciones'));
      await tester.pumpAndSettle();
    }

    testWidgets('abrirlo no lanza ninguna excepción', (tester) async {
      await abrirElMenu(tester);

      // Es lo que el ExpansionTile con PageStorageKey rompía: el menú
      // leía su posición de scroll del casillero donde el acordeón había
      // guardado un bool.
      expect(tester.takeException(), isNull);
    });

    testWidgets('muestra las dos opciones', (tester) async {
      await abrirElMenu(tester);

      expect(find.text('Ver detalle'), findsOneWidget);
      expect(find.text('Destacar'), findsOneWidget);
    });
  });

  group('los tres estados de la pantalla', () {
    testWidgets('cargando muestra el indicador', (tester) async {
      await _armarPantalla(tester, cargar: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('con error muestra la vista con Reintentar', (tester) async {
      await _armarPantalla(tester, falla: true);

      expect(find.text('No pudimos cargar tus reportes'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('con éxito muestra la lista', (tester) async {
      await _armarPantalla(tester);

      expect(find.text('Semáforo roto'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
    });
  });
}
