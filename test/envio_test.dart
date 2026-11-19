import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Sin red, Firestore encola la escritura y la da por buena. Estas pruebas
// fijan que el envío se decide ANTES de escribir: sin red el reporte sigue
// "pendiente de envío", y cuando la red vuelve con la app abierta se
// reintenta.

Reporte _pendiente(String id) =>
    reporteDePrueba(id: id, estado: EstadoReporte.pendiente);

void main() {
  group('el repositorio y la red', () {
    test('sin red el envío falla y no se escribe nada', () async {
      final servicio = ServicioFalso();
      final repositorio = ReporteRepositoryRemoto(
        servicio,
        conectividad: ConectividadFalsa(redInicial: false),
      );
      await repositorio.agregar(_pendiente('p1'));

      await expectLater(
        repositorio.enviarPendiente('p1'),
        throwsA(isA<SinRedException>()),
      );

      expect(servicio.envios, 0);
      final reportes = await repositorio.obtenerReportes();
      expect(reportes.first.estado, EstadoReporte.pendiente);
    });

    test('con red el reporte se envía y pasa a recibido', () async {
      final servicio = ServicioFalso();
      final repositorio = ReporteRepositoryRemoto(
        servicio,
        conectividad: ConectividadFalsa(),
      );
      await repositorio.agregar(_pendiente('p1'));

      await repositorio.enviarPendiente('p1');

      expect(servicio.envios, 1);
      final reportes = await repositorio.obtenerReportes();
      expect(reportes.first.estado, EstadoReporte.recibido);
    });
  });

  group('el ViewModel y la red', () {
    test('sin red el reporte queda pendiente', () async {
      final servicio = ServicioFalso();
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(
          servicio,
          conectividad: ConectividadFalsa(redInicial: false),
        ),
        conectividad: ConectividadFalsa(redInicial: false),
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(vm.reporteActual('nuevo')!.estado, EstadoReporte.pendiente);
      expect(servicio.envios, 0);

      vm.dispose();
    });

    test('con red el reporte se envía', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa();
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(vm.reporteActual('nuevo')!.estado, EstadoReporte.recibido);
      expect(servicio.envios, 1);

      vm.dispose();
    });

    test('al volver la red, el pendiente se reintenta', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa(redInicial: false);
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vm.reporteActual('nuevo')!.estado, EstadoReporte.pendiente);

      red.cambiar(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(vm.reporteActual('nuevo')!.estado, EstadoReporte.recibido);
      expect(servicio.envios, 1);

      vm.dispose();
    });

    test('volver la red de nuevo no reenvía lo que ya salió', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa(redInicial: false);
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));
      red.cambiar(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      red.cambiar(false);
      red.cambiar(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(servicio.envios, 1);

      vm.dispose();
    });

    test('al cargar con red, un pendiente de antes se envía', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa();
      final repositorio = ReporteRepositoryRemoto(servicio, conectividad: red);
      // Quedó de una sesión anterior: nadie lo agrega en esta.
      await repositorio.agregar(_pendiente('viejo'));
      final vm = ReportesViewModel(
        repositorio: repositorio,
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );

      await vm.cargar();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(servicio.envios, 1);
      expect(vm.reporteActual('viejo')!.estado, EstadoReporte.recibido);

      vm.dispose();
    });

    test('al cargar sin red, el pendiente de antes sigue pendiente', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa(redInicial: false);
      final repositorio = ReporteRepositoryRemoto(servicio, conectividad: red);
      await repositorio.agregar(_pendiente('viejo'));
      final vm = ReportesViewModel(
        repositorio: repositorio,
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );

      await vm.cargar();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(servicio.envios, 0);
      expect(vm.reporteActual('viejo')!.estado, EstadoReporte.pendiente);

      vm.dispose();
    });

    test('al cargar sin red, ni siquiera intenta enviar', () async {
      // Con un repositorio que no chequea la red por su cuenta, solo el
      // ViewModel puede evitar el intento.
      final repositorio = RepositorioFalso(reportes: [_pendiente('viejo')]);
      final vm = ReportesViewModel(
        repositorio: repositorio,
        conectividad: ConectividadFalsa(redInicial: false),
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );

      await vm.cargar();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(repositorio.enviados, isEmpty);

      vm.dispose();
    });

    test('cargar dos veces seguidas no envía el pendiente dos veces', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa();
      final repositorio = ReporteRepositoryRemoto(servicio, conectividad: red);
      await repositorio.agregar(_pendiente('viejo'));
      final vm = ReportesViewModel(
        repositorio: repositorio,
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );

      // Es lo que pasa al volver a la app: `_actualizarTodo` vuelve a
      // cargar mientras el primer envío puede seguir en curso.
      await vm.cargar();
      await vm.cargar();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(servicio.envios, 1);

      vm.dispose();
    });

    test('al volver la red espera antes de reintentar', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa(redInicial: false);
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: const Duration(milliseconds: 300),
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      red.cambiar(true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // La interfaz volvió, pero la conexión todavía no sirve: no se toca
      // el servicio hasta que pase la espera.
      expect(servicio.intentos, 0);

      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(servicio.envios, 1);

      vm.dispose();
    });

    test('si el primer intento falla, reintenta una vez más', () async {
      final servicio = ServicioFalso()..fallosPorHacer = 1;
      final red = ConectividadFalsa(redInicial: false);
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      red.cambiar(true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(servicio.intentos, 2);
      expect(vm.reporteActual('nuevo')!.estado, EstadoReporte.recibido);

      vm.dispose();
    });

    test('si falla las dos veces, no insiste más', () async {
      final servicio = ServicioFalso()..fallosPorHacer = 10;
      final red = ConectividadFalsa(redInicial: false);
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      red.cambiar(true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(servicio.intentos, 2);
      expect(vm.reporteActual('nuevo')!.estado, EstadoReporte.pendiente);

      vm.dispose();
    });

    test('dispose durante la espera cancela el reintento', () async {
      final servicio = ServicioFalso();
      final red = ConectividadFalsa(redInicial: false);
      final vm = ReportesViewModel(
        repositorio: ReporteRepositoryRemoto(servicio, conectividad: red),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: const Duration(milliseconds: 100),
      );
      await vm.cargar();
      await vm.agregar(_pendiente('nuevo'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      red.cambiar(true);

      vm.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 250));

      expect(servicio.intentos, 0);
    });

    test('dispose deja de escuchar la red', () async {
      final red = ConectividadFalsa();
      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(),
        conectividad: red,
        demoraDeEnvio: Duration.zero,
        esperaTrasVolverLaRed: Duration.zero,
      );
      expect(red.tieneOyentes, isTrue);

      vm.dispose();

      expect(red.tieneOyentes, isFalse);
    });
  });
}
