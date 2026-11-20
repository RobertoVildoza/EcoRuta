import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/push_service.dart';
import 'package:ecoruta/ui/ajustes/view_models/ajustes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  AjustesViewModel armar({
    required ServicioDePush push,
    Preferencias? preferencias,
    NotificacionesFalsas? notificaciones,
  }) => AjustesViewModel(
    preferencias: preferencias ?? preferenciasEnMemoria(),
    notificaciones: notificaciones ?? NotificacionesFalsas(),
    push: push,
    tareas: TareasFalsas(),
  );

  test('activar los avisos suscribe al topic de reportes', () async {
    final push = PushSimulado();
    final ajustes = armar(push: push);

    await ajustes.cambiarAvisos(true);

    expect(push.suscritos, {topicDeReportes});
  });

  test('apagar los avisos desuscribe del topic de reportes', () async {
    final push = PushSimulado();
    final ajustes = armar(push: push);
    await ajustes.cambiarAvisos(true);
    // Si nunca se hubiera suscripto, el final vacío no probaría nada.
    expect(push.suscritos, {topicDeReportes});

    await ajustes.cambiarAvisos(false);

    expect(push.suscritos, isEmpty);
  });

  test('sin el permiso del sistema igual se suscribe: la llave es el '
      'interruptor', () async {
    final push = PushSimulado();
    final ajustes = armar(
      push: push,
      notificaciones: NotificacionesFalsas(concedePermiso: false),
    );

    await ajustes.cambiarAvisos(true);

    expect(ajustes.faltaElPermiso, isTrue);
    expect(push.suscritos, {topicDeReportes});
  });

  test(
    'si el push falla, el interruptor queda como lo dejó el vecino',
    () async {
      final preferencias = preferenciasEnMemoria();
      final ajustes = armar(push: PushQueFalla(), preferencias: preferencias);

      await ajustes.cambiarAvisos(true);

      expect(ajustes.avisosActivados, isTrue);
      expect(await preferencias.avisosActivados(), isTrue);
    },
  );

  test('borrar los datos locales desuscribe: la suscripción vive en el '
      'servidor y la preferencia se borra', () async {
    final push = PushSimulado();
    final ajustes = armar(push: push);
    await ajustes.cambiarAvisos(true);
    expect(push.suscritos, {topicDeReportes});

    await ajustes.borrarDatosLocales();

    expect(push.suscritos, isEmpty);
    expect(ajustes.avisosActivados, isFalse);
  });
}
