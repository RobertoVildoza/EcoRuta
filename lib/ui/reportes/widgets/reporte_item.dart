import 'package:flutter/material.dart';

import '../../../domain/models/reporte.dart';
import '../../core/tema.dart';
import 'reporte_fila.dart';

/// Una categoría desplegable con sus reportes adentro.
class ReporteItem extends StatelessWidget {
  ReporteItem({
    required this.categoria,
    required this.reportes,
    required this.abierta,
    required this.idDestacado,
    required this.onExpansionChanged,
    required this.onAccion,
  }) : super(key: ValueKey<String>(categoria));

  final String categoria;
  final List<Reporte> reportes;
  final bool abierta;
  final String idDestacado;
  final void Function(String categoria, bool abierta) onExpansionChanged;
  final void Function(Reporte reporte, AccionDeReporte accion) onAccion;

  String get _subtitulo =>
      reportes.length == 1 ? '1 reporte' : '${reportes.length} reportes';

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      // Sin PageStorageKey a propósito: qué categoría está abierta lo
      // maneja ReportesScreen con su Set. Con la clave puesta, el scroll
      // del menú de la fila leía ese mismo casillero esperando un double
      // y encontraba el bool del acordeón
      initiallyExpanded: abierta,
      shape: const Border(), // saca las líneas que dibuja por defecto
      collapsedShape: const Border(),
      leading: CircleAvatar(
        backgroundColor: verde,
        child: Text(categoria[0], style: const TextStyle(color: Colors.white)),
      ),
      title: Text(
        categoria,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(_subtitulo),
      onExpansionChanged: (estaAbierta) =>
          onExpansionChanged(categoria, estaAbierta),
      children: [
        for (final Reporte reporte in reportes)
          ReporteFila(
            key: ValueKey<String>(reporte.id),
            reporte: reporte,
            destacado: reporte.id == idDestacado,
            onAccion: (accion) => onAccion(reporte, accion),
          ),
      ],
    );
  }
}
