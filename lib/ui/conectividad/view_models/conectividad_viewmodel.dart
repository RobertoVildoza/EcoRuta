import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/services/conectividad_service.dart';

// VIEWMODEL de la franja "Sin conexión".
//
// Usa las dos cosas de connectivity_plus: hayRed() al arrancar (el Stream
// solo avisa cambios; en modo avión la franja no aparecería) y cambios
// después.
//
// Tener red no es tener internet (wifi de bar con login): la franja
// informa, el manejo de errores de cada pantalla protege.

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
