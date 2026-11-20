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
