import 'package:ecoruta/data/services/notificaciones_service.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/domain/politica_de_avisos.dart';
import 'package:ecoruta/ui/ajustes/view_models/ajustes_viewmodel.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Todo esto se prueba sin un teléfono porque el ViewModel depende de la
// clase abstracta ServicioDeNotificaciones y no del plugin: en lugar del
// servicio real le pasamos uno que, en vez de mostrar avisos, los anota
// en una lista.

void main() {
  group('PoliticaDeAvisos', () {
    const politica = PoliticaDeAvisos();

    test('avisa en derivado y en resuelto, y en nada más', () {
      expect(politica.debeAvisar(EstadoReporte.derivado), isTrue);
      expect(politica.debeAvisar(EstadoReporte.resuelto), isTrue);

      // "recibido" lo acaba de provocar el vecino y "en revisión" no le
      // cambia nada: interrumpirlo por eso es lo que hace que después
      // silencie la app.
      expect(politica.debeAvisar(EstadoReporte.pendiente), isFalse);
      expect(politica.debeAvisar(EstadoReporte.recibido), isFalse);
      expect(politica.debeAvisar(EstadoReporte.enRevision), isFalse);
    });

    test('el id del aviso es el número del municipio', () {
      expect(politica.idDeAviso(reporteDePrueba(numero: '1042')), 1042);
    });

    test('sin número todavía no hay nada que avisar', () {
      expect(politica.idDeAviso(reporteDePrueba(numero: sinNumero)), isNull);
    });

    test('el payload lleva el id, para abrir la pantalla correcta', () {
      expect(politica.payloadPara(reporteDePrueba(id: 'abc')), 'reporte:abc');
    });
  });

  group('ReportesViewModel y los avisos', () {
    test('avisa cuando el municipio deriva el reporte', () async {
      final avisos = NotificacionesFalsas();
      await avisos.pedirPermiso();
      final preferencias = preferenciasEnMemoria();
      // Explícito: los avisos arrancan apagados, así que para probar que
      // avisa hay que decir primero que el vecino los pidió.
      await preferencias.guardarAvisos(true);

      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(
          reportes: [],
          estadosASeguir: const [EstadoReporte.derivado],
        ),
        notificaciones: avisos,
        preferencias: preferencias,
        demoraDeEnvio: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(reporteDePrueba(id: 'a'));

      // La cola de envío y el seguimiento son asincrónicos: le damos al
      // bucle de eventos tiempo de atenderlos.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(avisos.mostrados.length, 1);
      expect(avisos.mostrados.first.id, 9999);
      expect(avisos.mostrados.first.payload, 'reporte:a');

      vm.dispose();
    });

    test('no avisa si el vecino apagó los avisos', () async {
      final avisos = NotificacionesFalsas();
      await avisos.pedirPermiso();
      final preferencias = preferenciasEnMemoria();
      await preferencias.guardarAvisos(false);

      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(
          reportes: [],
          estadosASeguir: const [EstadoReporte.resuelto],
        ),
        notificaciones: avisos,
        preferencias: preferencias,
        demoraDeEnvio: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(reporteDePrueba(id: 'a'));

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(avisos.mostrados, isEmpty);

      vm.dispose();
    });

    test('recién instalada no avisa hasta que el vecino lo pida', () async {
      // El mismo caso que el anterior pero sin que nadie haya tocado
      // nada: la preferencia nunca se guardó. Aunque el sistema nos haya
      // dado el permiso, el aviso no sale.
      final avisos = NotificacionesFalsas();
      await avisos.pedirPermiso();

      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(
          reportes: [],
          estadosASeguir: const [EstadoReporte.derivado],
        ),
        notificaciones: avisos,
        preferencias: preferenciasEnMemoria(),
        demoraDeEnvio: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(reporteDePrueba(id: 'a'));

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(avisos.mostrados, isEmpty);

      vm.dispose();
    });

    test('al cargar un reporte le encarga el envío al sistema', () async {
      final tareas = TareasFalsas();
      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(),
        tareas: tareas,
        demoraDeEnvio: Duration.zero,
      );
      await vm.cargar();
      await vm.agregar(reporteDePrueba(id: 'nuevo'));

      // Registrar la tarea no la ejecuta: se la encarga al sistema, que
      // la corre cuando haya red aunque la app esté cerrada.
      expect(tareas.encargos, 1);

      vm.dispose();
    });
  });

  group('AjustesViewModel', () {
    test('al activar los avisos pide el permiso', () async {
      final avisos = NotificacionesFalsas();
      final vm = AjustesViewModel(
        preferencias: preferenciasEnMemoria(),
        notificaciones: avisos,
        tareas: TareasFalsas(),
      );
      await vm.cargar();

      await vm.cambiarAvisos(true);

      // El permiso se pide acá, cuando el vecino acaba de leer para qué
      // sirve, y no al abrir la app.
      expect(avisos.pedidosDePermiso, 1);
      expect(vm.hayPermiso, isTrue);
      expect(vm.faltaElPermiso, isFalse);

      vm.dispose();
    });

    test('al apagarlos no pide nada', () async {
      final avisos = NotificacionesFalsas();
      final preferencias = preferenciasEnMemoria();
      // Arrancamos de encendido: si no, apagar no cambiaría nada y la
      // prueba pasaría sola.
      await preferencias.guardarAvisos(true);
      final vm = AjustesViewModel(
        preferencias: preferencias,
        notificaciones: avisos,
        tareas: TareasFalsas(),
      );
      await vm.cargar();

      await vm.cambiarAvisos(false);

      expect(avisos.pedidosDePermiso, 0);
      expect(vm.avisosActivados, isFalse);

      vm.dispose();
    });

    test('si el sistema niega el permiso, la app lo dice y sigue', () async {
      final vm = AjustesViewModel(
        preferencias: preferenciasEnMemoria(),
        notificaciones: NotificacionesFalsas(concedePermiso: false),
        tareas: TareasFalsas(),
      );
      await vm.cargar();

      await vm.cambiarAvisos(true);

      expect(vm.avisosActivados, isTrue);
      expect(vm.hayPermiso, isFalse);
      // La vista usa esto para explicar que los avisos están bloqueados
      // y que el estado igual se ve adentro de la app.
      expect(vm.faltaElPermiso, isTrue);

      vm.dispose();
    });

    test('la preferencia sobrevive a volver a abrir la app', () async {
      final preferencias = preferenciasEnMemoria();

      final primeraVez = AjustesViewModel(
        preferencias: preferencias,
        notificaciones: NotificacionesFalsas(),
        tareas: TareasFalsas(),
      );
      await primeraVez.cargar();
      await primeraVez.cambiarAvisos(true);
      primeraVez.dispose();

      final segundaVez = AjustesViewModel(
        preferencias: preferencias,
        notificaciones: NotificacionesFalsas(),
        tareas: TareasFalsas(),
      );
      await segundaVez.cargar();

      // El valor por defecto es `false`, así que un `true` acá solo
      // puede venir de lo que se guardó la primera vez.
      expect(segundaVez.avisosActivados, isTrue);

      segundaVez.dispose();
    });
  });

  group('NotificacionesSimuladas', () {
    test('el permiso sobrevive a "cerrar y abrir" la app', () async {
      final preferencias = preferenciasEnMemoria();

      final primeraVez = NotificacionesSimuladas(preferencias: preferencias);
      await primeraVez.pedirPermiso();

      // Una instancia nueva es como volver a abrir la app. El sistema
      // operativo recuerda lo que el vecino contestó, así que la
      // simulada tiene que recordarlo igual: si no, Ajustes muestra el
      // interruptor en verde con un cartel que dice que los avisos
      // están bloqueados, y no es cierto.
      final segundaVez = NotificacionesSimuladas(preferencias: preferencias);

      expect(await segundaVez.hayPermiso(), isTrue);
    });

    test('restablecer la app también borra el permiso', () async {
      final preferencias = preferenciasEnMemoria();
      final avisos = NotificacionesSimuladas(preferencias: preferencias);
      await avisos.pedirPermiso();

      await preferencias.borrarTodo();

      // Una app recién instalada no tiene ningún permiso dado.
      expect(await avisos.hayPermiso(), isFalse);
    });

    test('sin preferencias el permiso vive solo en memoria', () async {
      // Es el caso de las pruebas que no necesitan persistencia, y la
      // razón por la que la dependencia es opcional.
      final avisos = NotificacionesSimuladas();

      expect(await avisos.hayPermiso(), isFalse);
      await avisos.pedirPermiso();
      expect(await avisos.hayPermiso(), isTrue);
    });
  });
}
