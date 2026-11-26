import 'package:ecoruta/data/services/camara_service.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/nuevo_reporte/view_models/nuevo_reporte_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El ViewModel no conoce widgets ni url_launcher: recibe un discador, las
// capacidades y las políticas por constructor, así que se prueba entero
// sin levantar una pantalla y sin tocar el teléfono.

void main() {
  group('validar', () {
    test('sin tipo elegido, pide el tipo', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );

      expect(vm.validar('Av. San Martín 1240'), isNotNull);
      expect(vm.hayTipoElegido, isFalse);
    });

    test('con tipo pero sin dirección ni ubicación, pide el dónde', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );
      vm.elegirTipo(tipoAccidente);

      // Solo que haya error, no el texto exacto: afirmar la redacción
      // hace que la prueba se rompa cada vez que se mejora el mensaje,
      // sin que la regla haya cambiado. El caso de "con la ubicación
      // tomada alcanza" está en ubicacion_test.dart.
      expect(vm.validar('   '), isNotNull);
    });

    test('con tipo y dirección, no hay error', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );
      vm.elegirTipo(tipoAccidente);

      expect(vm.validar('Mitre 100'), isNull);
    });
  });

  group('tipo elegido', () {
    test('elegirTipo avisa a quien escucha', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.elegirTipo(tipoAccidente);

      expect(avisos, 1);
      expect(vm.tipo, tipoAccidente);
    });

    test('esAccidente solo es cierto con el tipo del siniestro', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );

      vm.elegirTipo('Pozo o bache');
      expect(vm.esAccidente, isFalse);

      vm.elegirTipo(tipoAccidente);
      expect(vm.esAccidente, isTrue);
    });
  });

  group('llamada al 911', () {
    test('marca el número que dice la política', () async {
      final discador = LlamadaFalsa();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        llamadaService: discador,
      );

      final bool abrio = await vm.llamarAEmergencias();

      expect(abrio, isTrue);
      expect(discador.marcados, ['911']);
    });

    test('si cambia la política, cambia el número marcado', () async {
      final discador = LlamadaFalsa();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        llamadaService: discador,
        politicas: const PoliticasFalsas(),
      );

      await vm.llamarAEmergencias();

      expect(vm.numeroDeEmergencias, '112');
      expect(discador.marcados, ['112']);
    });

    test('si el sistema no abre el discador, devuelve false', () async {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        llamadaService: LlamadaFalsa(abre: false),
      );

      expect(await vm.llamarAEmergencias(), isFalse);
    });

    test('donde no se puede llamar, no se ofrece el botón', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
        capacidades: const CapacidadesFalsas(puedeLlamar: false),
      );

      expect(vm.puedeLlamar, isFalse);
    });
  });

  group('quitar la foto', () {
    test('queda sin foto y el reporte se puede enviar igual', () async {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');
      await vm.habilitarCamara();
      await vm.sacarFoto();
      // Sin esto la prueba pasaría aunque nunca hubiera habido foto.
      expect(vm.hayFoto, isTrue);
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.olvidarFoto();

      expect(avisos, 1);
      expect(vm.foto, isNull);
      expect(vm.hayFoto, isFalse);
      expect(vm.validar('Mitre 100'), isNull);
      expect(
        vm.crearReporte(direccion: 'Mitre 100', comentario: '').foto,
        isNull,
      );
    });
  });

  group('crearReporte', () {
    test('nace pendiente, sin número y sin zona', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');

      final Reporte nuevo = vm.crearReporte(
        direccion: '  Mitre 100  ',
        comentario: '  ocupa medio carril  ',
      );

      expect(nuevo.estado, EstadoReporte.pendiente);
      expect(nuevo.numero, sinNumero);
      expect(nuevo.zona, zonaSinDeterminar);
      expect(nuevo.categoria, 'Pozo o bache');
      expect(nuevo.fechaResolucion, isNull);
    });

    test('recorta los espacios de lo que escribió el vecino', () {
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: const CamaraSimulada(),
        geocodificacion: GeocodificacionFalsa(),
      );
      vm.elegirTipo('Pozo o bache');

      final Reporte nuevo = vm.crearReporte(
        direccion: '  Mitre 100  ',
        comentario: '  ocupa medio carril  ',
      );

      expect(nuevo.direccion, 'Mitre 100');
      expect(nuevo.descripcion, 'ocupa medio carril');
    });
  });
}
