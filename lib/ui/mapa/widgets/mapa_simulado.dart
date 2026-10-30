import 'package:flutter/material.dart';

import '../../../domain/models/punto.dart';
import '../../core/area_mapa.dart';
import '../../core/tema.dart';

/// El mapa, en capas: fondo, calles, puntos y leyenda.
///
/// Es simulado a propósito: el mapa real depende de la fuente de datos
/// de Tránsito, que sigue pendiente. Los puntos ya tienen latitud y
/// longitud reales, así que acá lo único que se hace es proyectarlas
/// sobre el rectángulo disponible con [areaDeMendoza]. Cuando entre el
/// mapa de verdad, este widget se reemplaza entero y el modelo, la base
/// y el repositorio no se tocan.
class MapaSimulado extends StatelessWidget {
  const MapaSimulado({
    super.key,
    required this.puntos,
    required this.onTapPunto,
    this.area = areaDeMendoza,
  });

  final List<Punto> puntos;
  final void Function(Punto) onTapPunto;

  /// El pedazo de ciudad que se está mostrando.
  final AreaDelMapa area;

  /// Dónde se dibujan las calles, también en proporción.
  static const List<double> _calles = [0.30, 0.55, 0.78];
  static const List<double> _avenidas = [0.20, 0.52, 0.80];

  /// La mitad del pin, para poder centrarlo sobre su coordenada.
  static const double _medioPin = 18;

  @override
  Widget build(BuildContext context) {
    // LayoutBuilder da el tamaño disponible, que es lo que permite pasar
    // de proporción a píxeles.
    return LayoutBuilder(
      builder: (context, medidas) {
        final double ancho = medidas.maxWidth;
        final double alto = medidas.maxHeight;

        return Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: grisFoto)),
            for (final double y in _calles)
              Positioned(
                left: 0,
                right: 0,
                top: y * alto - 5,
                height: 10,
                child: const ColoredBox(color: Colors.white),
              ),
            for (final double x in _avenidas)
              Positioned(
                top: 0,
                bottom: 0,
                left: x * ancho - 5,
                width: 10,
                child: const ColoredBox(color: Colors.white),
              ),
            for (final Punto punto in puntos)
              Positioned(
                left: area.proporcionX(punto.longitud) * ancho - _medioPin,
                top: area.proporcionY(punto.latitud) * alto - _medioPin,
                child: _Pin(punto: punto, onTap: () => onTapPunto(punto)),
              ),
            const Positioned(left: 12, bottom: 12, child: _Leyenda()),
          ],
        );
      },
    );
  }
}

/// Relleno = vigente hoy; hueco = programado.
class _Pin extends StatelessWidget {
  const _Pin({required this.punto, required this.onTap});

  final Punto punto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = colorTipo[punto.tipo]!;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: punto.programado ? Colors.white : color,
          border: Border.all(color: color, width: 3),
        ),
        child: Icon(
          iconoTipo[punto.tipo],
          size: 18,
          color: punto.programado ? color : Colors.white,
        ),
      ),
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borde),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final TipoPunto tipo in TipoPunto.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(iconoTipo[tipo], size: 14, color: colorTipo[tipo]),
                const SizedBox(width: 6),
                Text(nombreTipo[tipo]!, style: const TextStyle(fontSize: 12)),
              ],
            ),
          const SizedBox(height: 4),
          const Text(
            'Relleno: hoy · Hueco: programado',
            style: TextStyle(fontSize: 11, color: gris),
          ),
        ],
      ),
    );
  }
}
