import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/camara_service.dart';
import 'package:ecoruta/data/services/push_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/ui/ajustes/view_models/ajustes_viewmodel.dart';
import 'package:ecoruta/ui/nuevo_reporte/view_models/nuevo_reporte_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

// Lo que el vecino autoriza: cámara y ubicación apagadas hasta que lo
// decida, y un ViewModel que no las usa mientras estén apagadas.
//
// La pregunta ("¿Permitir que EcoRuta use la cámara?") es de la pantalla y
// no se prueba acá: el ViewModel solo expone si está habilitada.

void main() {
  group('Preferencias', () {
    test('la cámara arranca apagada', () async {
      expect(await preferenciasEnMemoria().camaraActivada(), isFalse);
    });

    test('la ubicación arranca apagada', () async {
      expect(await preferenciasEnMemoria().ubicacionActivada(), isFalse);
    });

    test('lo que se guarda de la cámara y la ubicación se lee igual', () async {
      final preferencias = preferenciasEnMemoria();

      // Se guarda `true` porque el valor por defecto es `false`: si la
      // escritura no hiciera nada, esta prueba fallaría.
      await preferencias.guardarCamara(true);
      await preferencias.guardarUbicacion(true);

      expect(await preferencias.camaraActivada(), isTrue);
      expect(await preferencias.ubicacionActivada(), isTrue);
    });

    test('restablecer la app apaga la cámara y la ubicación', () async {
      final preferencias = preferenciasEnMemoria();
      await preferencias.guardarCamara(true);
      await preferencias.guardarUbicacion(true);

      await preferencias.borrarTodo();

      // Falla si las claves no están en `clavesPropias`.
      expect(await preferencias.camaraActivada(), isFalse);
      expect(await preferencias.ubicacionActivada(), isFalse);
    });

    test('restablecer la app no toca las claves de otros paquetes', () async {
      final preferencias = preferenciasEnMemoria({'otro_paquete': true});
      await preferencias.guardarCamara(true);

      await preferencias.borrarTodo();

      expect(await SharedPreferencesAsync().getBool('otro_paquete'), isTrue);
    });
  });

  group('NuevoReporteViewModel con la cámara', () {
    test('apagada, no saca la foto ni abre la cámara', () async {
      final camara = CamaraFalsa();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: camara,
        geocodificacion: GeocodificacionFalsa(),
      );

      final resultado = await vm.sacarFoto();

      expect(resultado, isNull);
      expect(camara.pedidos, 0);
      expect(vm.hayFoto, isFalse);

      vm.dispose();
    });

    test('habilitada, saca la foto y la guarda', () async {
      final camara = CamaraFalsa();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: camara,
        geocodificacion: GeocodificacionFalsa(),
      );

      await vm.habilitarCamara();
      await vm.sacarFoto();

      expect(camara.pedidos, 1);
      expect(vm.hayFoto, isTrue);

      vm.dispose();
    });

    test('si falla, deja el mensaje y la foto anterior se queda', () async {
      final camara = CamaraFalsa();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: camara,
        geocodificacion: GeocodificacionFalsa(),
      );
      await vm.habilitarCamara();
      await vm.sacarFoto();
      final anterior = vm.foto;

      camara.resultado = const NoSePudoSacarFoto(detalle: 'se cayó');
      await vm.sacarFoto();

      expect(vm.mensajeDeFoto, isNotNull);
      expect(vm.foto, same(anterior));

      vm.dispose();
    });

    test('una foto posterior que sale bien limpia el error viejo', () async {
      final camara = CamaraFalsa(resultado: const NoSePudoSacarFoto());
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: camara,
        geocodificacion: GeocodificacionFalsa(),
      );
      await vm.habilitarCamara();
      await vm.sacarFoto();
      expect(vm.mensajeDeFoto, isNotNull);

      camara.resultado = CamaraFalsa().resultado;
      await vm.sacarFoto();

      expect(vm.mensajeDeFoto, isNull);
      expect(vm.hayFoto, isTrue);

      vm.dispose();
    });

    test('si el vecino cancela, no pasa nada', () async {
      final camara = CamaraFalsa(resultado: const SinFoto());
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: camara,
        geocodificacion: GeocodificacionFalsa(),
      );
      await vm.habilitarCamara();

      await vm.sacarFoto();

      expect(vm.hayFoto, isFalse);
      expect(vm.mensajeDeFoto, isNull);

      vm.dispose();
    });

    test('habilitarla queda guardado para la próxima vez', () async {
      final preferencias = preferenciasEnMemoria();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
        preferencias: preferencias,
      );

      await vm.habilitarCamara();

      expect(await preferencias.camaraActivada(), isTrue);

      vm.dispose();
    });

    test('al abrir el formulario lee lo que había autorizado', () async {
      final preferencias = preferenciasEnMemoria({
        Preferencias.claveCamara: true,
      });
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
        preferencias: preferencias,
      );
      expect(vm.camaraActivada, isFalse);

      await vm.cargarAutorizaciones();

      expect(vm.camaraActivada, isTrue);
      expect(vm.ubicacionActivada, isFalse);

      vm.dispose();
    });
  });

  group('NuevoReporteViewModel con la ubicación', () {
    test('apagada, no pide la ubicación', () async {
      final ubicacion = UbicacionFalsa();
      final vm = NuevoReporteViewModel(
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
        ubicacion: ubicacion,
      );

      final resultado = await vm.ubicarme();

      expect(resultado, isNull);
      expect(ubicacion.pedidos, 0);
      expect(vm.hayUbicacion, isFalse);
      expect(vm.buscandoUbicacion, isFalse);

      vm.dispose();
    });

    test('habilitarla queda guardado para la próxima vez', () async {
      final preferencias = preferenciasEnMemoria();
      final vm = NuevoReporteViewModel(
        ubicacion: UbicacionFalsa(),
        camara: CamaraFalsa(),
        geocodificacion: GeocodificacionFalsa(),
        preferencias: preferencias,
      );

      await vm.habilitarUbicacion();

      expect(await preferencias.ubicacionActivada(), isTrue);

      vm.dispose();
    });
  });

  group('AjustesViewModel', () {
    AjustesViewModel armar(Preferencias preferencias) => AjustesViewModel(
      preferencias: preferencias,
      notificaciones: NotificacionesFalsas(),
      push: PushSimulado(),
      tareas: TareasFalsas(),
    );

    test('encender la cámara en Ajustes la guarda', () async {
      final preferencias = preferenciasEnMemoria();
      final vm = armar(preferencias);

      await vm.cambiarCamara(true);

      expect(vm.camaraActivada, isTrue);
      expect(await preferencias.camaraActivada(), isTrue);

      vm.dispose();
    });

    test('apagar la ubicación en Ajustes la guarda', () async {
      final preferencias = preferenciasEnMemoria({
        Preferencias.claveUbicacion: true,
      });
      final vm = armar(preferencias);
      await vm.cargar();
      expect(vm.ubicacionActivada, isTrue);

      await vm.cambiarUbicacion(false);

      expect(vm.ubicacionActivada, isFalse);
      expect(await preferencias.ubicacionActivada(), isFalse);

      vm.dispose();
    });
  });

  // Ajustes vive en un IndexedStack y lee las preferencias una sola vez:
  // lo que el vecino autoriza en el formulario le llega por el bus.
  group('Ajustes se entera de lo que se autoriza en el formulario', () {
    test(
      'habilitar la cámara en el formulario enciende el interruptor',
      () async {
        final bus = BusDeEventos();
        final preferencias = preferenciasEnMemoria();
        final ajustes = AjustesViewModel(
          preferencias: preferencias,
          notificaciones: NotificacionesFalsas(),
          push: PushSimulado(),
          tareas: TareasFalsas(),
          bus: bus,
        );
        await ajustes.cargar();
        expect(ajustes.camaraActivada, isFalse);
        final formulario = NuevoReporteViewModel(
          ubicacion: UbicacionFalsa(),
          camara: CamaraFalsa(),
          geocodificacion: GeocodificacionFalsa(),
          preferencias: preferencias,
          bus: bus,
        );

        await formulario.habilitarCamara();
        await pumpEventQueue();

        expect(ajustes.camaraActivada, isTrue);
        expect(ajustes.ubicacionActivada, isFalse);

        formulario.dispose();
        ajustes.dispose();
        await bus.cerrar();
      },
    );

    test(
      'habilitar la ubicación en el formulario enciende el interruptor',
      () async {
        final bus = BusDeEventos();
        final preferencias = preferenciasEnMemoria();
        final ajustes = AjustesViewModel(
          preferencias: preferencias,
          notificaciones: NotificacionesFalsas(),
          push: PushSimulado(),
          tareas: TareasFalsas(),
          bus: bus,
        );
        await ajustes.cargar();
        final formulario = NuevoReporteViewModel(
          ubicacion: UbicacionFalsa(),
          camara: CamaraFalsa(),
          geocodificacion: GeocodificacionFalsa(),
          preferencias: preferencias,
          bus: bus,
        );

        await formulario.habilitarUbicacion();
        await pumpEventQueue();

        expect(ajustes.ubicacionActivada, isTrue);
        expect(ajustes.camaraActivada, isFalse);

        formulario.dispose();
        ajustes.dispose();
        await bus.cerrar();
      },
    );

    test(
      'Ajustes avisa a sus oyentes cuando el cambio viene del bus',
      () async {
        final bus = BusDeEventos();
        final ajustes = AjustesViewModel(
          preferencias: preferenciasEnMemoria(),
          notificaciones: NotificacionesFalsas(),
          push: PushSimulado(),
          tareas: TareasFalsas(),
          bus: bus,
        );
        var avisos = 0;
        ajustes.addListener(() => avisos++);

        bus.publicar(
          const PrivacidadCambio(FuncionDePrivacidad.camara, activada: true),
        );
        await pumpEventQueue();

        expect(avisos, 1);

        ajustes.dispose();
        await bus.cerrar();
      },
    );

    test('un evento con el valor que ya tiene no avisa a nadie', () async {
      final bus = BusDeEventos();
      final ajustes = AjustesViewModel(
        preferencias: preferenciasEnMemoria(),
        notificaciones: NotificacionesFalsas(),
        push: PushSimulado(),
        tareas: TareasFalsas(),
        bus: bus,
      );
      // Las dos funciones ya están apagadas: llega "apagada" y no cambia.
      var avisos = 0;
      ajustes.addListener(() => avisos++);

      bus.publicar(
        const PrivacidadCambio(FuncionDePrivacidad.camara, activada: false),
      );
      bus.publicar(
        const PrivacidadCambio(FuncionDePrivacidad.ubicacion, activada: false),
      );
      await pumpEventQueue();

      expect(avisos, 0);

      ajustes.dispose();
      await bus.cerrar();
    });
  });
}
