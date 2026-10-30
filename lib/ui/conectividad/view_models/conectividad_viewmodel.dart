import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/services/conectividad_service.dart';

// VIEWMODEL de la franja "Sin conexión".
//
// Hace las DOS cosas que hay que hacer con connectivity_plus, y por
// motivos distintos:
//
// · `hayRed()` una vez al arrancar, porque el Stream NO dice cómo está
//   la red ahora: solo avisa cuando CAMBIA. Si el vecino abre la app ya
//   en modo avión y nos quedamos solo con el Stream, la franja no
//   aparece hasta que la red cambie.
// · `cambios` después, para enterarnos de lo que pase mientras la app
//   está abierta.
//
// Y una advertencia que la vista repite: tener red no es tener internet.
// Un wifi de bar que pide login cuenta como wifi. La franja informa; el
// manejo de errores de cada pantalla es lo que de verdad protege.

class ConectividadViewModel extends ChangeNotifier {
  ConectividadViewModel({required ServicioDeConectividad servicio})
    : _servicio = servicio {
    _escuchar();
  }

  final ServicioDeConectividad _servicio;

  StreamSubscription<bool>? _suscripcion;

  /// Arranca en `true` para no mostrar la franja mientras preguntamos.
  bool _hayRed = true;
  bool get hayRed => _hayRed;

  bool get mostrarFranja => !_hayRed;

  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    _suscripcion?.cancel();
    super.dispose();
  }

  void _escuchar() {
    _suscripcion = _servicio.cambios.listen(
      _actualizar,
      onError: (Object _) {},
    );
  }

  /// Pregunta cómo está la red ahora mismo.
  Future<void> cargar() async {
    try {
      _actualizar(await _servicio.hayRed());
    } catch (_) {
      // Si no podemos saberlo, no mostramos la franja: es peor un aviso
      // equivocado que ninguno.
      return;
    }
  }

  void _actualizar(bool hayRed) {
    if (_descartado || hayRed == _hayRed) return;
    _hayRed = hayRed;
    notifyListeners();
  }
}
