import 'package:flutter/material.dart';

import '../../../domain/models/reporte.dart';
import '../../core/tema.dart';
import 'chip_estado.dart';

/// Lo que se puede hacer con un reporte desde el menú de su fila.
enum AccionDeReporte { verDetalle, destacar }

/// Una fila de la lista de reportes.
///
/// Es Stateless y no conoce al ViewModel: recibe el reporte, si está
/// destacado y una función para avisar qué eligió el usuario. El que
/// decide qué hacer es el padre.
class ReporteFila extends StatelessWidget {
  const ReporteFila({
    super.key,
    required this.reporte,
    required this.destacado,
    required this.onAccion,
  });

  final Reporte reporte;
  final bool destacado;
  final void Function(AccionDeReporte accion) onAccion;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onAccion(AccionDeReporte.verDetalle),
      onLongPress: () => onAccion(AccionDeReporte.destacar),
      // AnimatedContainer anima solo el cambio de decoration.
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        decoration: BoxDecoration(
          color: destacado ? destacadoFondo : Colors.white,
          border: Border.all(color: borde),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          leading: Icon(
            reporte.dadoDeBaja ? Icons.block : iconoEstado[reporte.estado],
            color: reporte.dadoDeBaja ? rojo : colorEstado[reporte.estado],
          ),
          title: Text(reporte.titulo),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(reporte.direccion),
              const SizedBox(height: 4),
              ChipEstado(reporte: reporte),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Keys distintas: Flutter los trata como widgets distintos
              // y por eso anima el cambio.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: destacado
                    ? const Icon(
                        Icons.star,
                        color: Colors.amber,
                        key: ValueKey<String>('marcado'),
                      )
                    : const SizedBox.shrink(key: ValueKey<String>('sinMarcar')),
              ),
              _MenuDeAcciones(destacado: destacado, onAccion: onAccion),
            ],
          ),
        ),
      ),
    );
  }
}

/// El menú de tres puntos de cada fila.
///
/// El toque largo también destaca, pero no se descubre solo: el vecino
/// usa la app con una mano y en la calle. Este menú deja las dos
/// acciones a la vista.
class _MenuDeAcciones extends StatelessWidget {
  const _MenuDeAcciones({required this.destacado, required this.onAccion});

  final bool destacado;
  final void Function(AccionDeReporte accion) onAccion;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.open_in_new),
          onPressed: () => onAccion(AccionDeReporte.verDetalle),
          child: const Text('Ver detalle'),
        ),
        MenuItemButton(
          leadingIcon: Icon(destacado ? Icons.star_border : Icons.star),
          onPressed: () => onAccion(AccionDeReporte.destacar),
          child: Text(destacado ? 'Quitar marca' : 'Destacar'),
        ),
      ],
      builder: (context, controlador, child) => IconButton(
        icon: const Icon(Icons.more_vert),
        tooltip: 'Acciones',
        onPressed: () =>
            controlador.isOpen ? controlador.close() : controlador.open(),
      ),
    );
  }
}
