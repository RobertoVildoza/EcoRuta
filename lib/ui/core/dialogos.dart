import 'package:flutter/material.dart';

// Diálogos y avisos que usan varias pantallas.
//
// Son de la capa de UI: reciben BuildContext y hablan con el Navigator.
// Ningún ViewModel los llama: los ViewModels exponen estado y la vista
// decide cómo mostrarlo.

/// Mensaje corto al pie de la pantalla.
void avisar(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

/// Diálogo que solo informa.
Future<void> informar(
  BuildContext context,
  String titulo,
  String texto, {
  Widget? icono,
  List<Widget> accionesExtra = const [],
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: icono,
      title: Text(titulo),
      content: Text(texto),
      actions: [
        ...accionesExtra,
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

/// Diálogo de confirmación. Devuelve `true` solo si el usuario acepta.
Future<bool> confirmar(
  BuildContext context,
  String titulo,
  String texto,
  String accion, {
  String rechazo = 'Cancelar',
}) async {
  final bool? respuesta = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(rechazo),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(accion),
        ),
      ],
    ),
  );
  return respuesta == true;
}
