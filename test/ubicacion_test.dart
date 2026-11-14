import 'package:ecoruta/data/services/camara_service.dart';
import 'package:ecoruta/data/services/ubicacion_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/core/mendoza.dart';
import 'package:ecoruta/ui/mapa/view_models/mapa_viewmodel.dart';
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
    // Desde que el valor por defecto es UbicacionConGeolocator, ninguna
    // prueba puede construir el ViewModel sin pasarle un falso y después
    // llamar a `ubicarme`: en `flutter test` no hay teléfono del otro
    // lado y el plugin lanzaría MissingPluginException. Todas las de
    // acá abajo pasan el suyo.

    test('cuando sale bien, se queda con las coordenadas', () async {
      final ubicacion = UbicacionFalsa();
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: ubicacion,
      );

      await vm.habilitarUbicacion();
      await vm.ubicarme();

      expect(ubicacion.pedidos, 1);
      expect(vm.hayUbicacion, isTrue);
      expect(vm.latitud, UbicacionSimulada.latitudSimulada);
      expect(vm.longitud, UbicacionSimulada.longitudSimulada);

      vm.dispose();
    });

    test('la ubicación tomada viaja al reporte', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');
      await vm.habilitarUbicacion();
      await vm.ubicarme();

      final reporte = vm.crearReporte(direccion: 'Mitre 450', comentario: '');

      // Sin esto el GPS sería decorativo: la coordenada tiene que
      // llegar hasta el reporte que se guarda.
      expect(reporte.tieneUbicacion, isTrue);
      expect(reporte.latitud, UbicacionSimulada.latitudSimulada);

      vm.dispose();
    });

    test('tomar la ubicación alcanza para poder enviar', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');

      // Sin dirección y sin ubicación, el formulario no deja pasar.
      expect(vm.validar(''), isNotNull);

      await vm.habilitarUbicacion();
      await vm.ubicarme();

      // Con la ubicación tomada, sí: pedirle además que escriba la
      // dirección sería pedirle dos veces lo mismo.
      expect(vm.validar(''), isNull);

      vm.dispose();
    });

    test('la coordenada se escribe con seis decimales', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(
          resultado: const UbicacionObtenida(latitud: -32.89, longitud: -68.8),
        ),
      );

      expect(vm.ubicacionComoTexto, isNull);
      await vm.habilitarUbicacion();
      await vm.ubicarme();

      expect(vm.ubicacionComoTexto, '-32.890000, -68.800000');

      vm.dispose();
    });

    test('sin dirección escrita, la coordenada queda de dirección', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');
      await vm.habilitarUbicacion();
      await vm.ubicarme();

      final reporte = vm.crearReporte(direccion: '', comentario: '');

      // El reporte nunca sale sin un dónde: si no hay calle escrita, va
      // la coordenada, que para la cuadrilla hasta es más exacta.
      expect(reporte.direccion, vm.ubicacionComoTexto);

      vm.dispose();
    });

    test('lo que escribió el vecino le gana a la coordenada', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');
      await vm.habilitarUbicacion();
      await vm.ubicarme();

      final reporte = vm.crearReporte(
        direccion: 'Mitre 450, frente a la plaza',
        comentario: '',
      );

      // La referencia que da una persona vale más que los números, y
      // la coordenada igual viaja aparte en el reporte.
      expect(reporte.direccion, 'Mitre 450, frente a la plaza');
      expect(reporte.tieneUbicacion, isTrue);

      vm.dispose();
    });

    test('sin ubicación el reporte se arma igual', () {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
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
        NoSePudoUbicar(),
      ];
      final mensajes = <String>{};

      for (final ResultadoDeUbicacion caso in casos) {
        final vm = NuevoReporteViewModel(
          camara: const CamaraSimulada(),
          geocodificacion: GeocodificacionFalsa(),
          ubicacion: UbicacionFalsa(resultado: caso),
        );

        await vm.habilitarUbicacion();
        await vm.ubicarme();

        // Ninguno deja coordenadas a medias...
        expect(vm.hayUbicacion, isFalse);
        // ...y ninguno deja al vecino sin saber qué pasó.
        expect(vm.mensajeDeUbicacion, isNotNull);
        mensajes.add(vm.mensajeDeUbicacion!);

        vm.dispose();
      }

      // Cinco problemas distintos, cinco mensajes distintos. Si dos
      // dijeran lo mismo, el vecino no sabría cuál de los dos arreglar:
      // prender el GPS y habilitar el permiso son cosas diferentes.
      expect(mensajes.length, 5);
    });

    test('solo el "no" definitivo ofrece los ajustes', () async {
      for (final ResultadoDeUbicacion caso in const [
        GpsApagado(),
        PermisoNegado(),
        UbicacionTardoDemasiado(),
        NoSePudoUbicar(),
      ]) {
        final vm = NuevoReporteViewModel(
          camara: const CamaraSimulada(),
          geocodificacion: GeocodificacionFalsa(),
          ubicacion: UbicacionFalsa(resultado: caso),
        );
        await vm.habilitarUbicacion();
        await vm.ubicarme();

        // En estos tres, volver a tocar el botón puede funcionar.
        // Mandarlo a los ajustes sería hacerlo dar una vuelta al pedo.
        expect(vm.necesitaAjustes, isFalse, reason: '$caso');
        vm.dispose();
      }

      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(resultado: const PermisoNegadoParaSiempre()),
      );
      await vm.habilitarUbicacion();
      await vm.ubicarme();

      // Acá sí: Android ya no vuelve a mostrar el cuadro, así que la
      // app no puede hacer nada más que señalarle dónde habilitarlo.
      expect(vm.necesitaAjustes, isTrue);

      vm.dispose();
    });

    test('abrirAjustesDeUbicacion se lo pide al servicio', () async {
      final ubicacion = UbicacionFalsa(
        resultado: const PermisoNegadoParaSiempre(),
      );
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: ubicacion,
      );

      await vm.habilitarUbicacion();
      await vm.ubicarme();
      expect(ubicacion.aperturasDeAjustes, 0);

      await vm.abrirAjustesDeUbicacion();
      expect(ubicacion.aperturasDeAjustes, 1);

      vm.dispose();
    });

    test('un intento nuevo limpia lo que dejó el anterior', () async {
      final ubicacion = UbicacionFalsa(
        resultado: const PermisoNegadoParaSiempre(),
      );
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: ubicacion,
      );
      await vm.habilitarUbicacion();
      await vm.ubicarme();
      expect(vm.necesitaAjustes, isTrue);

      // El vecino fue a los ajustes, lo habilitó y volvió.
      ubicacion.resultado = const UbicacionObtenida(
        latitud: -32.89,
        longitud: -68.84,
      );
      await vm.habilitarUbicacion();
      await vm.ubicarme();

      expect(vm.hayUbicacion, isTrue);
      expect(vm.necesitaAjustes, isFalse);

      vm.dispose();
    });

    test('olvidarUbicacion borra todo lo de la ubicación', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
      await vm.habilitarUbicacion();
      await vm.ubicarme();
      expect(vm.hayUbicacion, isTrue);

      vm.olvidarUbicacion();

      expect(vm.hayUbicacion, isFalse);
      expect(vm.mensajeDeUbicacion, isNull);
      expect(vm.necesitaAjustes, isFalse);

      vm.dispose();
    });

    test('mientras busca avisa que está buscando', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );
      await vm.habilitarUbicacion();
      final anotados = <bool>[];
      vm.addListener(() => anotados.add(vm.buscandoUbicacion));

      await vm.ubicarme();

      // La pantalla necesita los dos avisos: uno para prender el
      // indicador de espera y otro para apagarlo.
      expect(anotados, [true, false]);

      vm.dispose();
    });

    test('ubicarme no explota si la pantalla ya se cerró', () async {
      final vm = NuevoReporteViewModel(
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: UbicacionFalsa(),
      );

      await vm.habilitarUbicacion();
      final futuro = vm.ubicarme();
      vm.dispose(); // el vecino cerró el formulario mientras buscaba

      // Sin la guarda de `_avisar`, el aviso de "terminé" le pegaría a
      // un ChangeNotifier ya descartado y lanzaría una excepción.
      await expectLater(futuro, completes);
    });
  });

  group('El punto que aparece en el mapa', () {
    test('cae donde dice el reporte cuando trae ubicación', () async {
      final bus = BusDeEventos();
      final mapa = MapaViewModel(repositorio: RepositorioFalso(), bus: bus);
      await mapa.cargar();

      bus.publicar(
        ReporteCreado(reporteDePrueba(latitud: -32.9015, longitud: -68.8702)),
      );
      await Future<void>.delayed(Duration.zero);

      // Este es el pago de todo lo anterior: el vecino toca "usar mi
      // ubicación" y el pin aparece donde está parado, no en cualquier
      // lado.
      final agregado = mapa.puntosVisibles.last;
      expect(agregado.latitud, -32.9015);
      expect(agregado.longitud, -68.8702);

      mapa.dispose();
      await bus.cerrar();
    });

    test('sin ubicación cae cerca del centro', () async {
      final bus = BusDeEventos();
      final mapa = MapaViewModel(repositorio: RepositorioFalso(), bus: bus);
      await mapa.cargar();

      bus.publicar(ReporteCreado(reporteDePrueba()));
      await Future<void>.delayed(Duration.zero);

      // Es mentira, pero una dirección escrita a mano no se puede
      // convertir en coordenada sin geocodificación. Dejar el reporte
      // afuera del mapa sería peor que ponerlo cerca.
      final agregado = mapa.puntosVisibles.last;
      expect(agregado.latitud, closeTo(latitudCentroMendoza, 0.02));
      expect(agregado.longitud, closeTo(longitudCentroMendoza, 0.02));

      mapa.dispose();
      await bus.cerrar();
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
