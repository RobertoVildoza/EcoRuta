import 'dart:async';

import 'package:ecoruta/data/services/push_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/domain/politica_de_avisos.dart';
import 'package:ecoruta/ui/detalle/widgets/detalle_screen.dart';
import 'package:ecoruta/ui/principal/widgets/principal_screen.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Tocar un aviso tiene que abrir el DETALLE del reporte, no solo la
// pestaña. El arranque en frío es el caso difícil: el toque llega
// antes que la lista de reportes.

/// Un repositorio que no entrega los reportes hasta que la prueba lo
/// decide: imita la app que acaba de arrancar.
class _RepositorioLento extends RepositorioFalso {
  _RepositorioLento(List<Reporte> reportes) : super(reportes: reportes);

  final Completer<void> _puerta = Completer<void>();

  void entregar() => _puerta.complete();

  @override
  Future<List<Reporte>> obtenerReportes() async {
    await _puerta.future;
    return super.obtenerReportes();
  }
}

void main() {
  group('PoliticaDeAvisos.idDePayload', () {
    const politica = PoliticaDeAvisos();

    test('devuelve el id que armó payloadPara', () {
      final reporte = reporteDePrueba(id: 'abc');

      expect(politica.idDePayload(politica.payloadPara(reporte)), 'abc');
    });

    test('un payload que no es de un reporte no tiene id', () {
      expect(politica.idDePayload('otra-cosa:1'), isNull);
      expect(politica.idDePayload('reporte:'), isNull);
    });
  });

  group('ReportesViewModel.reportePorId', () {
    test('encuentra el reporte cuando la lista ya cargó', () async {
      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(reportes: [reporteDePrueba(id: 'r7')]),
      );
      addTearDown(vm.dispose);
      await vm.cargar();

      expect((await vm.reportePorId('r7'))?.id, 'r7');
    });

    test('si la lista todavía carga, espera y lo encuentra', () async {
      final repo = _RepositorioLento([reporteDePrueba(id: 'r7')]);
      final vm = ReportesViewModel(repositorio: repo);
      addTearDown(vm.dispose);
      unawaited(vm.cargar());

      Reporte? encontrado;
      final busqueda = vm.reportePorId('r7').then((r) => encontrado = r);
      await Future<void>.delayed(Duration.zero);
      expect(encontrado, isNull); // sigue esperando, no se descartó

      repo.entregar();
      await busqueda;

      expect(encontrado?.id, 'r7');
    });

    test('un id que no existe devuelve null', () async {
      final vm = ReportesViewModel(repositorio: RepositorioFalso());
      addTearDown(vm.dispose);
      await vm.cargar();

      expect(await vm.reportePorId('no-existe'), isNull);
    });

    test('si la carga falla devuelve null y no se cuelga', () async {
      final vm = ReportesViewModel(repositorio: RepositorioFalso(falla: true));
      addTearDown(vm.dispose);
      await vm.cargar();

      expect(await vm.reportePorId('r1'), isNull);
    });
  });

  group('tocar un aviso en la pantalla principal', () {
    late NotificacionesFalsas notificaciones;

    Future<void> armar(WidgetTester tester, RepositorioFalso repo) async {
      notificaciones = NotificacionesFalsas();
      final bus = BusDeEventos();
      addTearDown(bus.cerrar);
      addTearDown(notificaciones.cerrar);

      await tester.pumpWidget(
        MaterialApp(
          home: PrincipalScreen(
            repositorio: repo,
            notificaciones: notificaciones,
            push: PushSimulado(),
            tareas: TareasFalsas(),
            conectividad: ConectividadFalsa(),
            camara: CamaraFalsa(),
            geocodificacion: GeocodificacionFalsa(),
            ubicacion: UbicacionFalsa(),
            bus: bus,
            preferencias: preferenciasEnMemoria(),
          ),
        ),
      );
    }

    testWidgets('con la lista cargada abre el detalle de ese reporte', (
      tester,
    ) async {
      await armar(
        tester,
        RepositorioFalso(
          reportes: [
            reporteDePrueba(id: 'a', numero: '1111'),
            reporteDePrueba(id: 'b', numero: '2222'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      notificaciones.simularToque('reporte:b');
      await tester.pumpAndSettle();

      expect(find.byType(DetalleScreen), findsOneWidget);
      expect(find.text('Reporte N.° 2222'), findsOneWidget);
    });

    testWidgets('con la app recién abierta espera la lista y lo abre', (
      tester,
    ) async {
      final repo = _RepositorioLento([
        reporteDePrueba(id: 'b', numero: '2222'),
      ]);
      await armar(tester, repo);

      // El toque llega con la lista todavía cargando.
      notificaciones.simularToque('reporte:b');
      await tester.pump();
      expect(find.byType(DetalleScreen), findsNothing);

      repo.entregar();
      await tester.pumpAndSettle();

      expect(find.text('Reporte N.° 2222'), findsOneWidget);
    });

    testWidgets('si el reporte no existe lo dice y no abre nada', (
      tester,
    ) async {
      await armar(tester, RepositorioFalso());
      await tester.pumpAndSettle();

      notificaciones.simularToque('reporte:fantasma');
      await tester.pumpAndSettle();

      expect(find.byType(DetalleScreen), findsNothing);
      expect(find.text('No encontramos ese reporte.'), findsOneWidget);
    });
  });
}
