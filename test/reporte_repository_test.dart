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
  group('un documento roto no tira abajo la carga', () {
    Map<String, dynamic> reporte(String id, {Object? estado = 'recibido'}) => {
      'id': id,
      'titulo': 'Pozo',
      'direccion': 'Mitre 100',
      'categoria': 'Pozo o bache',
      'estado': estado,
      'numero': '1000',
      'fecha_alta': '2026-10-01T10:00:00',
      'zona': 'Microcentro',
    };

    Map<String, dynamic> punto(String titulo, {Object? tipo = 'corte'}) => {
      'tipo': tipo,
      'titulo': titulo,
      'detalle': 'hoy',
      'latitud': -32.89,
      'longitud': -68.845,
    };

    test('un reporte con un estado que no existe se saltea', () async {
      final servicio = ServicioFalso()
        ..reportesCrudos = [
          reporte('bueno1'),
          reporte('roto', estado: 'inventado'),
          reporte('bueno2'),
        ];
      final repositorio = ReporteRepositoryRemoto(servicio);

      final reportes = await repositorio.obtenerReportes();

      expect(reportes.map((r) => r.id), ['bueno1', 'bueno2']);
    });

    test('un reporte con un campo del tipo equivocado se saltea', () async {
      final servicio = ServicioFalso()
        ..reportesCrudos = [
          reporte('bueno1'),
          reporte('roto', estado: 42),
          reporte('bueno2'),
        ];
      final repositorio = ReporteRepositoryRemoto(servicio);

      final reportes = await repositorio.obtenerReportes();

      expect(reportes.map((r) => r.id), ['bueno1', 'bueno2']);
    });

    test('un punto con un tipo que no existe se saltea', () async {
      final servicio = ServicioFalso()
        ..puntosCrudos = [
          punto('bueno1'),
          punto('roto', tipo: 'inventado'),
          punto('bueno2'),
        ];
      final repositorio = ReporteRepositoryRemoto(servicio);

      final puntos = await repositorio.obtenerPuntos();

      expect(puntos.map((p) => p.titulo), ['bueno1', 'bueno2']);
    });

    test('un punto sin coordenadas se saltea', () async {
      final servicio = ServicioFalso()
        ..puntosCrudos = [
          punto('bueno1'),
          {'tipo': 'obra', 'titulo': 'roto', 'detalle': 'x'},
          punto('bueno2'),
        ];
      final repositorio = ReporteRepositoryRemoto(servicio);

      final puntos = await repositorio.obtenerPuntos();

      expect(puntos.map((p) => p.titulo), ['bueno1', 'bueno2']);
    });
  });
}
