import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El seguimiento de un reporte es la diferencia entre un Future y un
// Stream: `enviarPendiente` pregunta una vez y recibe UNA respuesta;
// `seguirEstado` no pregunta nada y recibe MUCHAS, a medida que el
// municipio va moviendo el reporte.

void main() {
  test('el repositorio convierte cada estado que llega', () async {
    final servicio = ServicioFalso(
      estadosASeguir: const ['enRevision', 'derivado', 'resuelto'],
    );
    final repositorio = ReporteRepositoryRemoto(servicio);
    await repositorio.obtenerReportes();

    // toList() espera hasta el evento de fin y junta todo.
    final estados = await repositorio.seguirEstado('r1').toList();

    expect(estados, [
      EstadoReporte.enRevision,
      EstadoReporte.derivado,
      EstadoReporte.resuelto,
    ]);
  });

  test('el estado que llega queda guardado en el repositorio', () async {
    final servicio = ServicioFalso(estadosASeguir: const ['derivado']);
    final repositorio = ReporteRepositoryRemoto(servicio);
    await repositorio.obtenerReportes();

    await repositorio.seguirEstado('r1').toList();

    final reportes = await repositorio.obtenerReportes();
    expect(reportes.first.estado, EstadoReporte.derivado);
  });

  test('al resolverse guarda la fecha, con el reloj inyectado', () async {
    final servicio = ServicioFalso(estadosASeguir: const ['resuelto']);
    final repositorio = ReporteRepositoryRemoto(
      servicio,
      // Sin un reloj fijo, esta prueba daría un resultado distinto cada
      // vez que se corre.
      reloj: RelojFijo(DateTime(2026, 10, 30, 12)),
    );
    await repositorio.obtenerReportes();

    await repositorio.seguirEstado('r1').toList();

    final reportes = await repositorio.obtenerReportes();
    expect(reportes.first.fechaResolucion, DateTime(2026, 10, 30, 12));
  });

  test('el ViewModel se actualiza con cada estado nuevo', () async {
    final vm = ReportesViewModel(
      repositorio: RepositorioFalso(
        reportes: [],
        estadosASeguir: const [
          EstadoReporte.enRevision,
          EstadoReporte.derivado,
        ],
      ),
      demoraDeEnvio: Duration.zero,
    );
    await vm.cargar();
    await vm.agregar(reporteDePrueba(id: 'a'));

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(vm.reportes.first.estado, EstadoReporte.derivado);

    vm.dispose();
  });

  test('dispose corta la cola y el seguimiento', () async {
    final vm = ReportesViewModel(
      repositorio: RepositorioFalso(
        reportes: [],
        estadosASeguir: const [EstadoReporte.derivado],
      ),
      demoraDeEnvio: Duration.zero,
    );
    await vm.cargar();
    await vm.agregar(reporteDePrueba(id: 'a', estado: EstadoReporte.pendiente));

    // Se cierra la pantalla antes de que la cola recupere señal.
    vm.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // El reporte quedó como estaba: el temporizador y la suscripción se
    // cancelaron. Si no se cancelaran, el ViewModel seguiría avisando
    // después de muerto y Flutter tiraría "notifyListeners() called
    // after dispose()".
    expect(vm.reportes.first.estado, EstadoReporte.pendiente);
  });
}
