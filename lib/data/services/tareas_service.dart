import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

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

/// Implementación real, con `workmanager`. Solo Android.
///
/// La tarea sube los reportes que quedaron `pendiente` en la base local y
/// deja una marca con la hora en que corrió. Corre en otro isolate, donde
/// `main.dart` no armó nada: ver `callbackDispatcher`.
class TareasConWorkmanager implements ServicioDeTareas {
  TareasConWorkmanager._();

  static bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Registra el `callbackDispatcher` en el plugin. Se espera antes de
  /// `runApp`.
  ///
  /// El punto de entrada llega por parámetro: lo arma `tarea_de_fondo.dart`,
  /// y un servicio no importa el armado de la app.
  static Future<TareasConWorkmanager> crear(Function puntoDeEntrada) async {
    if (_esAndroid) await Workmanager().initialize(puntoDeEntrada);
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
