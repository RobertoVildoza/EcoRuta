import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/core/estado_carga.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  test('cargar con éxito deja el estado en exito y trae reportes', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso());
    await vm.cargar();

    expect(vm.estado, EstadoCarga.exito);
    expect(vm.reportes.length, 1);
    expect(vm.hayReportes, isTrue);
  });

  test('si el repositorio falla, el estado queda en error', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso(falla: true));
    await vm.cargar();

    expect(vm.estado, EstadoCarga.error);
  });

  test('avisa dos veces: al empezar a cargar y al terminar', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso());
    var avisos = 0;
    vm.addListener(() => avisos++);
    await vm.cargar();

    expect(avisos, 2);
  });

  test('la vista no puede modificar la lista de reportes', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso());
    await vm.cargar();

    expect(() => vm.reportes.add(reporteDePrueba()), throwsUnsupportedError);
  });

  test('pendientes no cuenta los resueltos ni los dados de baja', () async {
    final vm = ReportesViewModel(
      repositorio: RepositorioFalso(
        reportes: [
          reporteDePrueba(id: 'a', estado: EstadoReporte.recibido),
          reporteDePrueba(id: 'b', estado: EstadoReporte.resuelto),
          reporteDePrueba(id: 'c', motivoBaja: 'duplicado'),
        ],
      ),
    );
    await vm.cargar();

    expect(vm.pendientes, 1);
  });

  test('las categorías no se repiten', () async {
    final vm = ReportesViewModel(
      repositorio: RepositorioFalso(
        reportes: [
          reporteDePrueba(id: 'a', categoria: 'Semáforo roto'),
          reporteDePrueba(id: 'b', categoria: 'Semáforo roto'),
          reporteDePrueba(id: 'c', categoria: 'Pozo o bache'),
        ],
      ),
    );
    await vm.cargar();

    expect(vm.categorias, ['Semáforo roto', 'Pozo o bache']);
    expect(vm.deCategoria('Semáforo roto').length, 2);
  });

  test('agregar deja el reporte primero y pendiente de envío', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso());
    await vm.cargar();

    final nuevo = reporteDePrueba(id: 'nuevo', estado: EstadoReporte.pendiente);
    await vm.agregar(nuevo);

    expect(vm.reportes.first.id, 'nuevo');
    expect(vm.reportes.first.estado, EstadoReporte.pendiente);

    vm.dispose(); // cancela el temporizador de la cola sin conexión
  });

  test('alternar el destacado lo marca y lo desmarca', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso());
    await vm.cargar();
    final reporte = vm.reportes.first;

    vm.alternarDestacado(reporte.id);
    expect(vm.estaDestacado(reporte), isTrue);

    vm.alternarDestacado(reporte.id);
    expect(vm.estaDestacado(reporte), isFalse);
  });

  test('un reporte que pasa a resuelto con la app abierta trae la fecha '
      'de resolución que guardó el repositorio', () async {
    final repositorio = RepositorioFalso(
      reportes: [reporteDePrueba(id: 'a', fechaAlta: DateTime(2026, 10, 1))],
      estadosASeguir: const [EstadoReporte.resuelto],
    );
    final vm = ReportesViewModel(repositorio: repositorio);

    await vm.cargar();
    // El seguimiento es un Stream: le damos tiempo al bucle de eventos.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final reporte = vm.reportes.single;
    expect(reporte.estado, EstadoReporte.resuelto);
    expect(reporte.fechaResolucion, repositorio.fechaAlResolver);
    expect(reporte.diasHastaResolver, 10);
  });

  test('borrar todo deja la lista vacía', () async {
    final vm = ReportesViewModel(repositorio: RepositorioFalso());
    await vm.cargar();
    await vm.borrarTodo();

    expect(vm.hayReportes, isFalse);
    expect(vm.idDestacado, '');
  });
}
