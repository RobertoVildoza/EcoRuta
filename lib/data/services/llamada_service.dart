import 'package:url_launcher/url_launcher.dart';

// SERVICIO: el discador del teléfono.
//
// Es la única pieza de toda la app que importa url_launcher. Si mañana
// hay que cambiar de paquete, o si el municipio decide que el botón haga
// otra cosa, se toca este archivo y nada más.
//
// Por qué existe esta dependencia: Flutter solo no puede abrir el
// discador del sistema. Es el único camino para que el botón del 911
// marque de verdad, que es lo que pidió la cátedra.

class LlamadaService {
  const LlamadaService();

  /// Abre el discador con el [numero] ya cargado.
  ///
  /// El usuario todavía tiene que apretar el botón de llamar: ninguna
  /// app puede iniciar una llamada sola, y está bien que sea así.
  ///
  /// Devuelve `false` si el sistema no pudo abrirlo, por ejemplo en un
  /// emulador o en una tablet sin línea. Nunca lanza: quien llama decide
  /// qué mostrar.
  Future<bool> abrirDiscador(String numero) async {
    try {
      return await launchUrl(Uri(scheme: 'tel', path: numero));
    } catch (_) {
      return false;
    }
  }
}
