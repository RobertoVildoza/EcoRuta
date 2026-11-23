import 'package:ecoruta/data/repositories/reporte_repository_remoto.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/mapa/view_models/mapa_viewmodel.dart';
import 'package:ecoruta/ui/mapa/widgets/mapa_real.dart';
import 'package:ecoruta/ui/mapa/widgets/mapa_screen.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Las primeras pruebas de widget de la pantalla del mapa.
//
// Van contra el repositorio real con un servicio falso, y no contra
// `RepositorioFalso`: lo que interesa es qué pasa cuando el servidor
// contesta con una lista vacía, que ningún doble devolvía nunca.

const String _textoVacio = 'No hay cortes, obras ni reportes informados';

Future<MapaViewModel> _armar(
  WidgetTester tester, {
  List<Map<String, dynamic>>? puntosCrudos,
}) async {
  final servicio = ServicioFalso()..puntosCrudos = puntosCrudos;
  final repositorio = ReporteRepositoryRemoto(
    servicio,
    conectividad: ConectividadFalsa(),
  );
  final bus = BusDeEventos();
  addTearDown(bus.cerrar);
  final mapa = MapaViewModel(repositorio: repositorio, bus: bus);
  final reportes = ReportesViewModel(repositorio: repositorio);
  addTearDown(reportes.dispose);
  await mapa.cargar();

  await tester.pumpWidget(
    MaterialApp(
      home: MapaScreen(
        viewModel: mapa,
        reportesViewModel: reportes,
        onReporteCargado: () {},
        onActualizar: () async {},
        preferencias: preferenciasEnMemoria(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
        bus: bus,
      ),
    ),
  );
  return mapa;
}

/// El ViewModel del mapa tiene un reloj periódico: hay que descartarlo
/// antes de que termine la prueba, no en un `addTearDown`, que corre
/// después de la verificación de timers pendientes.
Future<void> _cerrar(WidgetTester tester, MapaViewModel mapa) async {
  await tester.pumpWidget(const SizedBox());
  mapa.dispose();
}

void main() {
  testWidgets('con el servidor devolviendo una lista vacía, el mapa dice que '
      'no hay nada informado', (tester) async {
    final mapa = await _armar(tester, puntosCrudos: const []);

    expect(find.text(_textoVacio), findsOneWidget);
    expect(find.byType(MapaReal), findsNothing);
    await _cerrar(tester, mapa);
  });

  testWidgets('con puntos se dibuja el mapa y no el aviso de vacío', (
    tester,
  ) async {
    final mapa = await _armar(tester);

    expect(find.byType(MapaReal), findsOneWidget);
    expect(find.text(_textoVacio), findsNothing);
    await _cerrar(tester, mapa);
  });

  testWidgets('un filtro que no devuelve nada no es un mapa vacío', (
    tester,
  ) async {
    // El único punto es vigente; "Programados" no muestra ninguno.
    final mapa = await _armar(
      tester,
      puntosCrudos: const [
        {
          'tipo': 'corte',
          'titulo': 'Un corte',
          'detalle': 'hoy',
          'latitud': -32.89,
          'longitud': -68.845,
        },
      ],
    );

    mapa.cambiarFiltro(FiltroMapa.programados);
    await tester.pump();

    expect(mapa.puntosVisibles, isEmpty);
    expect(find.text(_textoVacio), findsNothing);
    expect(find.byType(MapaReal), findsOneWidget);
    await _cerrar(tester, mapa);
  });
}
