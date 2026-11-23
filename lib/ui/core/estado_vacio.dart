import 'package:flutter/material.dart';

import 'tema.dart';

/// Lo que se muestra cuando no hay nada que mostrar.
///
/// Una lista o un mapa vacíos sin explicación parecen un error.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 56, color: gris),
            const SizedBox(height: 16),
            Text(titulo, style: estiloTitulo, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(texto, style: estiloSecundario, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
