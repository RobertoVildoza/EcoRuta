// Un mensaje push ya traducido a lo único que la app necesita de él.
//
// El plugin entrega su propio tipo (`RemoteMessage`); acá se lo reduce a
// tres datos para que ni la política ni las pantallas dependan de Firebase.

class MensajeDePush {
  const MensajeDePush({this.titulo, this.cuerpo, this.idDeReporte});

  final String? titulo;
  final String? cuerpo;

  /// El reporte al que se refiere el mensaje, si el municipio lo mandó.
  /// Sin él, tocar el aviso solo abre la app.
  final String? idDeReporte;
}
