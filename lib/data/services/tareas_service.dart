import 'package:flutter/foundation.dart';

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
/// La decisión y el lugar donde se toma son los correctos; lo que falta
/// es el plugin. En el README está qué hay que hacer para reemplazarla
/// por `workmanager`: esta clase, el `callbackDispatcher` de nivel
/// superior con `@pragma('vm:entry-point')`, y la línea de main.dart.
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
