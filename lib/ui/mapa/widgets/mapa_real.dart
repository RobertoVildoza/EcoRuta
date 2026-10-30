import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../domain/models/punto.dart';
import '../../core/mendoza.dart';
import '../../core/tema.dart';

/// El mapa de verdad: las imágenes de OpenStreetMap con los pines arriba.
///
/// Reemplaza al mapa dibujado a mano de la versión anterior. El cambio no
/// tocó el modelo, ni el repositorio, ni el ViewModel: los puntos ya
/// viajaban con latitud y longitud desde que migramos la tabla, así que
/// acá solo hay que armarlos como marcadores.
///
/// Elegimos OpenStreetMap y no Google Maps porque el segundo exige una
/// cuenta de facturación con tarjeta aunque el consumo entre en el cupo
/// gratuito. Para un trabajo de cátedra eso es un costo real y un trámite
/// que no aporta nada.
class MapaReal extends StatelessWidget {
  const MapaReal({super.key, required this.puntos, required this.onTapPunto});

  final List<Punto> puntos;
  final void Function(Punto) onTapPunto;

  /// El lado del pin en píxeles. El marcador necesita saberlo de
  /// antemano: a diferencia de un widget común, no lo mide solo.
  static const double ladoDelPin = 36;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: const MapOptions(
        initialCenter: LatLng(latitudCentroMendoza, longitudCentroMendoza),
        initialZoom: zoomInicial,
        minZoom: zoomMinimo,
        maxZoom: zoomMaximo,
        // Se puede arrastrar y hacer pinza, pero no rotar. Un mapa
        // girado sin querer con dos dedos es la forma más rápida de que
        // el vecino pierda el norte y no sepa cómo volver.
        interactionOptions: InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          // OpenStreetMap regala las imágenes pero pide que cada app se
          // identifique, para poder cortarle el servicio a la que abuse.
          // Va el nombre del paquete, el mismo de build.gradle.kts.
          userAgentPackageName: 'ar.gob.mendoza.ecoruta',
        ),
        MarkerLayer(
          markers: [
            for (final Punto punto in puntos)
              Marker(
                point: LatLng(punto.latitud, punto.longitud),
                width: ladoDelPin,
                height: ladoDelPin,
                // Centrado sobre su coordenada. Sin esto, el pin
                // apuntaría con su esquina de arriba a la izquierda y
                // todos quedarían corridos media cuadra.
                alignment: Alignment.center,
                child: _Pin(punto: punto, onTap: () => onTapPunto(punto)),
              ),
          ],
        ),
        const _Leyenda(),
        const _Creditos(),
      ],
    );
  }
}

/// El pin de un punto. Relleno = vigente hoy; hueco = programado.
///
/// Es el mismo de la versión anterior: el mapa cambió debajo, pero lo
/// que el vecino aprendió a leer no.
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

/// Qué significa cada pin, abajo a la izquierda.
class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomLeft,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 0, 24),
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
      ),
    );
  }
}

/// La atribución que pide la licencia de OpenStreetMap.
///
/// No es decoración: los datos son de sus colaboradores y la licencia
/// obliga a decirlo donde se vean.
class _Creditos extends StatelessWidget {
  const _Creditos();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomRight,
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        color: Colors.white70,
        child: const Text(
          '© OpenStreetMap',
          style: TextStyle(fontSize: 10, color: gris),
        ),
      ),
    );
  }
}
