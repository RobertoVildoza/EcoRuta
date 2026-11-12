import 'dart:typed_data';

import 'package:ecoruta/data/services/camara_service.dart';
import 'package:ecoruta/domain/procesamiento_de_foto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

// En la app, `prepararFoto` corre en otro isolate. Acá se la llama
// directo, y eso es justamente la ventaja de que sea Dart puro y
// sincrónico: la prueba no necesita levantar un isolate ni esperar
// nada.

/// Una foto de prueba del tamaño que pida, sin archivos de apoyo.
Uint8List fotoDe({required int ancho, required int alto}) {
  return Uint8List.fromList(
    img.encodeJpg(img.Image(width: ancho, height: alto), quality: 90),
  );
}

void main() {
  group('prepararFoto', () {
    test('una foto apaisada se achica por el ancho', () {
      final procesada = img.decodeImage(
        prepararFoto(fotoDe(ancho: 4000, alto: 3000)),
      )!;

      expect(procesada.width, ladoMaximoDeFoto);
      // Mantiene la proporción: 3000 * 1600 / 4000.
      expect(procesada.height, 1200);
    });

    test('una foto vertical se achica por el alto', () {
      final procesada = img.decodeImage(
        prepararFoto(fotoDe(ancho: 3000, alto: 4000)),
      )!;

      expect(procesada.height, ladoMaximoDeFoto);
      expect(procesada.width, 1200);
    });

    test('una foto que ya es chica no se agranda', () {
      // Agrandarla no agregaría detalle, solo peso.
      final procesada = img.decodeImage(
        prepararFoto(fotoDe(ancho: 800, alto: 600)),
      )!;

      expect(procesada.width, 800);
      expect(procesada.height, 600);
    });

    test('la foto procesada no lleva bloque EXIF', () {
      // Es la razón de privacidad: ahí viaja la coordenada donde se
      // sacó la foto.
      expect(llevaExif(prepararFoto(fotoDe(ancho: 2000, alto: 1500))), isFalse);
    });

    test('si los bytes no son una imagen, devuelve lo que recibió', () {
      // Mejor mandar la foto sin procesar que perder el reporte.
      final basura = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);

      expect(prepararFoto(basura), same(basura));
    });
  });

  group('CamaraSimulada', () {
    test('por defecto contesta que no hay foto', () async {
      expect(await const CamaraSimulada().sacarFoto(), isA<SinFoto>());
    });

    test('devuelve el resultado que se le indique', () async {
      final bytes = fotoDe(ancho: 100, alto: 100);
      const servicio = CamaraSimulada();

      final resultado = await CamaraSimulada(
        respuesta: FotoTomada(bytes),
      ).sacarFoto();

      expect(resultado, isA<FotoTomada>());
      expect((resultado as FotoTomada).bytes, bytes);
      // Y la de por defecto sigue siendo la de por defecto.
      expect(await servicio.sacarFoto(), isA<SinFoto>());
    });
  });
}

/// Si el JPEG trae un bloque EXIF.
///
/// Un JPEG con EXIF lleva el marcador APP1 —0xFF 0xE1—, dos bytes de
/// longitud y después el texto "Exif". Buscar esa firma en los bytes no
/// depende de la versión del paquete `image`, así que la prueba no se
/// rompe si mañana cambia su API.
bool llevaExif(Uint8List bytes) {
  const List<int> exif = [0x45, 0x78, 0x69, 0x66]; // "Exif"

  for (int i = 0; i + 7 < bytes.length; i++) {
    if (bytes[i] != 0xFF || bytes[i + 1] != 0xE1) continue;

    bool coincide = true;
    for (int j = 0; j < exif.length; j++) {
      if (bytes[i + 4 + j] != exif[j]) coincide = false;
    }
    if (coincide) return true;
  }
  return false;
}
