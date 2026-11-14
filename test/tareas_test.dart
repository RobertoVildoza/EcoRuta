import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/data/services/tareas_service.dart';
import 'package:ecoruta/ui/ajustes/view_models/ajustes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fakes.dart';

// La tarea en segundo plano corre en OTRO isolate y deja una marca en
// preferencias; la app la lee después. Acá se prueba esa marca sin el
// plugin: lo que no se puede probar sin un teléfono es que el sistema
// la dispare con la app cerrada.

/// Un almacenamiento al que no se puede escribir.
base class _AlmacenRoto extends InMemorySharedPreferencesAsync {
  _AlmacenRoto() : super.empty();

  @override
  Future<bool> setInt(
    String key,
    int value,
    SharedPreferencesOptions options,
  ) async => throw StateError('disco lleno');
}

void main() {
  final cuando = DateTime(2026, 11, 14, 9, 30);

  test('nunca corrió: no hay marca', () async {
    final preferencias = preferenciasEnMemoria();

    expect(await preferencias.ultimaTarea(), isNull);
  });

  test('la tarea deja la hora en que corrió', () async {
    final preferencias = preferenciasEnMemoria();

    await dejarMarcaDeTarea(preferencias, RelojFijo(cuando));

    expect(await preferencias.ultimaTarea(), cuando);
  });

  test('restablecer la app borra la marca', () async {
    final preferencias = preferenciasEnMemoria();
    await dejarMarcaDeTarea(preferencias, RelojFijo(cuando));

    await preferencias.borrarTodo();

    expect(await preferencias.ultimaTarea(), isNull);
  });

  test('Ajustes lee la marca que dejó la tarea', () async {
    final preferencias = preferenciasEnMemoria();
    final vm = AjustesViewModel(
      preferencias: preferencias,
      notificaciones: NotificacionesFalsas(),
      tareas: TareasFalsas(),
    );
    addTearDown(vm.dispose);
    await vm.cargar();
    expect(vm.ultimaTarea, isNull);

    // La tarea corre con la app cerrada: al volver, se recarga.
    await dejarMarcaDeTarea(preferencias, RelojFijo(cuando));
    await vm.cargar();

    expect(vm.ultimaTarea, cuando);
  });

  test('la tarea devuelve true cuando la marca quedó guardada', () async {
    final preferencias = preferenciasEnMemoria();

    final salioBien = await ejecutarTareaDeFondo(
      preferencias,
      RelojFijo(cuando),
    );

    expect(salioBien, isTrue);
    expect(await preferencias.ultimaTarea(), cuando);
  });

  test('si la escritura falla devuelve false, para que se reintente', () async {
    SharedPreferencesAsyncPlatform.instance = _AlmacenRoto();
    final preferencias = Preferencias(SharedPreferencesAsync());

    final salioBien = await ejecutarTareaDeFondo(
      preferencias,
      RelojFijo(cuando),
    );

    expect(salioBien, isFalse);
  });
}
