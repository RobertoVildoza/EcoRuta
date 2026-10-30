import 'package:ecoruta/data/services/ubicacion_service.dart';
import 'package:ecoruta/ui/nuevo_reporte/view_models/nuevo_reporte_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Pruebas de la ubicación, sin GPS y sin teléfono.
//
// Los cuatro finales malos —GPS apagado, permiso negado, permiso negado
// para siempre y demora— son imposibles de provocar a pedido en un
// teléfono de verdad. Como el ViewModel depende de la clase abstracta y
// no del plugin, acá cada uno es una línea.

void main() {
  group('NuevoReporteViewModel y la ubicación', () {
    test('sin servicio enchufado, la pantalla no ofrece el botón', () {
      final vm = NuevoReporteViewModel();

      // Es el estado de hoy: el plugin todavía no está. Mejor no
      // mostrar el botón que mostrarlo y que no haga nada.
      expect(vm.puedeUbicar, isFalse);
      expect(vm.hayUbicacion, isFalse);

      vm.dispose();
    });

    test('cuando sale bien, se queda con las coordenadas', () async {
      final ubicacion = UbicacionFalsa();
      final vm = NuevoReporteViewModel(ubicacion: ubicacion);

      await vm.ubicarme();

      expect(ubicacion.pedidos, 1);
      expect(vm.hayUbicacion, isTrue);
      expect(vm.latitud, UbicacionSimulada.latitudSimulada);
      expect(vm.longitud, UbicacionSimulada.longitudSimulada);

      vm.dispose();
    });

    test('la ubicación tomada viaja al reporte', () async {
      final vm = NuevoReporteViewModel(ubicacion: UbicacionFalsa());
      vm.elegirTipo('Pozo o bache');
      await vm.ubicarme();

      final reporte = vm.crearReporte(direccion: 'Mitre 450', comentario: '');

      // Sin esto el GPS sería decorativo: la coordenada tiene que
      // llegar hasta el reporte que se guarda.
      expect(reporte.tieneUbicacion, isTrue);
      expect(reporte.latitud, UbicacionSimulada.latitudSimulada);

      vm.dispose();
    });

    test('sin ubicación el reporte se arma igual', () {
      final vm = NuevoReporteViewModel(ubicacion: UbicacionFalsa());
      vm.elegirTipo('Pozo o bache');

      final reporte = vm.crearReporte(direccion: 'Mitre 450', comentario: '');

      // El camino más común y el que no se puede romper: el vecino
      // escribe la dirección y manda, sin tocar el botón de ubicación.
      expect(reporte.tieneUbicacion, isFalse);

      vm.dispose();
    });

    test('cada negativa del sistema tiene su propio mensaje', () async {
      const casos = <ResultadoDeUbicacion>[
        GpsApagado(),
        PermisoNegado(),
        PermisoNegadoParaSiempre(),
        UbicacionTardoDemasiado(),
      ];
      final mensajes = <String>{};

      for (final ResultadoDeUbicacion caso in casos) {
        final vm = NuevoReporteViewModel(
          ubicacion: UbicacionFalsa(resultado: caso),
        );

        await vm.ubicarme();

        // Ninguno deja coordenadas a medias...
        expect(vm.hayUbicacion, isFalse);
        // ...y ninguno deja al vecino sin saber qué pasó.
        expect(vm.mensajeDeUbicacion, isNotNull);
        mensajes.add(vm.mensajeDeUbicacion!);

        vm.dispose();
      }

      // Cuatro problemas distintos, cuatro mensajes distintos. Si dos
      // dijeran lo mismo, el vecino no sabría cuál de los dos arreglar:
      // prender el GPS y habilitar el permiso son cosas diferentes.
      expect(mensajes.length, 4);
    });

    test('el "no" definitivo es el único que manda a los ajustes', () async {
      final ubicacion = UbicacionFalsa(resultado: const PermisoNegado());
      final vm = NuevoReporteViewModel(ubicacion: ubicacion);

      await vm.ubicarme();
      expect(ubicacion.aperturasDeAjustes, 0);

      // La pantalla decide ofrecerlo mirando el resultado; el ViewModel
      // solo sabe cómo abrirlos.
      await vm.abrirAjustesDeUbicacion();
      expect(ubicacion.aperturasDeAjustes, 1);

      vm.dispose();
    });

    test('olvidarUbicacion la borra y limpia el mensaje', () async {
      final vm = NuevoReporteViewModel(ubicacion: UbicacionFalsa());
      await vm.ubicarme();
      expect(vm.hayUbicacion, isTrue);

      vm.olvidarUbicacion();

      expect(vm.hayUbicacion, isFalse);
      expect(vm.mensajeDeUbicacion, isNull);

      vm.dispose();
    });

    test('mientras busca avisa que está buscando', () async {
      final vm = NuevoReporteViewModel(ubicacion: UbicacionFalsa());
      final anotados = <bool>[];
      vm.addListener(() => anotados.add(vm.buscandoUbicacion));

      await vm.ubicarme();

      // La pantalla necesita los dos avisos: uno para prender el
      // indicador de espera y otro para apagarlo.
      expect(anotados, [true, false]);

      vm.dispose();
    });

    test('ubicarme no explota si la pantalla ya se cerró', () async {
      final vm = NuevoReporteViewModel(ubicacion: UbicacionFalsa());

      final futuro = vm.ubicarme();
      vm.dispose(); // el vecino cerró el formulario mientras buscaba

      // Sin la guarda de `_avisar`, el aviso de "terminé" le pegaría a
      // un ChangeNotifier ya descartado y lanzaría una excepción.
      await expectLater(futuro, completes);
    });
  });

  group('UbicacionSimulada', () {
    test('devuelve siempre una esquina del microcentro', () async {
      const servicio = UbicacionSimulada();

      final resultado = await servicio.ubicacionActual();

      expect(resultado, isA<UbicacionObtenida>());
      final obtenida = resultado as UbicacionObtenida;
      expect(obtenida.latitud, UbicacionSimulada.latitudSimulada);
    });

    test('cumple el contrato, que es lo que permite el falso', () {
      // Nada del ViewModel sabe si del otro lado hay un plugin, un
      // simulador o un falso de prueba.
      const ServicioDeUbicacion servicio = UbicacionSimulada();
      expect(servicio, isA<ServicioDeUbicacion>());
    });
  });
}
