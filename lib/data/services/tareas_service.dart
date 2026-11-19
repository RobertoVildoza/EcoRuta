import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../preferencias/preferencias.dart';
import 'reloj.dart';

// TAREAS EN SEGUNDO PLANO
//
// Cuando la app no está en pantalla, quien manda es el sistema
// operativo. Nuestra tarea no es dar una orden sino hacer un pedido:
// "cuando haya red, corré esto", y el sistema lo cumple cuando le
// conviene. En Android una tarea periódica no puede correr más seguido
// que cada 15 minutos, y en iOS el sistema decide según cuánto se usa la
// app: puede ser una vez por día.
//
// El caso de EcoRuta es el del capataz del apunte: el vecino carga un
// reporte en un lugar sin señal y hay que subirlo cuando vuelva la red,
// aunque haya cerrado la app. La forma correcta NO es escuchar la
// conectividad —eso solo sirve con la app abierta— sino registrar una
// tarea con la restricción "solo con red" y dejar que el sistema espere.

abstract class ServicioDeTareas {
  /// Le encarga al sistema que suba los reportes pendientes cuando haya
  /// red, aunque el vecino cierre la app.
  ///
  /// Registrar la tarea no la ejecuta: solo se la encarga al sistema.
  Future<void> registrarEnvioDePendientes();

  /// Da de baja lo que le hayamos encargado.
  Future<void> cancelarTodo();
}

/// Implementación simulada: deja escrito en la consola lo que se le
/// habría encargado al sistema.
///
/// Es la que usan las pruebas: cumple el mismo contrato que
/// [TareasConWorkmanager], que es la que arma la app en main.dart.
class TareasSimuladas implements ServicioDeTareas {
  /// Cuántas veces se encargó el envío, para poder mirarlo.
  int encargos = 0;

  @override
  Future<void> registrarEnvioDePendientes() async {
    encargos++;
    debugPrint(
      '[tareas] encargado al sistema: subir los reportes pendientes '
      'cuando haya red (tarea única, networkType: connected)',
    );
  }

  @override
  Future<void> cancelarTodo() async {
    debugPrint('[tareas] canceladas las tareas de la app');
  }
}

/// El nombre con que el sistema identifica a la tarea. Sin repetirse: el
/// `uniqueName` evita que haya dos iguales en la cola.
const String _nombreUnico = 'ecoruta.marca-en-segundo-plano';
const String _nombreDeTarea = 'marca-en-segundo-plano';

/// Lo que hace la tarea: dejar la hora en que corrió.
///
/// Escribe, VUELVE A LEER lo escrito y recién ahí lo anuncia en el log:
/// así la línea prueba que quedó guardado y no solo que se intentó. Si
/// lo leído no coincide, lanza.
///
/// La relectura NO es redundante: esta tarea corre sin nadie mirando, y
/// el log es lo único que dice si la escritura llegó al disco. Sacarla
/// deja un "corrió" que no prueba nada.
Future<void> dejarMarcaDeTarea(Preferencias preferencias, Reloj reloj) async {
  final DateTime ahora = reloj.ahora();
  await preferencias.guardarUltimaTarea(ahora);

  final DateTime? guardada = await preferencias.ultimaTarea();
  if (guardada?.millisecondsSinceEpoch != ahora.millisecondsSinceEpoch) {
    throw StateError(
      'la marca no quedó guardada: escribí $ahora, leí $guardada',
    );
  }
  debugPrint('[tareas] corrió en segundo plano y quedó guardado: $guardada');
}

/// Corre la tarea y dice si salió bien.
///
/// Devuelve `false` si algo falla, para que el sistema la reintente. Se
/// espera hasta el último paso antes de devolver: apenas el worker
/// responde, el sistema destruye el isolate, y una escritura que no
/// terminó se pierde.
Future<bool> ejecutarTareaDeFondo(
  Preferencias preferencias,
  Reloj reloj,
) async {
  try {
    await dejarMarcaDeTarea(preferencias, reloj);
    return true;
  } catch (error) {
    debugPrint('[tareas] falló, se reintenta: $error');
    return false;
  }
}

/// El punto de entrada de la tarea en segundo plano.
///
/// De NIVEL SUPERIOR y con `@pragma('vm:entry-point')`, las dos cosas:
/// el sistema la busca por nombre al arrancar la app sin pantalla, y sin
/// la anotación el compilador puede borrarla en release. Es el error que
/// anda en debug y falla en release.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((String tarea, Map<String, dynamic>? datos) {
    // Este isolate no comparte memoria con la app: no hay nada que
    // recibir por constructor, se arma todo de cero. Sirve porque
    // SharedPreferencesAsync no tiene caché.
    return ejecutarTareaDeFondo(
      Preferencias(SharedPreferencesAsync()),
      const RelojDelSistema(),
    );
  });
}

/// Implementación real, con `workmanager`. Solo Android.
///
/// Por ahora la tarea solo deja una marca con la hora en que corrió. Los
/// reportes pendientes ya existen (el vecino reporta sin señal) y el
/// servicio real ya los puede subir, pero la tarea corre en otro isolate,
/// donde `main.dart` no armó nada: subirlos desde acá pide inicializar
/// Firebase y armar el repositorio en ese isolate. El nombre del método es
/// el del contrato, que sí es el definitivo.
class TareasConWorkmanager implements ServicioDeTareas {
  TareasConWorkmanager._();

  static bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Registra el `callbackDispatcher` en el plugin. Se espera antes de
  /// `runApp`.
  static Future<TareasConWorkmanager> crear() async {
    if (_esAndroid) await Workmanager().initialize(callbackDispatcher);
    return TareasConWorkmanager._();
  }

  @override
  Future<void> registrarEnvioDePendientes() async {
    if (!_esAndroid) return;
    await Workmanager().registerOneOffTask(
      _nombreUnico,
      _nombreDeTarea,
      constraints: Constraints(networkType: NetworkType.connected),
      // Si ya hay una esperando, no se encola otra.
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  }

  @override
  Future<void> cancelarTodo() async {
    if (!_esAndroid) return;
    await Workmanager().cancelAll();
  }
}
