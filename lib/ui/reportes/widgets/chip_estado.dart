import 'package:flutter/material.dart';

import '../../../domain/models/reporte.dart';
import '../../core/tema.dart';

/// La etiqueta del estado de un reporte.
///
/// Si el municipio lo dio de baja, eso tapa al estado. Es público porque
/// lo usan la lista y el detalle.
class ChipEstado extends StatelessWidget {
  const ChipEstado({super.key, required this.reporte, this.sobreFoto = false});

  final Reporte reporte;

  /// Fondo blanco, para que se lea encima de la foto.
  final bool sobreFoto;

  @override
  Widget build(BuildContext context) {
    final bool baja = reporte.dadoDeBaja;
    final Color color = baja ? rojo : colorEstado[reporte.estado]!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: sobreFoto ? Colors.white : color.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            baja ? Icons.block : iconoEstado[reporte.estado],
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            baja ? 'Dado de baja' : nombreEstado[reporte.estado]!,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
