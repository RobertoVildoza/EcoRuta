import 'package:flutter/material.dart';

import 'tema.dart';

/// El lugar de la foto cuando no hay nada que dibujar.
///
/// Lo usan el detalle (el reporte no tiene foto) y el formulario (la foto
/// no se pudo leer): tienen que verse igual, y lo único que cambia es el
/// [mensaje]. Ocupa todo el espacio que le da el padre, para que quien lo
/// use fije el alto y el contenido que sigue no salte de lugar.
class FotoNoDisponible extends StatelessWidget {
  const FotoNoDisponible({super.key, required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: grisFoto,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.image_not_supported_outlined,
              color: gris,
              size: 32,
            ),
            const SizedBox(height: 6),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(color: gris),
            ),
          ],
        ),
      ),
    );
  }
}
