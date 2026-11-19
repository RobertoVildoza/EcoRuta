/// La versión de la app, como la ve el vecino (pie de Ajustes) y como la
/// ve Nominatim (User-Agent).
///
/// Al subir la versión hay que tocar DOS lugares: esta constante y el
/// `version:` de pubspec.yaml. Leer el pubspec desde Dart pediría otra
/// dependencia, y no vale la pena por una línea.
const String versionDeLaApp = '6.0';

/// Cómo se identifica EcoRuta ante Nominatim.
///
/// La política de uso de Nominatim exige que cada app se identifique; la
/// pasa `main.dart`, porque el servicio no puede importar de `ui/`.
const String identificacionDeLaApp =
    'EcoRuta/$versionDeLaApp (ar.gob.mendoza.ecoruta)';
