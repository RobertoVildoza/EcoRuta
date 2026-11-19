import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:workmanager/workmanager.dart';

import 'data/db/base_ecoruta.dart';
import 'data/db/reporte_dao.dart';
import 'data/preferencias/preferencias.dart';
import 'data/repositories/subida_de_pendientes.dart';
import 'data/services/reloj.dart';
import 'data/services/reporte_service_firestore.dart';
import 'firebase_options.dart';

// EL SEGUNDO PUNTO DE ARMADO DEL PROYECTO
//
// `main.dart` es el primero: arma la app cuando el vecino la abre. Este
// es el segundo, y existe porque la tarea en segundo plano corre en OTRO
// isolate, que no comparte NADA con la app: ni memoria, ni objetos, ni
// la instancia de Firebase de Dart, ni la conexión a la base. Lo que
// `main.dart` armó no existe ahí, así que alguien tiene que volver a
// cablear las piezas desde cero. Ese alguien es este archivo, y por eso
// es el otro lugar —además de `main.dart`— que sabe cómo se arma lo que
// la tarea necesita.
//
// Se ve en el mismo lugar que las capas: acá se crean Firebase, la base,
// el DAO y el servicio y se los pasa a quien hace el trabajo
// (`subirPendientes`), que no sabe de dónde vinieron.

/// Lo que hace la tarea: dejar la hora en que corrió.
///
/// Escribe, VUELVE A LEER lo escrito y recién ahí lo anuncia en el log:
/// así la línea prueba que quedó guardado y no solo que se intentó. Si
/// lo leído no coincide, lanza.
///
/// La relectura NO es redundante: esta tarea corre sin nadie mirando, y
/// el log es lo único que dice si la escritura llegó al disco. Sacarla
/// deja un "corrió" que no prueba nada.
Future<void> dejarMarcaDeTarea(Preferencias preferencias, Reloj reloj) async {
  final DateTime ahora = reloj.ahora();
  await preferencias.guardarUltimaTarea(ahora);

  final DateTime? guardada = await preferencias.ultimaTarea();
  if (guardada?.millisecondsSinceEpoch != ahora.millisecondsSinceEpoch) {
    throw StateError(
      'la marca no quedó guardada: escribí $ahora, leí $guardada',
    );
  }
  debugPrint('[tareas] corrió en segundo plano y quedó guardado: $guardada');
}

/// Corre la tarea y dice si salió bien.
///
/// Deja la marca de la hora y después sube los pendientes con [subir].
/// Devuelve `false` si algo falla (o si algún reporte no subió), para que
/// el sistema la reintente. Se espera hasta el último paso antes de
/// devolver: apenas el worker responde, el sistema destruye el isolate, y
/// una escritura que no terminó se pierde.
Future<bool> ejecutarTareaDeFondo(
  Preferencias preferencias,
  Reloj reloj,
  Future<ResultadoDeSubida> Function() subir,
) async {
  try {
    await dejarMarcaDeTarea(preferencias, reloj);
    final ResultadoDeSubida resultado = await subir();
    debugPrint(
      '[tareas] subió ${resultado.subidos} pendientes'
      '${resultado.salioBien ? '' : ', ${resultado.fallidos} fallaron'}',
    );
    return resultado.salioBien;
  } catch (error) {
    debugPrint('[tareas] falló, se reintenta: $error');
    return false;
  }
}

/// Inicializa Firebase, y si ya estaba inicializado sigue como si nada.
///
/// El isolate de la tarea no comparte memoria con la app, pero Firebase
/// guarda su estado también del lado nativo: con la app viva, ese lado ya
/// tiene la app por defecto y el plugin contesta `duplicate-app`. Eso no
/// es un fallo: es que ya está listo. Cualquier otro error sí se propaga.
Future<void> inicializarFirebaseSiHaceFalta(
  Future<void> Function() inicializar,
) async {
  try {
    await inicializar();
  } on FirebaseException catch (error) {
    if (error.code != 'duplicate-app') rethrow;
    debugPrint('[tareas] Firebase ya estaba inicializado, se reutiliza');
  }
}

/// El punto de entrada de la tarea en segundo plano.
///
/// De NIVEL SUPERIOR y con `@pragma('vm:entry-point')`, las dos cosas:
/// el sistema la busca por nombre al arrancar la app sin pantalla, y sin
/// la anotación el compilador puede borrarla en release. Es el error que
/// anda en debug y falla en release.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((String tarea, Map<String, dynamic>? datos) {
    // Este isolate no comparte memoria con la app: no hay nada que
    // recibir por constructor, se arma todo de cero. Sirve porque
    // SharedPreferencesAsync no tiene caché.
    return ejecutarTareaDeFondo(
      Preferencias(SharedPreferencesAsync()),
      const RelojDelSistema(),
      () async {
        await inicializarFirebaseSiHaceFalta(
          () => Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          ),
        );
        // La base NO se cierra a propósito. sqflite en Android guarda las
        // bases abiertas en un mapa estático de Java, uno por proceso: si
        // la app está viva, abrir la misma ruta devuelve la MISMA conexión
        // nativa, y cerrarla acá se la cerraría a la app. Con la app
        // cerrada, el proceso termina y SQLite deja la base consistente.
        final Database base = await abrirBaseEcoRuta(
          databaseFactory,
          await rutaDeLaBase(databaseFactory),
        );
        return subirPendientes(ReporteDao(base), ReporteServiceFirestore());
      },
    );
  });
}
