import 'dart:async';

import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:ecoruta/data/services/reloj.dart';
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
    await vm.agregar(reporteDePrueba(id: 'a', estado: EstadoReporte.pendiente));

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
  group('un estado igual al guardado no es un cambio', () {
    test('si llega el que ya tenemos, no se propaga', () async {
      // El reporte de `ServicioFalso` está "recibido": un servicio real
      // emite eso mismo apenas uno se suscribe.
      final servicio = ServicioFalso(estadosASeguir: const ['recibido']);
      final repositorio = ReporteRepositoryRemoto(servicio);
      await repositorio.obtenerReportes();

      final estados = await repositorio.seguirEstado('r1').toList();

      expect(estados, isEmpty);
    });

    test('si el primero ya es distinto, llega: cambió con la app '
        'cerrada', () async {
      final servicio = ServicioFalso(
        estadosASeguir: const ['recibido', 'derivado'],
      );
      final repositorio = ReporteRepositoryRemoto(servicio);
      await repositorio.obtenerReportes();

      final estados = await repositorio.seguirEstado('r1').toList();

      expect(estados, [EstadoReporte.derivado]);
    });

    test('un refrescar entre medio no se traga el cambio', () async {
      final servicio = ServicioFalso(estadosASeguir: const ['derivado']);
      final espera = Completer<void>();
      servicio.antesDeEmitir = espera.future;
      final repositorio = ReporteRepositoryRemoto(servicio);
      await repositorio.obtenerReportes(); // r1 está "recibido"

      final estados = repositorio.seguirEstado('r1').toList();
      await Future<void>.delayed(Duration.zero); // ya se suscribió

      // El municipio lo deriva y la app lo trae al volver a primer plano:
      // `refrescar` pisa la caché con "derivado" sin avisarle a nadie.
      servicio.estadoDelListado = 'derivado';
      await repositorio.refrescar();
      espera.complete();

      // Contra la caché el dato sería "igual" y el aviso se perdería.
      expect(await estados, [EstadoReporte.derivado]);
    });

    test('un resuelto repetido no pisa la fecha de resolución', () async {
      final reloj = _RelojQueAvanza(DateTime(2026, 10, 30, 12));
      final servicio = ServicioFalso(
        // El del medio vuelve atrás para que el segundo "resuelto" no lo
        // filtre la comparación por valor y llegue hasta `_guardarEstado`.
        estadosASeguir: const ['resuelto', 'derivado', 'resuelto'],
      );
      final repositorio = ReporteRepositoryRemoto(servicio, reloj: reloj);
      await repositorio.obtenerReportes();

      await repositorio.seguirEstado('r1').toList();

      final reportes = await repositorio.obtenerReportes();
      expect(reportes.first.fechaResolucion, DateTime(2026, 10, 30, 12));
    });
  });

  test('enviarPendiente le pasa al servicio el reporte entero', () async {
    final servicio = ServicioFalso();
    final repositorio = ReporteRepositoryRemoto(servicio);
    final pendiente = reporteDePrueba(
      id: 'p1',
      estado: EstadoReporte.pendiente,
    );
    await repositorio.agregar(pendiente);

    await repositorio.enviarPendiente('p1');

    expect(servicio.ultimoEnviado, pendiente.aJson());
  });
}

/// Un reloj que da una hora distinta cada vez que se lo consulta.
class _RelojQueAvanza implements Reloj {
  _RelojQueAvanza(this._ahora);

  DateTime _ahora;

  @override
  DateTime ahora() {
    final DateTime actual = _ahora;
    _ahora = _ahora.add(const Duration(hours: 1));
    return actual;
  }
}
