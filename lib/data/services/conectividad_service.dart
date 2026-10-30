import 'package:connectivity_plus/connectivity_plus.dart';

// CONECTIVIDAD
//
// Flutter por sí solo no sabe si hay red: eso lo da connectivity_plus.
// El plugin tiene dos cosas y se usan LAS DOS: `checkConnectivity()`,
// que dice cómo está ahora, y `onConnectivityChanged`, un Stream que
// avisa cada cambio. Si solo se escucha el Stream y el vecino abre la
// app ya en modo avión, el aviso no aparece hasta el primer cambio.
//
// Los ViewModels dependen de la clase abstracta y no del plugin: así se
// puede provocar un corte de red desde una prueba.

abstract class ServicioDeConectividad {
  /// Cómo está la red ahora mismo.
  Future<bool> hayRed();

  /// Cada vez que la red cambia.
  Stream<bool> get cambios;
}

/// La implementación real, con el plugin.
class ConectividadConPlus implements ServicioDeConectividad {
  ConectividadConPlus({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<bool> hayRed() async =>
      _hayAlguna(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get cambios => _connectivity.onConnectivityChanged
      // De la lista de redes a un sí o un no.
      .map(_hayAlguna)
      // Sin esto avisaríamos dos veces lo mismo: pasar de wifi a datos
      // sigue siendo "hay red".
      .distinct();

  /// Las dos respuestas del plugin son listas, porque el dispositivo
  /// puede estar en varias redes a la vez (wifi y vpn).
  static bool _hayAlguna(List<ConnectivityResult> resultados) =>
      resultados.any((resultado) => resultado != ConnectivityResult.none);
}
