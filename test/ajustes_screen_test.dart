import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/push_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/ajustes/widgets/ajustes_screen.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Lo que Ajustes muestra de la tarea en segundo plano. El ViewModel ya
// leía la marca, pero ninguna prueba abría la pantalla, y la línea no
// se dibujaba en ningún caso.

Future<void> _abrirAjustes(
  WidgetTester tester,
  Preferencias preferencias,
) async {
  final bus = BusDeEventos();
  addTearDown(bus.cerrar);
  final reportes = ReportesViewModel(repositorio: RepositorioFalso());
  addTearDown(reportes.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: AjustesScreen(
        viewModel: reportes,
        onBorrado: () {},
        preferencias: preferencias,
        notificaciones: NotificacionesFalsas(),
        push: PushSimulado(),
        tareas: TareasFalsas(),
        bus: bus,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final textoDeLaMarca = find.textContaining('Última tarea en segundo plano');

  testWidgets('si la tarea nunca corrió, lo dice', (tester) async {
    await _abrirAjustes(tester, preferenciasEnMemoria());

    await tester.scrollUntilVisible(textoDeLaMarca, 200);

    expect(
      find.text('Última tarea en segundo plano: todavía no corrió'),
      findsOneWidget,
    );
  });

  testWidgets('si la tarea corrió, muestra la fecha y la hora', (tester) async {
    final preferencias = preferenciasEnMemoria();
    await preferencias.guardarUltimaTarea(DateTime(2026, 11, 14, 9, 5));
    await _abrirAjustes(tester, preferencias);

    await tester.scrollUntilVisible(textoDeLaMarca, 200);

    expect(
      find.text('Última tarea en segundo plano: 14/11/2026 09:05'),
      findsOneWidget,
    );
  });
}
