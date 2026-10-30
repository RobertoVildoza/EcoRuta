import 'package:ecoruta/data/services/conectividad_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/conectividad/view_models/conectividad_viewmodel.dart';
import 'package:ecoruta/ui/mapa/view_models/mapa_viewmodel.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  group('BusDeEventos', () {
    test('dos oyentes reciben el mismo evento', () async {
      final bus = BusDeEventos();
      final recibidosA = <EventoDeApp>[];
      final recibidosB = <EventoDeApp>[];

      // Con un StreamController común esto fallaría: admite un solo
      // oyente y el segundo listen tira un StateError. Por eso el bus
      // usa StreamController.broadcast().
      final a = bus.eventos.listen(recibidosA.add);
      final b = bus.eventos.listen(recibidosB.add);

      bus.publicar(ReporteCreado(reporteDePrueba()));
      await Future<void>.delayed(Duration.zero);

      expect(recibidosA.length, 1);
      expect(recibidosB.length, 1);

      await a.cancel();
      await b.cancel();
      await bus.cerrar();
    });

    test('de<T>() deja pasar solo los eventos de ese tipo', () async {
      final bus = BusDeEventos();
      final creados = <ReporteCreado>[];

      final suscripcion = bus.de<ReporteCreado>().listen(creados.add);

      bus.publicar(ReporteCreado(reporteDePrueba(id: 'a')));
      bus.publicar(ReporteCambioDeEstado(reporteDePrueba(id: 'b')));
      await Future<void>.delayed(Duration.zero);

      expect(creados.length, 1);
      expect(creados.first.reporte.id, 'a');

      await suscripcion.cancel();
      await bus.cerrar();
    });

    test('un reporte nuevo aparece en el mapa', () async {
      // El mapa y "Mis reportes" no se conocen: el bus es lo que permite
      // que uno reaccione a lo que hizo el otro.
      final bus = BusDeEventos();
      final repositorio = RepositorioFalso();

      final mapa = MapaViewModel(repositorio: repositorio, bus: bus);
      await mapa.cargar();
      final antes = mapa.puntosVisibles.length;

      final reportes = ReportesViewModel(
        repositorio: repositorio,
        bus: bus,
        demoraDeEnvio: Duration.zero,
      );
      await reportes.cargar();
      await reportes.agregar(reporteDePrueba(id: 'nuevo'));
      await Future<void>.delayed(Duration.zero);

      expect(mapa.puntosVisibles.length, antes + 1);

      mapa.dispose();
      reportes.dispose();
      await bus.cerrar();
    });

    test('el mapa deja de escuchar cuando se descarta', () async {
      final bus = BusDeEventos();
      final mapa = MapaViewModel(repositorio: RepositorioFalso(), bus: bus);
      await mapa.cargar();
      final antes = mapa.puntosVisibles.length;

      mapa.dispose();

      bus.publicar(ReporteCreado(reporteDePrueba(id: 'tarde')));
      await Future<void>.delayed(Duration.zero);

      // Si la suscripción no se cancelara en dispose, el ViewModel
      // seguiría recibiendo eventos después de muerto.
      expect(mapa.puntosVisibles.length, antes);

      await bus.cerrar();
    });
  });

  group('ConectividadViewModel', () {
    test('pregunta el estado actual al arrancar', () async {
      // Si solo escucháramos el Stream, el vecino que abre la app ya en
      // modo avión no vería la franja hasta el primer cambio de red.
      final servicio = ConectividadFalsa(redInicial: false);
      final vm = ConectividadViewModel(servicio: servicio);

      await vm.cargar();

      expect(vm.hayRed, isFalse);
      expect(vm.mostrarFranja, isTrue);

      vm.dispose();
      await servicio.cerrar();
    });

    test('se entera de los cortes mientras la app está abierta', () async {
      final servicio = ConectividadFalsa();
      final vm = ConectividadViewModel(servicio: servicio);
      await vm.cargar();
      expect(vm.mostrarFranja, isFalse);

      servicio.cambiar(false);
      await Future<void>.delayed(Duration.zero);

      expect(vm.mostrarFranja, isTrue);

      vm.dispose();
      await servicio.cerrar();
    });

    test('dispose cancela la suscripción', () async {
      final servicio = ConectividadFalsa();
      final vm = ConectividadViewModel(servicio: servicio);

      expect(servicio.tieneOyentes, isTrue);

      vm.dispose();

      // Sin esto, cada vez que se abre y se cierra la pantalla queda un
      // oyente más colgado: con diez visitas, diez oyentes.
      expect(servicio.tieneOyentes, isFalse);

      await servicio.cerrar();
    });
  });

  group('ServicioDeConectividad', () {
    test('la clase abstracta es lo que permite el falso', () {
      // Nada del ViewModel sabe que del otro lado hay un plugin.
      final ServicioDeConectividad servicio = ConectividadFalsa();
      expect(servicio, isA<ServicioDeConectividad>());
    });
  });
}
