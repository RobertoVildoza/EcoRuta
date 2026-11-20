import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/push_service.dart';
import 'package:ecoruta/domain/eventos.dart';
import 'package:ecoruta/domain/models/mensaje_de_push.dart';
import 'package:ecoruta/domain/politica_de_avisos.dart';
import 'package:ecoruta/ui/detalle/widgets/detalle_screen.dart';
import 'package:ecoruta/ui/principal/widgets/principal_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Etapa 3 del push: reconciliar al arrancar, mostrar el mensaje con la app
// abierta y enrutar el toque (con la app en segundo plano y cerrada).

void main() {
  group('reconciliarPush', () {
    test('con los avisos activados suscribe al arrancar: el que los tenía '
        'activados de antes del push', () async {
      final Preferencias preferencias = preferenciasEnMemoria();
      await preferencias.guardarAvisos(true);
      final push = PushSimulado();

      await reconciliarPush(preferencias, push);

      expect(push.suscritos, {topicDeReportes});
    });

    test('con los avisos apagados desuscribe al arrancar', () async {
      final push = PushSimulado();
      await push.suscribirse(topicDeReportes);

      await reconciliarPush(preferenciasEnMemoria(), push);

      expect(push.suscritos, isEmpty);
    });

    test('si el push falla no lanza: el arranque no se cae', () async {
      final Preferencias preferencias = preferenciasEnMemoria();
      await preferencias.guardarAvisos(true);

      await reconciliarPush(preferencias, PushQueFalla());
    });
  });

  group('PoliticaDeAvisos con push', () {
    const politica = PoliticaDeAvisos();

    test('el payload de un push con reporte es el de los avisos locales', () {
      const mensaje = MensajeDePush(idDeReporte: 'abc');

      final String? payload = politica.payloadDePush(mensaje);

      expect(payload, 'reporte:abc');
      expect(politica.idDePayload(payload!), 'abc');
    });

    test('un push sin reporte no tiene payload', () {
      expect(politica.payloadDePush(const MensajeDePush()), isNull);
      expect(
        politica.payloadDePush(const MensajeDePush(idDeReporte: '')),
        isNull,
      );
    });
  });

  group('push en la pantalla principal', () {
    late NotificacionesFalsas notificaciones;

    Future<void> armar(WidgetTester tester, PushSimulado push) async {
      notificaciones = NotificacionesFalsas();
      final bus = BusDeEventos();
      addTearDown(bus.cerrar);
      addTearDown(notificaciones.cerrar);

      await tester.pumpWidget(
        MaterialApp(
          home: PrincipalScreen(
            repositorio: RepositorioFalso(
              reportes: [reporteDePrueba(id: 'b', numero: '2222')],
            ),
            notificaciones: notificaciones,
            push: push,
            tareas: TareasFalsas(),
            conectividad: ConectividadFalsa(),
            camara: CamaraFalsa(),
            geocodificacion: GeocodificacionFalsa(),
            ubicacion: UbicacionFalsa(),
            bus: bus,
            preferencias: preferenciasEnMemoria(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('un mensaje con la app abierta se muestra con el servicio de '
        'notificaciones', (tester) async {
      final push = PushSimulado();
      await armar(tester, push);

      push.simularRecibido(
        const MensajeDePush(
          titulo: 'Resolvieron tu reporte',
          cuerpo: 'Listo',
          idDeReporte: 'b',
        ),
      );
      await tester.pump();

      expect(notificaciones.mostrados, hasLength(1));
      expect(notificaciones.mostrados.single.titulo, 'Resolvieron tu reporte');
      expect(notificaciones.mostrados.single.payload, 'reporte:b');
    });

    testWidgets('un mensaje con la app abierta pero sin reporte se muestra sin '
        'payload', (tester) async {
      final push = PushSimulado();
      await armar(tester, push);

      push.simularRecibido(
        const MensajeDePush(titulo: 'Corte programado', cuerpo: 'Mañana'),
      );
      await tester.pump();

      expect(notificaciones.mostrados, hasLength(1));
      expect(notificaciones.mostrados.single.payload, isNull);
    });

    testWidgets('tocar un push con reporte, con la app en segundo plano, abre '
        'ese reporte', (tester) async {
      final push = PushSimulado();
      await armar(tester, push);

      push.simularAbierto(const MensajeDePush(idDeReporte: 'b'));
      await tester.pumpAndSettle();

      expect(find.byType(DetalleScreen), findsOneWidget);
      expect(find.text('Reporte N.° 2222'), findsOneWidget);
    });

    testWidgets('tocar un push sin reporte solo deja la app abierta', (
      tester,
    ) async {
      final push = PushSimulado();
      await armar(tester, push);

      push.simularAbierto(const MensajeDePush(titulo: 'Corte programado'));
      await tester.pumpAndSettle();

      expect(find.byType(DetalleScreen), findsNothing);
      // Sin id no se busca ningún reporte, ni siquiera para decir que no
      // está.
      expect(find.text('No encontramos ese reporte.'), findsNothing);
      expect(find.byType(PrincipalScreen), findsOneWidget);
    });

    testWidgets('el push que abrió la app cerrada abre su reporte al '
        'arrancar', (tester) async {
      final push = PushSimulado(
        alArrancar: const MensajeDePush(idDeReporte: 'b'),
      );

      await armar(tester, push);

      expect(find.byType(DetalleScreen), findsOneWidget);
      expect(find.text('Reporte N.° 2222'), findsOneWidget);
    });
  });
}
