import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/borrador.dart';

// PREFERENCIAS: los valores sueltos y chicos.
//
// La regla para decidir dónde va cada dato: ¿es un secreto? Entonces
// almacenamiento seguro. ¿Son muchos registros con la misma forma que
// hay que filtrar u ordenar? Entonces la base de datos. ¿Es un valor
// suelto y chico? Entonces acá.
//
// Usamos SharedPreferencesAsync, que NO tiene caché: cada lectura va al
// almacenamiento. Importa porque una tarea en segundo plano corre en
// otro isolate y cada isolate tendría su propia caché, así que la app no
// se enteraría de lo que escribió la tarea.
//
// Acepta cinco tipos y nada más: int, double, bool, String y
// List<String>. Todo lo demás hay que convertirlo.

class Preferencias {
  Preferencias(this._prefs);

  final SharedPreferencesAsync _prefs;

  // Las claves son constantes. Una clave con un error de tipeo no da
  // error: simplemente lee null para siempre. Con una constante, el que
  // avisa es el compilador.
  static const String claveAvisos = 'avisos_activados';
  static const String claveAvisosPermiso = 'avisos_permiso';
  static const String claveBienvenida = 'bienvenida_vista';
  static const String claveBorradorTipo = 'borrador_tipo';
  static const String claveBorradorDireccion = 'borrador_direccion';
  static const String claveBorradorComentario = 'borrador_comentario';
  static const String claveCamara = 'camara_activada';
  static const String claveUbicacion = 'ubicacion_activada';
  static const String claveUltimaTarea = 'ultima_tarea_en_segundo_plano';

  /// Las claves que son nuestras.
  ///
  /// `clear()` a secas borra TODAS las preferencias de la app, incluidas
  /// las que escriban otros paquetes. Con `allowList` se borran solo
  /// estas.
  static const Set<String> clavesPropias = {
    claveAvisos,
    claveAvisosPermiso,
    claveBienvenida,
    claveBorradorTipo,
    claveBorradorDireccion,
    claveBorradorComentario,
    claveCamara,
    claveUbicacion,
    claveUltimaTarea,
  };

  // Avisos

  /// Si el vecino quiere que le avisemos cuando cambia un reporte.
  ///
  /// `getBool` devuelve `bool?`: `null` significa "nunca se guardó". El
  /// valor por defecto se decide acá, en un solo lugar, y no repetido en
  /// cada pantalla.
  ///
  /// Arranca APAGADO a propósito. Si arrancara encendido, el vecino que
  /// entra a Ajustes vería el interruptor en verde sin que nunca le
  /// hayamos pedido el permiso al sistema: la pantalla le estaría
  /// diciendo que los avisos funcionan cuando en realidad no llega
  /// ninguno. Apagado, el interruptor dice la verdad, y encenderlo es el
  /// gesto que dispara el pedido de permiso.
  Future<bool> avisosActivados() async =>
      await _prefs.getBool(claveAvisos) ?? false;

  Future<void> guardarAvisos(bool activados) =>
      _prefs.setBool(claveAvisos, activados);

  /// Si el sistema ya nos dio permiso para mostrar avisos.
  ///
  /// Ojo: esto NO lo decide la app, lo decide el sistema operativo, y es
  /// distinto de [avisosActivados], que es lo que quiere el vecino. Está
  /// acá porque el servicio de avisos de esta versión es simulado y
  /// necesita dónde recordarlo entre arranques, igual que lo recuerda el
  /// sistema. Cuando entre el plugin de verdad, la respuesta sale del
  /// sistema y estas dos funciones se borran.
  Future<bool> permisoDeAvisos() async =>
      await _prefs.getBool(claveAvisosPermiso) ?? false;

  Future<void> guardarPermisoDeAvisos(bool concedido) =>
      _prefs.setBool(claveAvisosPermiso, concedido);

  // Cámara y ubicación

  /// Si el vecino autorizó que EcoRuta use la cámara.
  ///
  /// Es una preferencia de la app, no el permiso del sistema: el sistema
  /// tiene el suyo y es independiente.
  ///
  /// Arranca APAGADA a propósito, por el mismo criterio que los avisos: la
  /// app no usa la cámara hasta que el vecino lo autoriza. Y la
  /// autorización se pide en contexto, en el momento de sacar la foto, no
  /// al abrir la app: ahí el vecino sabe para qué se la pedimos.
  Future<bool> camaraActivada() async =>
      await _prefs.getBool(claveCamara) ?? false;

  Future<void> guardarCamara(bool activada) =>
      _prefs.setBool(claveCamara, activada);

  /// Si el vecino autorizó que EcoRuta use su ubicación.
  ///
  /// Arranca APAGADA y se pide en contexto, igual que [camaraActivada].
  Future<bool> ubicacionActivada() async =>
      await _prefs.getBool(claveUbicacion) ?? false;

  Future<void> guardarUbicacion(bool activada) =>
      _prefs.setBool(claveUbicacion, activada);

  // Tareas en segundo plano

  /// Cuándo corrió por última vez la tarea en segundo plano, o `null` si
  /// nunca corrió.
  ///
  /// La escribe OTRO isolate —el de la tarea— y la lee la app: por eso
  /// es una preferencia sin caché y no una variable. Va en milisegundos,
  /// como todas las fechas del proyecto.
  Future<DateTime?> ultimaTarea() async {
    final int? milisegundos = await _prefs.getInt(claveUltimaTarea);
    if (milisegundos == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(milisegundos);
  }

  Future<void> guardarUltimaTarea(DateTime cuando) =>
      _prefs.setInt(claveUltimaTarea, cuando.millisecondsSinceEpoch);

  // Bienvenida

  /// Si el vecino ya pasó por la pantalla de bienvenida.
  Future<bool> bienvenidaVista() async =>
      await _prefs.getBool(claveBienvenida) ?? false;

  Future<void> marcarBienvenidaVista() => _prefs.setBool(claveBienvenida, true);

  // Borrador del formulario

  /// Lo que el vecino había escrito y no llegó a enviar.
  ///
  /// Son tres textos sueltos, no una colección: por eso van acá y no en
  /// la base.
  Future<Borrador> leerBorrador() async {
    return Borrador(
      tipo: await _prefs.getString(claveBorradorTipo) ?? '',
      direccion: await _prefs.getString(claveBorradorDireccion) ?? '',
      comentario: await _prefs.getString(claveBorradorComentario) ?? '',
    );
  }

  Future<void> guardarBorrador(Borrador borrador) async {
    await _prefs.setString(claveBorradorTipo, borrador.tipo);
    await _prefs.setString(claveBorradorDireccion, borrador.direccion);
    await _prefs.setString(claveBorradorComentario, borrador.comentario);
  }

  Future<void> borrarBorrador() async {
    await _prefs.remove(claveBorradorTipo);
    await _prefs.remove(claveBorradorDireccion);
    await _prefs.remove(claveBorradorComentario);
  }

  /// Borra solo nuestras preferencias y deja las de los demás paquetes.
  Future<void> borrarTodo() => _prefs.clear(allowList: clavesPropias);
}
