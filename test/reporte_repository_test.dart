import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El repositorio recibe el servicio por constructor, así que acá le
// pasamos uno falso que responde al instante y cuenta los pedidos. Con
// eso se puede comprobar lo único que el repositorio decide por su
// cuenta: cuándo usa la caché y cuándo la tira.

void main() {
  test('la segunda lectura sale de la caché, sin pedir de nuevo', () async {
    final servicio = ServicioFalso();
    final repositorio = ReporteRepositoryRemoto(servicio);

    await repositorio.obtenerReportes();
    await repositorio.obtenerReportes();

    expect(servicio.pedidosDeReportes, 1);
  });

  test('refrescar tira la caché y vuelve a pedir todo', () async {
    final servicio = ServicioFalso();
    final repositorio = ReporteRepositoryRemoto(servicio);

    await repositorio.obtenerReportes();
    await repositorio.obtenerPuntos();
    await repositorio.refrescar();

    // Dos veces cada cosa: la primera lectura y el refresco.
    expect(servicio.pedidosDeReportes, 2);
    expect(servicio.pedidosDePuntos, 2);
  });

  test('convierte el JSON en objetos de dominio', () async {
    final repositorio = ReporteRepositoryRemoto(ServicioFalso());

    final reportes = await repositorio.obtenerReportes();

    expect(reportes.length, 1);
    expect(reportes.first.categoria, 'Pozo o bache');
    expect(reportes.first.zona, 'Microcentro');
    expect(reportes.first.diasHastaResolver, isNull);
  });

  test('la lista que entrega no se puede modificar', () async {
    final repositorio = ReporteRepositoryRemoto(ServicioFalso());

    final reportes = await repositorio.obtenerReportes();

    expect(() => reportes.clear(), throwsUnsupportedError);
  });
}
