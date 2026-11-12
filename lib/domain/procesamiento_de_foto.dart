import 'dart:typed_data';

import 'package:image/image.dart' as img;

// PROCESAMIENTO DE LA FOTO
//
// Dart puro: no importa nada de Flutter. Acá eso no es una formalidad de
// la arquitectura, es el requisito: el código que cruza a otro isolate
// no puede arrastrar widgets ni BuildContext, porque los isolates no
// comparten memoria.
//
// Hace dos cosas, y cada una tiene su motivo:
//
// - ACHICA. La cámara de un teléfono actual saca más de 12 megapíxeles.
//   Para que una cuadrilla vea un pozo no hace falta tanto, y el vecino
//   la sube con datos móviles, parado en la calle.
//
// - RECODIFICA SIN EXIF. Una foto trae metadatos, y ahí suele ir la
//   coordenada donde se sacó. Subirla tal cual sería mandar la ubicación
//   del vecino sin que lo sepa, justo en la app donde tomar la ubicación
//   es un gesto explícito que puede rechazar.
//
// Decodificar, recorrer y volver a codificar millones de píxeles es
// trabajo de CPU SINCRÓNICO: el `await` no lo cubre, porque no está
// esperando nada, está calculando. Por eso quien la llama la corre en
// otro isolate (ver data/services/camara_service.dart).

/// El lado más largo que queremos que tenga la foto que se sube.
///
/// 1600 px alcanza para ver un pozo, un semáforo o una zanja sin
/// vallado. Más que eso es peso que el vecino paga con sus datos.
const int ladoMaximoDeFoto = 1600;

/// Calidad del JPEG final, de 0 a 100.
const int calidadDeFoto = 82;

/// Deja la foto lista para enviar: achicada y sin metadatos.
///
/// Recibe y devuelve los bytes del archivo.
///
/// Es una función **de nivel superior** y no un método a propósito:
/// `compute` solo acepta funciones de nivel superior o estáticas,
/// porque el isolate nuevo no comparte memoria y no puede recibir un
/// closure con estado capturado.
///
/// Si los bytes no se pueden decodificar devuelve el original: es mejor
/// mandar la foto sin procesar que perder el reporte del vecino.
Uint8List prepararFoto(Uint8List original) {
  final img.Image? foto = img.decodeImage(original);
  if (foto == null) return original;

  final img.Image achicada = _achicar(foto);

  // Explícito a propósito: así se ve en el código que los metadatos no
  // viajan. `encodeJpg` escribe el EXIF que traiga la imagen, de modo
  // que vaciarlo es lo que de verdad lo saca.
  achicada.exif = img.ExifData();

  return img.encodeJpg(achicada, quality: calidadDeFoto);
}

/// Reduce la foto hasta que su lado más largo sea [ladoMaximoDeFoto].
///
/// Si ya es más chica la deja como está: agrandarla no agrega detalle,
/// solo peso.
img.Image _achicar(img.Image foto) {
  final int ladoMasLargo = foto.width > foto.height ? foto.width : foto.height;
  if (ladoMasLargo <= ladoMaximoDeFoto) return foto;

  return foto.width > foto.height
      ? img.copyResize(foto, width: ladoMaximoDeFoto)
      : img.copyResize(foto, height: ladoMaximoDeFoto);
}
