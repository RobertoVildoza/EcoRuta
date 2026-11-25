# EcoRuta 6.0

App ciudadana del Programa EcoRuta: consultar cortes de calle y obras en
la vía pública, y reportar incidentes viales al municipio.

Es la app de la primera entrega, reescrita sobre lo visto en clase:
arquitectura en capas, `ChangeNotifier`, carga asíncrona con sus tres
estados, capacidades y políticas, diseño adaptativo y las reglas de
código limpio de Effective Dart.

La versión 3.0 sumó lo de la unidad 5: la app **guarda lo que pasa en el
teléfono**, sigue el estado de cada reporte con un `Stream`, avisa cuando
el municipio lo mueve, le encarga al sistema que suba los pendientes
cuando haya red, y se entera de que el vecino se fue, volvió o se quedó
sin señal.

La versión 4.0 saca de la lista de pendientes los dos puntos que más
pesaban. El mapa dejó de ser un dibujo: ahora son las imágenes reales de
OpenStreetMap, y los puntos tienen latitud y longitud de verdad en lugar
de proporciones sobre una imagen (3.16). Y el vecino puede tomar su
ubicación con el GPS del teléfono, con los seis finales posibles
modelados y probados uno por uno (3.17).

La 4.0 también es la primera versión con identidad propia. El manual de
marca de la Secretaría de Comunicación nunca llegó, así que la hicimos
nosotros: una hoja cuya nervadura es la línea central punteada de una
calle, en la misma paleta verde que ya usaba la app.

La versión 5.0 cambia lo que antes era simulado por lo real: **la foto**
con la cámara del teléfono, **los avisos** y **la tarea en segundo
plano** con sus plugins (3.13 y 3.14), y **la calle** en lugar de la
coordenada, con geocodificación inversa (3.17). Suma el control de
privacidad de Ajustes (3.18) y una build de release firmada (3.19). Lo
único que seguía simulado era el servidor.

La versión 6.0 lo reemplaza: los reportes viven en **Firestore**, el
seguimiento de cada uno llega en vivo desde ahí, y un reporte cargado sin
red queda de verdad pendiente de envío. La tarea en segundo plano ya no
solo deja una marca: sube los pendientes con la app cerrada (3.14).

59 archivos en `lib/`, 33 de pruebas, 300 pruebas en verde.

---

## 1. Cómo correrlo

El repositorio se entrega completo, listo para correr: `lib/`, `test/`,
`assets/`, `pubspec.yaml` y `pubspec.lock`, `analysis_options.yaml`,
`firebase.json`, `firestore.rules`, y las carpetas de plataforma **`android/`** y **`web/`**,
con los permisos, el Gradle y la configuración de Firebase ya puestos (ver
más abajo). También son parte de la entrega, no un detalle:
`CONVENCIONES.md`, **`CLAUDE.md`** (la entrada para quien trabaje con
Claude Code), **`.claude/`** con las cinco skills del proyecto
(`skills/`), el hook de formato (`hooks/`), el subagente que busca estado
duplicado (`agents/`) y la configuración que los conecta
(`settings.json`), y **`.agents/`** con la skill oficial de Flutter de pruebas de
widget, que está **como referencia y no se activa**: Claude Code solo lee
`.claude/skills/` (ver `.agents/skills/README.md`).
**`ios/` no está**: nunca se generó ni se probó en iPhone. Si hiciera
falta, se crea con `flutter create --platforms=ios .` y hay que repetir
lo de iOS que figura en las secciones siguientes (el `Info.plist` del
discador).

```bash
git clone https://github.com/RobertoVildoza/EcoRuta.git
cd EcoRuta
flutter pub get
flutter run
```

El repositorio es privado. Quien no tenga acceso recibe el proyecto en un
zip armado con:

```bash
git archive --format=zip -o ../EcoRuta_v2.zip HEAD
```

Eso exporta solo los archivos commiteados, así que el zip no incluye
`build/`, `.dart_tool/`, `android/key.properties` ni el keystore.

Para compilar en **release** hace falta `android/key.properties`, que no
está en el repo. Sin él, Gradle firma con la clave de debug; ya está
resuelto en `build.gradle.kts` y no hay que hacer nada (ver 3.19).

**Firebase.** Los reportes viven en Firestore, y el repositorio ya trae lo
que lo conecta: `lib/firebase_options.dart` y
`android/app/google-services.json` están commiteados (no los ignora
`.gitignore`), y el plugin de Gradle `com.google.gms.google-services`
está en `android/settings.gradle.kts` y en `android/app/build.gradle.kts`.
Quien clona el repositorio no tiene que configurar nada: `flutter pub get`
y `flutter run` alcanzan, y la app habla con ese proyecto de Firebase.
Para usar otro proyecto de Firebase: `flutterfire configure`, que
regenera los dos archivos.

Las dependencias ya están en el `pubspec.yaml`, así que `flutter pub get`
alcanza: `shared_preferences`, `sqflite`, `path` y `connectivity_plus`
de la 3.0, más `flutter_map`, `latlong2` y `geolocator` de la 4.0, y
`sqflite_common_ffi` para las pruebas. Después se sumaron `image_picker`
e `image` (la foto), `http` (la calle, vía Nominatim),
`flutter_local_notifications` (los avisos), `workmanager` (la tarea en
segundo plano) y, de la 6.0, `firebase_core` y `cloud_firestore` (los
reportes, en Firestore).

`flutter_local_notifications` está **fijada en la 22.3.1**, sin `^`: la
23.x pide `compileSdk` 37 y Android Gradle Plugin 9.1.1, y este proyecto
usa 36 y 9.1.0. Subir la versión obliga a tocar la cadena de
herramientas; mientras no se decida eso, se queda donde anda.

A diferencia de las de la 3.0, **las nuevas sí necesitan tocar el
`AndroidManifest.xml`**: internet para que el mapa descargue sus
imágenes, ubicación para el GPS y el permiso de notificaciones. En
`android/` ya están puestos, igual que el *core library desugaring* que
piden los avisos en `android/app/build.gradle.kts`. Las secciones que
siguen los explican, por si hay que rehacer la plataforma.

Antes de entregar:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Vale la pena correrlo también en el navegador (`flutter run -d chrome`) y
achicar la ventana: ahí se ve el cambio de navegación en los 600 px y el
botón del 911 reemplazado por el número, porque en la web no hay
discador.

### Permiso para abrir el discador (botón del 911)

`url_launcher` necesita que cada plataforma declare que la app va a
consultar el esquema `tel:`. Sin esto, `launchUrl` falla en release
aunque el código esté bien.

En `android/app/src/main/AndroidManifest.xml`, **fuera** de
`<application>`, como hijo directo de `<manifest>`:

```xml
<queries>
  <intent>
    <action android:name="android.intent.action.VIEW" />
    <data android:scheme="tel" />
  </intent>
</queries>
```

En `ios/Runner/Info.plist`:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
  <string>tel</string>
</array>
```

### Permisos del mapa y del GPS

En `android/app/src/main/AndroidManifest.xml`, como hijos directos de
`<manifest>`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
```

Tres aclaraciones que cuestan una tarde si no se saben:

- **`INTERNET` hay que declararlo aunque en depuración funcione sin él.**
  Flutter lo agrega solo al manifiesto de debug, no al de release. Sin
  esta línea el mapa se ve en blanco justo el día que se arma el APK
  para mostrar.
- **Van los dos permisos de ubicación, no solo el preciso.** Desde
  Android 12 el vecino puede elegir darle a la app la ubicación
  aproximada en lugar de la exacta, y si no se declara `COARSE` el
  sistema ni siquiera le ofrece esa opción: le queda elegir entre la
  precisa o nada.
- El nombre visible de la app se fija con `android:label` dentro de
  `<application>`.

---

## 2. Estructura

```
lib/
├── main.dart                     arma el árbol y crea todas las piezas
├── tarea_de_fondo.dart           el segundo punto de armado: la tarea en segundo plano
├── firebase_options.dart         generado por flutterfire configure
├── domain/                       Dart puro, sin Flutter
│   ├── models/
│   │   ├── reporte.dart              + aFila / desdeFila (SQLite)
│   │   ├── mensaje_de_push.dart      un push reducido a lo que la app necesita
│   │   ├── punto.dart                latitud/longitud + aFila/desdeFila
│   │   ├── borrador.dart             lo escrito y no enviado
│   │   └── metricas.dart             cálculo de las métricas
│   ├── politica_de_avisos.dart   QUÉ merece interrumpir
│   ├── distancia.dart            metros entre dos coordenadas
│   ├── procesamiento_de_foto.dart  achica y comprime la foto (corre en un isolate)
│   ├── deteccion_de_parecidos.dart  sealed: ya lo reportaste / otro vecino
│   └── eventos.dart              el bus: sealed class + broadcast
├── plataforma/                   lo que se PUEDE y lo que se DEBE
│   ├── capacidades.dart
│   └── politicas.dart
├── data/
│   ├── services/                 hablan con el "afuera", sin estado
│   │   ├── reporte_service.dart      abstracta + simulado; datos crudos; Stream de estados
│   │   ├── reporte_service_firestore.dart  el real: las colecciones de Firestore
│   │   ├── llamada_service.dart      abre el discador del teléfono
│   │   ├── notificaciones_service.dart  abstracta + flutter_local_notifications
│   │   ├── push_service.dart         abstracta + firebase_messaging + simulada
│   │   ├── tareas_service.dart       abstracta + workmanager
│   │   ├── conectividad_service.dart abstracta + connectivity_plus
│   │   ├── ubicacion_service.dart    abstracta + geolocator + simulada
│   │   ├── camara_service.dart       abstracta + image_picker + simulada
│   │   ├── geocodificacion_service.dart  abstracta + Nominatim + simulada
│   │   └── reloj.dart                la hora, inyectable
│   ├── preferencias/             clave-valor (shared_preferences)
│   │   └── preferencias.dart
│   ├── db/                       SQLite: todo el SQL vive acá
│   │   ├── base_ecoruta.dart         esquema y apertura
│   │   ├── reporte_dao.dart
│   │   └── punto_dao.dart
│   └── repositories/             la verdad de los datos + caché
│       ├── reporte_repository.dart
│       ├── reporte_repository_remoto.dart
│       └── subida_de_pendientes.dart  sube los pendientes de la base (la usa la tarea de fondo)
└── ui/
    ├── core/                     tema, medidas, formato, diálogos
    │   ├── estado_vacio.dart     el aviso de "no hay nada" (lo usan el mapa y Mis reportes)
    │   ├── mendoza.dart          dónde centrar el mapa y cuánto acercarlo
    │   └── foto_no_disponible.dart  lo que se dibuja si la foto no se puede leer
    ├── mapa/widgets/
    │   └── mapa_real.dart        flutter_map + los pines encima
    └── <funcionalidad>/
        ├── view_models/          ChangeNotifier, sin BuildContext
        └── widgets/              pantallas y widgets privados
```

Fuera de `lib/`, `assets/images/` tiene el logo en sus dos versiones y
el isotipo suelto; el ícono de la app vive en
`android/app/src/main/res/mipmap-*/`, en las cinco densidades que pide
Android.

La regla de dependencias apunta en un solo sentido:

```
Vista  →  ViewModel  →  Repositorio  →  Servicio  →  Modelo
```

Nadie mira hacia atrás. En concreto:

- **El modelo** (`Reporte`, `Punto`, `Metricas`) no importa
  `material.dart` ni ningún paquete: se prueba sin levantar pantalla.
- **Los servicios** no guardan estado. La caché vive en el repositorio.
- **Los repositorios** no se conocen entre sí.
- **Los ViewModel** no importan `material.dart` ni reciben
  `BuildContext`; solo `foundation.dart` por `ChangeNotifier`. La lista
  de reportes sale con `List.unmodifiable` y hay una prueba que lo
  verifica; la del mapa es una lista nueva que arma el filtro en cada
  lectura, así que tocarla no cambia nada adentro.
- **Las vistas** no crean sus dependencias: las reciben por constructor.

`ReporteRepository` es abstracto y tiene dos implementaciones: la que
usa la app, `ReporteRepositoryRemoto`, y `RepositorioFalso` en
`test/fakes.dart`. Por
eso las pruebas corren sin red y sin esperar los retardos.

---

## 3. Qué cambió respecto de la primera entrega

### 3.1 El botón del 911

Era la única observación de la defensa: cuando el reporte era un
accidente, el cartel decía "llamá al 911" y el vecino tenía que salir de
la app y marcar a mano.

Ahora, al elegir el tipo "Accidente o siniestro":

- aparece un cartel fijo (`_AvisoEmergencia`) con un botón rojo de ancho
  completo **Llamar al 911**;
- el mismo botón está en el diálogo de confirmación, así que se puede
  llamar sin cerrar nada.

Apretarlo abre el discador con el 911 ya cargado: el vecino solo toca
"llamar". El paquete `url_launcher` está encerrado en
`data/services/llamada_service.dart`, el único archivo que lo importa:

```dart
Future<bool> abrirDiscador(String numero) async {
  try {
    return await launchUrl(Uri(scheme: 'tel', path: numero));
  } catch (_) {
    return false;
  }
}
```

Devuelve un `bool` en vez de dejar salir la excepción: quién decide qué
mostrar es la vista, y el ViewModel no tiene que saber nada de
`url_launcher`. Si cambiamos de paquete, se toca un archivo.

### 3.2 Capacidades y políticas

Antes el número 911 era una constante en el servicio y el botón se
dibujaba siempre, incluso donde no hay discador. Ahora hay dos clases,
siguiendo el apunte:

| `plataforma/capacidades.dart` | lo que el dispositivo **puede** |
|---|---|
| `puedeLlamar` | hay discador (Android, iOS) |
| `puedeGuardarEnBase` | hay SQLite (Android, iOS, macOS; en la web no) |

| `plataforma/politicas.dart` | lo que la app **debe** |
|---|---|
| `numeroDeEmergencias` | `'911'`; cambia si la app sale del país |
| `avisoDeNoEmergencia` | el texto que aprobó Legal |

Ninguna pantalla pregunta "¿es Android?": le pregunta al ViewModel si se
puede llamar. Usan `defaultTargetPlatform` y `kIsWeb` y no
`Platform.isIOS`, porque `dart:io` no existe en la web y la app no
compilaría para el navegador.

Dónde se nota:

- en la web y en escritorio, el botón rojo se reemplaza por el número
  grande con "marcá el 911 desde tu teléfono";
- en Ajustes, los permisos dicen "Se pide al usar" solo donde el sistema
  realmente lo pide.

Las dos se prueban con las dos técnicas del apunte: falsos con
`implements` (`test/fakes.dart`) y `debugDefaultTargetPlatformOverride`
con `addTearDown` (`test/plataforma_test.dart`).

### 3.3 Carga asíncrona con los tres estados

`ReportesViewModel` y `MapaViewModel` usan
`EstadoCarga { cargando, exito, error }`:

```dart
Future<void> cargar() async {
  _estado = EstadoCarga.cargando;
  _avisar();
  try {
    _reportes = await _repositorio.obtenerReportes();
    _estado = EstadoCarga.exito;
  } catch (_) {
    _estado = EstadoCarga.error;
  } finally {
    _avisar();          // avisa siempre, pase lo que pase
  }
}
```

El `notifyListeners()` va **después** de cambiar el estado, y el
`finally` garantiza que la pantalla se entere incluso si el repositorio
explota. La vista muestra un `LinearProgressIndicator` mientras carga y
un cartel con botón **Reintentar** si falla.

`_avisar()` no es `notifyListeners()` directo: chequea una bandera
`_descartado` que se prende en `dispose()`, porque un temporizador
pendiente puede querer avisar cuando el ViewModel ya no existe.

### 3.4 Límite de espera, y los dos pedidos en paralelo

Dos agregados de la unidad 4:

**`timeout`** en el repositorio. Sin esto, con mala señal la pantalla se
queda cargando para siempre:

```dart
static const Duration limiteDeEspera = Duration(seconds: 6);

final crudos = await _service.obtenerReportes().timeout(limiteDeEspera);
```

Si se vence, lanza y el ViewModel pasa a estado de error, que es lo
mismo que hace cuando falla la red: para el vecino es la misma cosa, no
llegaron los datos.

**Los dos pedidos juntos.** El botón "Actualizar" antes no hacía nada,
porque la caché del repositorio seguía contestando lo mismo. Ahora hay
`refrescar()`, que tira la caché y vuelve a pedir todo:

```dart
// Reportes y puntos son de tipos distintos: acá va `.wait` sobre un
// record. `Future.wait` sobre una lista los trataría como un tipo común.
await (obtenerReportes(), obtenerPuntos()).wait;
```

y en `PrincipalScreen`, que es quien tiene el repositorio y los dos
ViewModels:

```dart
Future<void> _actualizarTodo() async {
  await widget.repositorio.refrescar();
  // Las dos devuelven Future<void>, así que alcanza con la lista.
  await Future.wait([_mapaViewModel.cargar(), _reportesViewModel.cargar()]);
}
```

Las dos formas están a propósito: `.wait` sobre un record cuando los
tipos son distintos, `Future.wait` sobre una lista cuando son iguales.
`dart:async` se importa en un solo archivo y solo por el `.wait` de los
records.

### 3.5 Ciclo de vida

- `MapaViewModel` tiene un `Timer.periodic` que refresca el texto "hace
  X min", y se cancela en `dispose()`. Lo mismo con el temporizador de
  la cola sin conexión en `ReportesViewModel`.
- Donde hay un `await` seguido de algo que toca la pantalla está el
  `if (!mounted) return;` o el `if (!context.mounted) return;`.
- `MetricasScreen` usa `initState` / `didUpdateWidget` / `dispose`: se
  suscribe al ViewModel con `addListener` en vez de `ListenableBuilder`
  porque **guarda** el resultado del cálculo, y así lo recalcula cuando
  cambian los reportes y no en cada build. Eso es lo que obliga a tener
  `didUpdateWidget`: si el padre le pasa otro ViewModel, hay que dejar
  de escuchar al viejo y escuchar al nuevo.
- `didChangeDependencies` no se usa, a propósito: sirve para cachear
  algo que viene de un `InheritedWidget` y acá no cacheamos nada así.
  Ponerlo sin motivo sería código muerto.

### 3.6 Diseño adaptativo

Todo medido sobre el **ancho de la ventana** y nunca sobre el tipo de
dispositivo: la app puede estar en una ventana chica de una pantalla
grande. Las medidas están en `ui/core/medidas.dart`.

- **Navegación**: `MediaQuery.sizeOf(context).width` y el breakpoint de
  600 px de Material 3. Menos de 600 → `NavigationBar` abajo; 600 o más
  → `NavigationRail` al costado. La lista de destinos se escribe una
  sola vez (`_destinos`) y cada widget la convierte a su tipo.
  `sizeOf` y no `MediaQuery.of` para que la pantalla se reconstruya solo
  cuando cambia el tamaño, y no cuando se abre el teclado.
- **`SafeArea`** envolviendo el **body** de cada Scaffold, no el
  Scaffold; y el riel, que en horizontal puede caer sobre el notch.
- **`ConstrainedBox`** con ancho máximo en las listas: en una ventana
  ancha las filas no se estiran de punta a punta.
- **`GridView.builder`** con `SliverGridDelegateWithMaxCrossAxisExtent`
  en las tarjetas de métricas: le damos el ancho máximo de cada tarjeta
  y Flutter calcula cuántas columnas entran.
- **`ListView.builder`** con `itemCount` / `itemBuilder` en la lista de
  reportes, que construye solo lo que se ve.
- **`PageStorageKey`** para no perder el scroll al cambiar de pestaña.
- El estado de qué pestaña está abierta vive arriba, en
  `PrincipalScreen`, para que al cruzar el breakpoint no se pierda.

Lo que **no** se hizo, también a propósito: nada decide el diseño por
orientación ni por "¿es tablet?", y la app no está bloqueada en
vertical. Es la lista de control del apunte de buenas prácticas.

### 3.7 Las métricas que pidió el municipio

De la segunda respuesta de la clienta: reportes por mes, porcentaje
resuelto, tiempo promedio de resolución por tipo y, si se puede, por
zona. Están en una pantalla nueva, desde el ícono de métricas en "Mis
reportes".

El cálculo vive en `domain/models/metricas.dart`, Dart puro, en una sola
pasada por la lista y con 8 pruebas. Dos decisiones:

- `promedioDeDias` es `double?` y no `0`: "todavía no se resolvió
  ninguno" y "se resuelven el mismo día" son cosas distintas, y el
  cartel lo dice.
- `porcentajeResuelto` con la lista vacía devuelve 0 y no una división
  por cero.

Para esto sirven los tres campos que se agregaron al modelo:

```dart
int? get diasHastaResolver {
  final DateTime? fin = fechaResolucion;
  if (fin == null) return null;
  return fin.difference(fechaAlta).inDays;
}
```

`zona` es `String` y no un `enum` a propósito: el municipio todavía no
definió el listado de zonas y un `enum` nos obligaría a tocar el código
con cada cambio. Los reportes sin zona usan `zonaSinDeterminar`.

### 3.8 Widgets de Material

`SegmentedButton` para alternar cortes vigentes y programados,
`LinearProgressIndicator` en el `bottom` del `AppBar` en vez de tapar la
pantalla, `MenuAnchor` en cada fila, `Badge` con la cantidad de
pendientes, `ExpansionTile` para agrupar por categoría,
`FloatingActionButton.extended` para reportar, `SwitchListTile` en
Ajustes y `AnimatedContainer` / `AnimatedSwitcher` (con `Key` distinta)
en las filas.

### 3.9 Textos que prometían de más

La app no guarda nada en el teléfono todavía. Donde los textos decían
otra cosa, ahora dicen la verdad:

- "Borrar mis reportes de este teléfono" → **"Vaciar la lista de
  reportes"**, con el subtítulo "esta versión todavía no guarda nada en
  el teléfono: la lista se arma cada vez que abrís la app".
- El estado pendiente decía "está guardado en tu teléfono" → "está en
  la cola de envío, esperando señal".

Si la profesora toca ese botón y reinicia la app, los reportes
reaparecen. Con el texto nuevo eso es lo que la app anuncia, no una
sorpresa.

### 3.10 Código limpio

Repasado contra el apunte de Effective Dart: sin prefijo `k`; constantes
en `lowerCamelCase`; booleanos como pregunta en positivo (`hayReportes`,
`estaResuelto`, `puedeLlamar`); getters sin `get`; cláusulas de guarda
arriba en vez de `if` anidados; parámetros con nombre; números con
nombre (`demoraDeEnvio`, `intervaloDelReloj`, `limiteDeEspera`,
`anchoDeRiel`); lo repetido extraído en **widgets** privados y no en
métodos que devuelven `Widget`; `///` para el *qué* y `//` para el *por
qué*; 80 columnas.

### 3.11 Persistencia: lo que ahora sobrevive a cerrar la app

Hasta la 2.0 todo vivía en memoria: al cerrar la app se perdía y los
datos de demostración volvían a aparecer. Era el punto 1 de "lo que
falta". La clase de persistencia da la regla para repartirlo, y es una
distinción, no una herramienta única: **no es lo mismo guardar un valor
suelto que una colección de registros con la misma forma**.

| Qué | Dónde | Por qué |
|---|---|---|
| El interruptor de avisos, si ya se vio la bienvenida, el borrador del formulario | `shared_preferences` | Son valores sueltos, chicos y de tipo simple |
| Los reportes y los puntos del mapa | `sqflite` | Son muchos registros con la misma forma, que se listan, se ordenan por fecha y se filtran por categoría |
| (nada todavía) | `flutter_secure_storage` | No hay secretos: reportar es anónimo y no hay login |

`lib/data/preferencias/preferencias.dart` concentra todo el acceso
clave-valor. Tres decisiones que vienen del apunte: las claves son
constantes (una clave mal tipeada no da error, simplemente lee `null`
para siempre), el valor por defecto está en un solo lugar —el
`?? false`— y la instancia llega por constructor, que es lo que permite
probarlo con un almacenamiento en memoria.

Usa `SharedPreferencesAsync` y no la API con caché. El motivo no es
estético: una tarea en segundo plano corre en **otro isolate**, cada
isolate tendría su propia caché y la app no se enteraría de lo que
escribió la tarea.

`lib/data/db/` tiene el esquema y los dos DAO. Todo el SQL vive ahí y en
ningún otro lado: ninguna pantalla ni ningún ViewModel escribe una
consulta. Las conversiones que SQLite obliga a hacer a mano están en el
modelo, en `aFila` y `desdeFila`:

- `DateTime` → `INTEGER` con `millisecondsSinceEpoch`.
- `EstadoReporte` → `TEXT` con el `name` del valor del enum.
- `bool` (el `programado` de un punto) → `INTEGER`, 1 y 0. SQLite no
  tiene booleanos.
- Al leer un `REAL`, `(fila['x'] as num).toDouble()` y no `as double`:
  un número sin decimales puede volver como `int` y `as double`
  lanzaría una excepción.

El id del reporte viaja siempre en `whereArgs` y nunca pegado adentro
del SQL. Es lo que separa una consulta de una puerta abierta a la
inyección SQL.

**Dónde se enchufa.** El DAO entra como una fuente de datos más detrás
de `ReporteRepository`, que ya era abstracto, así que ninguna pantalla
se enteró del cambio. `obtenerReportes()` mira primero lo que está en el
teléfono —es instantáneo y funciona sin señal— y solo va al servicio si
no hay nada guardado. `refrescar()` va derecho al municipio, que es
justamente lo que significa refrescar.

**Y lo que el municipio no conoce, no se pisa.** `refrescar()` trae la
lista del municipio y la guarda, pero antes se queda con los reportes
que ya estaban y que esa lista no trae: son los que cargó el vecino y
no subieron todavía, que mientras tanto no existen en ningún otro lado
que este teléfono.
Antes de eso, tocar Actualizar —o simplemente volver a la app, que
refresca sola— borraba de la base lo que el vecino acababa de cargar.
La lista no distingue un reporte del vecino de una copia vieja del
municipio, así que el criterio es prudente: lo que la
respuesta no trae, se conserva. Perder una copia vieja no cuesta nada;
perder lo que cargó el vecino, sí.

**Los DAO son opcionales a propósito.** En la web no hay sqflite, así
que ahí quedan en `null` y el repositorio funciona igual, solo que sin
guardar. Quién decide eso es `Capacidades.puedeGuardarEnBase`, en
`main.dart`: es una capacidad de la plataforma, no un `if (kIsWeb)`
suelto en el medio del código.

### 3.12 El seguimiento del reporte, con un Stream

En la 2.0, el cambio de estado lo disparaba un `Timer` que pasaba el
reporte a "recibido" y ahí se terminaba. Ahora el municipio lo va
moviendo por `en revisión`, `derivado` y `resuelto`, y la pantalla se
actualiza sola.

Es el caso de libro para distinguir un `Future` de un `Stream`:

- `enviarPendiente()` pregunta una vez y recibe **una** respuesta: que
  el reporte salió. El número lo asigna el municipio y llega después,
  con `refrescar()`. Eso es un `Future`.
- `seguirEstado()` no pregunta nada y recibe **muchas**, a medida que
  van ocurriendo. Eso es un `Stream`.

`ReporteService.seguirReporte` devuelve un `Stream` con el nombre crudo
de cada estado. En `ReporteServiceSimulado` es una función `async*` que
emite con `yield`; en `ReporteServiceFirestore` es `snapshots()` sobre
el documento del reporte, que emite el estado actual apenas uno se
suscribe y después cada cambio. El repositorio lo recorre con `await for`, lo convierte en `EstadoReporte`,
lo guarda en la caché y en la base, y recién ahí lo emite con `yield`.
El ViewModel se suscribe con `listen`, actualiza su lista y avisa.

Y la regla que no se puede olvidar: **toda suscripción que se abre, se
cancela**. Las de `ReportesViewModel` se guardan en una lista y se
cancelan en `dispose`. Si no, el Stream seguiría emitiendo y llamando a
`notifyListeners()` sobre un ViewModel que ya no existe.

### 3.13 Notificaciones

El interruptor de Ajustes era una preferencia local que no hacía nada.
Ahora se guarda y, cuando el vecino lo activa, es el momento de pedirle
el permiso al sistema. **Pedirlo ahí y no al abrir la app** es la buena
práctica: el vecino acaba de leer un texto que dice para qué sirve, así
que entiende qué gana. En iOS el cuadro aparece una sola vez.

Si el sistema lo niega, la app no se rompe ni insiste: lo dice en la
misma pantalla y recuerda que el estado de los reportes se sigue viendo
en "Mis reportes". La notificación es un extra.

La decisión de **qué** avisar vive aparte de **cómo** mostrarlo, en
`domain/politica_de_avisos.dart`. Es la misma distinción de capacidades
y políticas: que el teléfono pueda mostrar un aviso es una capacidad;
decidir cuándo conviene es una política de la app. Avisamos en
`derivado` y en `resuelto`, que es cuando algo cambió de verdad para el
vecino. No avisamos en `recibido` —lo acaba de cargar él— ni en
`en revisión`, que no le cambia nada. Una app que avisa de más termina
silenciada, y entonces el aviso que importaba también se pierde.

El **id** del aviso es el número que le dio el municipio o, mientras
no lo asignó, uno derivado del id del reporte. Como mostrar
otro con el mismo id reemplaza al anterior, la bandeja nunca se llena
con el historial completo de un mismo reporte. El **payload** es
`reporte:<id>`, y es lo que permite abrir la pantalla correcta cuando el
vecino lo toca en vez de la de inicio.

**Los avisos son reales**: `NotificacionesConPlugin` usa
`flutter_local_notifications` (fijada en la 22.3.1, ver la sección 1) y
muestra la notificación en la bandeja del sistema. La arma `main.dart`;
las pruebas usan un doble en `test/fakes.dart` que cumple el mismo contrato.

Dos cosas del plugin que conviene no olvidar. El canal ("Estado de tus
reportes") fija su sonido e importancia **al crearse**: cambiarlos
después en el código no tiene efecto, hay que desinstalar la app o usar
otro id de canal. Y al arrancar, antes de `runApp`, se le pregunta a
`getNotificationAppLaunchDetails()` si la app se abrió por un aviso y se
toma su payload: con la app cerrada, el callback de `initialize` llega
tarde, y por eso tocar un aviso en frío abre igual el detalle correcto.

El permiso del sistema lo guarda el sistema operativo, no la app: no hay
ninguna clave propia para copiarlo. Por eso `hayPermiso()` le pregunta al
sistema cada vez, y Ajustes lo vuelve a leer al cargar. Lo que la app sí
guarda es lo que quiere el vecino (`avisos_activados`); las dos cosas
pueden diferir, y esa diferencia es la que muestra el cartel de avisos
bloqueados.

### 3.14 Segundo plano

El modo offline de la 2.0 era un `Timer`: a los cuatro segundos el
reporte "recuperaba señal". Eso solo funciona con la app abierta, y el
caso real es el contrario: el vecino carga un reporte en un lugar sin
señal y cierra la app.

La forma correcta no es escuchar la conectividad sino **encargarle la
tarea al sistema** con una restricción: "cuando haya red, subí esto". El
sistema espera y la corre, aunque la app esté cerrada. Eso es lo que
hace `ServicioDeTareas.registrarEnvioDePendientes()`, que se llama en
`ReportesViewModel.agregar`.

Y la consecuencia de diseño, que es la parte importante: **el sistema no
garantiza cuándo corre**. En Android una tarea periódica no puede
repetirse más seguido que cada 15 minutos; en iOS decide el sistema y
puede ser una vez por día. Por eso la app no puede depender de eso para
mostrar datos frescos, y por eso existe lo de la sección siguiente.

**Esta parte también es real**, con `workmanager`: la tarea corre con la
app cerrada y sube los reportes pendientes. Lee de la base local los que
están en `pendiente`, los manda a Firestore y anota en la base que
quedaron `recibido`, para que la app lo vea al abrir
(`subirPendientes`, en `data/repositories/`). Además deja la hora en que
corrió, y Ajustes la muestra como "Última tarea en segundo plano".
Si algún reporte no sube, la tarea devuelve `false` y el reintento lo
hace el sistema: adentro no hay esperas ni reintentos propios, a
diferencia de la app, donde no hay nadie que reintente por nosotros.

Dos cosas a tener en cuenta. El `callbackDispatcher` (en
`lib/tarea_de_fondo.dart`) tiene que ser de **nivel superior** y estar anotado con `@pragma('vm:entry-point')`: el
sistema lo busca por nombre al arrancar la app sin pantalla, y sin la
anotación el compilador puede borrarlo en release, que es el error que
anda en debug y falla en release. Y la tarea corre en **otro isolate**,
así que no ve nada de la memoria de la app y lee todo del almacenamiento
—por eso usamos `SharedPreferencesAsync`, que no tiene caché—. Por lo
mismo arma de cero Firebase, la base y el servicio, y por eso
`tarea_de_fondo.dart` es el segundo punto de armado, junto con
`main.dart`. Y es **idempotente**: el documento se llama como el reporte,
así que subirlo dos veces no crea dos, y lo que ya subió queda anotado y
no se vuelve a subir si el sistema reintenta.

### 3.15 Eventos del sistema

Tres cosas que pasan fuera de la app y ahora la app escucha.

**El ciclo de vida.** No el del widget (`initState`, `dispose`) sino el
de la app entera. `PrincipalScreen` escucha `onResume` y refresca: es el
complemento de las tareas de fondo, porque como no se garantiza cuándo
corren, refrescar al volver es lo único que asegura que el vecino no
esté mirando datos de hace dos horas.

`NuevoReporteScreen` escucha `onHide` y guarda el borrador. El momento
es el correcto y no es casual: `onHide` llega **en todas las
plataformas** —en la web y en escritorio la app nunca llega a `paused`—
y, sobre todo, llega **antes** de que el sistema pueda cerrarla. No
existe un aviso confiable de cierre: cuando el vecino desliza la app
fuera de recientes, no corre ni una línea de Dart. Por eso lo que haya
que guardar se guarda al ocultarse, no al cerrarse.

**La conectividad.** `connectivity_plus`, con las dos cosas y por
motivos distintos: `checkConnectivity()` una vez al arrancar, porque el
Stream no dice cómo está la red ahora sino solo cuando *cambia* —si el
vecino abre la app ya en modo avión y nos quedamos con el Stream, la
franja no aparece nunca— y `onConnectivityChanged` después.

El texto de la franja es deliberadamente prudente: el plugin informa que
hay **red**, no que esa red llegue a internet. Un wifi de bar que pide
login cuenta como wifi. La franja informa; el manejo de errores de cada
pantalla es lo que de verdad protege.

**El bus de eventos.** Cuando el vecino carga un reporte, el mapa tiene
que mostrar un punto nuevo. Pero el mapa y "Mis reportes" tienen cada
uno su ViewModel y no se conocen, que es justamente lo que la
arquitectura en capas busca. `BusDeEventos` es un `StreamController`
**broadcast** —tiene que serlo: uno común admite un solo oyente— creado
una vez en `main.dart` e inyectado donde haga falta. Quien publica no
sabe quién escucha.

`EventoDeApp` es una clase `sealed`: el compilador sabe que no hay otros
tipos fuera de ese archivo, así que un `switch` sobre un evento tiene
que cubrir todos los casos y, si mañana se agrega uno, marca cada lugar
que se lo olvidó.

La advertencia del apunte vale igual: un bus global es cómodo, pero si
todo pasa por ahí se vuelve difícil seguir quién provoca qué. Acá lo
usamos para dos avisos que cruzan la app, y el estado de cada pantalla
sigue en su ViewModel.

### 3.16 El mapa real

Hasta la 3.0 el mapa era un dibujo: un rectángulo gris con unas líneas
blancas haciendo de calles, y los puntos ubicados con `x` / `y` de 0 a 1
sobre ese rectángulo. Ahora son las imágenes reales de OpenStreetMap.

**Por qué OpenStreetMap y no Google Maps.** Google Maps exige una cuenta
de facturación con tarjeta aunque el consumo entre en el cupo gratuito.
Para un trabajo de cátedra eso es un costo real y un trámite que no
aporta nada. OpenStreetMap no pide cuenta; a cambio pide dos cosas que
la app cumple: identificarse con `userAgentPackageName` para que la
fundación pueda cortarle el servicio a quien abuse, y mostrar la
atribución, que está abajo a la derecha del mapa.

**Lo que costó el cambio.** `Punto` pasó de `x` / `y` a `latitud` /
`longitud`, y como la tabla `puntos` ya existía en los teléfonos, el
cambio de esquema fue una **migración** real: `onUpgrade` con los pasos
en `if` separados, versión 2 a 3, probada en `test/migracion_test.dart`
contra un archivo temporal —no `inMemoryDatabasePath`, porque una base
en memoria arranca de cero en cada apertura y entonces no hay nada que
migrar—.

**Lo que no costó nada.** Ninguna pantalla se enteró. El ViewModel, el
repositorio y los DAO quedaron igual: lo único que cambió fue el widget
que dibuja. Y dos archivos **desaparecieron enteros**: `area_mapa.dart`,
que tenía la cuenta de coordenada a píxel, y `mapa_simulado.dart`, que
dibujaba las calles. Esa cuenta ahora la hace la librería. Que la
conversión se pudiera borrar de un solo archivo es la prueba de que
estaba bien aislada.

### 3.17 La ubicación del vecino

El formulario tiene un botón de "usar mi ubicación" que toma la posición
del GPS con `geolocator`.

**Los seis finales posibles, modelados.** Pedirle la ubicación a un
teléfono es la operación con más formas de salir mal de toda la app, así
que `ResultadoDeUbicacion` es una clase `sealed` y cada final es un tipo:

| Resultado | Cuándo |
|---|---|
| `UbicacionObtenida` | salió bien, con latitud y longitud |
| `GpsApagado` | el vecino tiene la ubicación apagada en el teléfono |
| `PermisoNegado` | dijo que no, pero se le puede volver a preguntar |
| `PermisoNegadoParaSiempre` | dijo que no de forma definitiva |
| `UbicacionTardoDemasiado` | no contestó en 8 segundos |
| `NoSePudoUbicar` | falló por algo que no previmos |

Que sea `sealed` no es decoración: el `switch` del ViewModel **tiene que
cubrir los seis**, y el compilador lo verifica. Cuando agregamos el
sexto, el analizador marcó solo el lugar que faltaba contemplar.

**Por qué están separados `GpsApagado` y `PermisoNegado`.** Porque son
dos problemas distintos con dos arreglos distintos, y un único mensaje
de "no se pudo" dejaría al vecino sin saber cuál de los dos tocar. Hay
una prueba que verifica que **los cinco mensajes de error son diferentes
entre sí**.

**Por qué existe `NoSePudoUbicar`.** Del otro lado hay un plugin que
habla con el sistema operativo y puede fallar por motivos que no están
en la lista. Sin ese caso habría que mentir y devolver uno de los otros,
y el vecino leería un mensaje que no tiene nada que ver con lo que le
pasó.

**El permiso se pide en contexto**, cuando el vecino toca un botón que
dice para qué sirve, y no al abrir la app. Y para el "no" definitivo
—después del cual Android ya no vuelve a mostrar el cuadro— la pantalla
ofrece abrir los ajustes del sistema, que es lo único que queda.

**La dirección.** Si el vecino no escribió nada, la coordenada se usa
como dirección: `-32.890200, -68.846200`, y aparece en el acto. En
paralelo sale un pedido de **geocodificación inversa** a Nominatim
(OpenStreetMap, con el paquete `http`, un `User-Agent` propio porque lo
exige la licencia y 5 segundos de plazo), y si contesta con una calle
—"Calle Lavalle 450"— reemplaza a la coordenada. Solo si el vecino no
escribió nada en el medio: lo suyo nunca se pisa. Si la consulta falla,
vence o no hay red, queda la coordenada y el formulario no se entera. La
coordenada igual es el dato más útil de los dos, porque con ella la
cuadrilla llega al lugar exacto. Si el vecino escribió una referencia, la
suya gana y la coordenada viaja aparte en el reporte.

**La coordenada se ve siempre.** Al campo de dirección solo entra si
estaba vacío —lo que el vecino sabe del lugar vale más que un par de
números—, así que el bloque de ubicación la muestra además debajo de
"Tomamos tu ubicación". Sin eso, quien ya había escrito una referencia
no tenía dónde ver qué se había tomado.

**Probado sin GPS.** `UbicacionFalsa` devuelve el resultado que la
prueba le indique, así que los cinco finales malos se verifican en
`flutter test`. Con el plugin real harían falta un teléfono con el GPS
apagado, otro con el permiso negado para siempre y un tercero bajo
techo.

### 3.18 El control de privacidad

Ajustes tiene dos interruptores, "Usar la cámara" y "Usar la
ubicación". **Los dos arrancan apagados.** El valor por defecto se
decide en un solo lugar de `Preferencias`, con `?? false`: mientras el
vecino no diga que sí, la app no usa ni la cámara ni la ubicación. Es la
misma lección del interruptor de avisos de la sección 8, que aparecía
encendido sin que nadie lo hubiera pedido.

**La autorización se pide en contexto.** Con el interruptor apagado, el
botón de la foto y el de "Usar mi ubicación" no hacen nada a ciegas:
abren un diálogo —"¿Permitir que EcoRuta use la cámara?"— con *Permitir*
y *Ahora no*, justo cuando el vecino acaba de tocar el botón y entiende
para qué sirve. Si acepta, se guarda la preferencia y se sigue con lo
que estaba haciendo sin irse a otra pantalla; el diálogo aclara que se
puede cambiar después en Ajustes. Si dice *Ahora no*, no pasa nada: la
foto es opcional. Como el ViewModel no tiene
`BuildContext`, el que pregunta es la pantalla; el ViewModel solo expone
si está habilitada y guarda la respuesta.

Esto es una preferencia **de la app**, no el permiso del sistema. Son
dos preguntas distintas y la segunda, si hace falta, viene después: el
cuadro de Android sale recién al sacar la foto o al pedir la ubicación.
Y como Ajustes vive en un `IndexedStack` y lee las preferencias una sola
vez, cuando el vecino autoriza desde el formulario se lo avisa por el
bus (`PrivacidadCambio`), para que el interruptor no quede apagado con
la preferencia ya encendida. "Restablecer la app" apaga los dos de
nuevo.

**Por qué no declaramos `CAMERA` en el manifiesto, aunque usemos la
cámara.** `image_picker` no abre la cámara: le pide a la aplicación de
cámara del teléfono que saque la foto y recibe el archivo. Quien toca el
hardware es esa aplicación, no la nuestra, así que no necesitamos el
permiso. Y declararlo sería peor que no tenerlo: según la documentación
del plugin, una app que declara `CAMERA` en el manifiesto tiene que
tenerlo concedido en tiempo de ejecución para lanzar la cámara, y sin él
el pedido falla. Es lo contrario de lo que pasa con la ubicación y los
avisos, que sí van declarados (`ACCESS_FINE_LOCATION`,
`ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`): ahí el sistema ni
siquiera muestra el cuadro si falta la línea.

### 3.19 La build de release firmada

Un APK de release se firma con una clave, y esa clave es la identidad de
la app: quien la tenga puede publicar actualizaciones, y quien la
pierda no puede. Por eso:

- **El keystore (`.jks`) vive fuera del repo**, en una carpeta de la
  máquina que arma el APK. `.gitignore` además lo cubre por si alguien
  lo copia adentro (`*.jks`, `*.keystore`).
- **`android/key.properties` está ignorado.** Es el archivo con la ruta
  al keystore, el alias y las dos contraseñas, y es lo único que lee
  `build.gradle.kts` para armar la firma de release.
- **Sin `key.properties` la build no se rompe.** Quien clone el repo
  puede correr `flutter run --release`: sin el archivo no se arma la
  firma de release y se usa la de debug.

Los tamaños, medidos sobre los APK de `build/app/outputs/flutter-apk/`:

| APK | Tamaño |
|---|---|
| Universal (`flutter build apk`) | 59,0 MB |
| `armeabi-v7a` | 19,4 MB |
| `arm64-v8a` | 21,5 MB |
| `x86_64` | 22,9 MB |

El universal es casi tres veces más grande porque lleva las bibliotecas
nativas de las tres arquitecturas, y cada teléfono usa solo una. Con
`flutter build apk --split-per-abi` sale un APK por arquitectura; el que
corresponde a un teléfono actual, como el S24, es el de `arm64-v8a`.

### 3.20 El backend: Firestore

Hasta la 5.0 el único servicio era el simulado. En la 6.0 hay uno real,
y esta sección cuenta cómo está armado.

**Una clase abstracta, dos implementaciones.** `ReporteService` ya era
la frontera: el repositorio lo recibe por constructor y no sabe qué hay
del otro lado. La 6.0 lo deja como clase abstracta con
`ReporteServiceSimulado` (datos fijos y demoras, para correr sin backend) y
`ReporteServiceFirestore` (el real). Cambiar de uno a otro no tocó el
repositorio ni ningún ViewModel por tres motivos. El repositorio importa
solo `reporte_service.dart`, nunca una implementación. Los dos servicios
devuelven lo mismo: mapas con la forma del JSON, con `fecha_alta` como
texto y `estado` con el nombre del enum. Y quien elige cuál se usa es
quien arma la app: una línea en `main.dart` (`ReporteServiceFirestore()`)
y otra en `tarea_de_fondo.dart`.

**Dos colecciones.**

- `reportes`: un documento por reporte. Trae `titulo`, `direccion`,
  `categoria`, `fecha_alta`, `zona`, `latitud`, `longitud`,
  `descripcion` y `motivo_baja`, que son los que escribe el vecino, y
  `estado`, `numero` y `fecha_resolucion`, que son del municipio.
- `puntos`: los del mapa. Cada documento trae `tipo`, `titulo`,
  `detalle`, `latitud`, `longitud` y `programado`. La app los **lee** y
  nunca los escribe: la colección la carga el municipio. Los datos de hoy
  los cargué a mano en la consola de Firestore, para la demostración.

**El id del documento es el id del reporte.** No lo genera Firestore. Así
el vecino y el municipio hablan del mismo documento, y reenviar un
reporte lo pisa en lugar de duplicarlo. Es lo que vuelve seguro que la
tarea de fondo se reintente. Al leer, el id del documento manda sobre
cualquier `id` que venga adentro: si no, el repositorio podría duplicar
reportes sin que se note.

**La foto no viaja.** `aJson` no la incluye. Un documento de Firestore
admite 1 MiB como máximo, y cada lectura de la lista bajaría todas las
fotos cuando la lista solo necesita texto. La foto se queda en el
teléfono: el servidor no la tiene.

**La escritura es con `SetOptions(merge: true)` y manda solo lo del
vecino.** Nunca manda `estado`, `numero` ni `fecha_resolucion`. Con
`merge`, un campo que se manda se pisa. Entonces, si el reporte ya lo
había movido el municipio y la app lo reenviaba entero (por ejemplo,
porque la tarea de fondo reintentó), le devolvía el estado a
"pendiente" y le borraba el número y la fecha. Al no mandarlos, un
reenvío no pisa nada. Y como el documento todavía no tiene `estado`
cuando lo crea el vecino, al leerlo se completa: que exista ya significa
"recibido" y sin número. Además, escribir con `merge` no obliga a leer
antes, y esa lectura previa fallaba con `unavailable` cuando el cliente
de Firestore se creía sin red.

**El seguimiento es `snapshots()`.** `seguirReporte` se suscribe al
documento del reporte y Firestore emite el estado actual apenas uno se
suscribe, y después cada vez que el documento cambia en el servidor. Es
un `Stream` de verdad, no un `Timer` que pregunta. El primer dato no se
descarta: si el municipio movió el reporte con la app cerrada, es
justamente el cambio que el vecino tiene que ver. Lo único que se filtra
es la repetición, porque un cambio en otro campo despierta el `Stream`
sin que el estado haya cambiado. No lleva `timeout`, porque un reporte
puede pasar días en el mismo estado. Y no lanza: si la base falla, el
`Stream` termina y el vecino conserva el último estado que vio.

**Las reglas de seguridad.** Lo que protege la base son las reglas, no
esconder `google-services.json`. Los datos que trae ese archivo y
`lib/firebase_options.dart` (el identificador del proyecto y una clave
de API) no dan acceso por sí solos: identifican el proyecto, y las reglas
deciden qué puede hacer cada pedido. Por eso los dos archivos están
commiteados. Las reglas están en `firestore.rules`, referenciado desde
`firebase.json`, y son las mismas que están publicadas en la consola:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /reportes/{id} {
      allow read: if true;
      allow create: if true;
      allow update: if request.resource.data.get('estado', null)
                    == resource.data.get('estado', null)
                 && request.resource.data.get('numero', null)
                    == resource.data.get('numero', null);
      allow delete: if false;
    }
    match /puntos/{id} {
      allow read: if true;
      allow write: if false;
    }
    match /{document=**} { allow read, write: if false; }
  }
}
```

Bloque por bloque:

- **`reportes`, leer y crear: abiertos.** El vecino reporta sin cuenta:
  la app no tiene login, así que no hay a quién exigirle nada. Y leer
  está abierto porque el mapa y la lista traen todos los reportes.
- **`reportes`, actualizar.** Se permite solo si el `estado` y el
  `numero` del documento que resulta son iguales a los que ya tenía. Se
  leen con `get` y `null` por defecto, no con `.estado`, porque el
  documento recién creado todavía no tiene esos campos: la app no los
  escribe, los pone el municipio. Leer un campo que no existe es un
  error, y en las reglas un error deniega: sin el valor por defecto,
  reenviar un reporte que el municipio no tocó daba `permission-denied`.
  Hace falta en los dos lados: con `merge`, el documento que resulta
  tampoco tiene el campo si lo que se guarda no lo trae. Con `null` de
  los dos lados la comparación da igual y se permite. Y si alguien manda
  un `estado` donde el documento no tenía ninguno, no da igual y se
  rechaza. Eso
  garantiza que la app no puede cambiar lo que decide el municipio. Es la
  misma idea que el `merge` sin esos campos, pero del lado del servidor:
  el `merge` es una promesa de mi código, y la regla es lo que se cumple
  aunque otro cliente mande otra cosa.
- **`reportes`, borrar: cerrado.** Un reporte no se borra desde la app,
  y como la configuración del cliente es pública, tampoco desde ningún
  otro cliente.
- **`puntos`: solo lectura.** La colección la cargué yo a mano en la
  consola, y nadie la escribe desde la app. Que escribir esté cerrado
  evita que un cliente cualquiera agregue o mueva puntos del mapa.
- **La última línea** cierra todo lo demás. Cualquier colección que no
  nombre un bloque de arriba no se puede ni leer ni escribir. Firestore
  ya niega lo que ninguna regla permite, así que la línea no cambia el
  resultado: deja escrito que lo cerrado es a propósito.

**Lo que estas reglas no cubren.** Hay que decirlo claro:

- Como `create` está abierto, **cualquiera con la configuración del
  cliente puede crear reportes**, tantos como quiera, con cualquier
  contenido. Y la configuración está en el repositorio y en el APK.
- `create` ni siquiera mira `estado` ni `numero`: un reporte creado por
  fuera de la app puede nacer ya "resuelto".
- La condición del `update` protege `estado` y `numero`, pero no
  `fecha_resolucion` ni el resto de los campos: quien conozca el id de un
  reporte puede reescribirle el título o la dirección.
- Leer está abierto: cualquiera puede bajar todos los reportes, con su
  dirección y su ubicación.

La defensa real sería **App Check** (que solo la app firmada pueda
hablar con la base) o **autenticación anónima** (para atar cada reporte a
un usuario y poder limitarlos). **No está hecho.** Para un MVP con datos
de prueba es una decisión razonable; para publicarlo no.

**Un reporte sin red, de punta a punta.**

1. El vecino carga el reporte. Nace `pendiente` y sin número, y se guarda
   en la base local.
2. `ReportesViewModel.agregar` le encarga al sistema que lo suba: una
   tarea de `workmanager` con la restricción `NetworkType.connected`, es
   decir, "cuando haya red". Si ya hay una esperando no se encola otra.
3. Con la app abierta, la app lo intenta a los pocos segundos, cuando
   vuelve la red y al cargar la lista. Antes de mandar, el repositorio
   pregunta si hay red. No es un detalle: sin red Firestore **no falla**,
   deja la escritura en cola y la da por buena, y el reporte nunca se
   vería "pendiente de envío". Por eso se pregunta antes, y sin red el
   envío falla y el reporte sigue pendiente.
4. Con la app cerrada, el sistema despierta la tarea cuando hay red.
   Corre `subirPendientes`: lee de la base los que están `pendiente`,
   los manda a Firestore y anota `recibido` en la base, para que la app
   lo vea al abrir.
5. Si algún reporte no sube, la tarea devuelve `false`. Es la señal con
   la que `workmanager` le avisa al sistema que no terminó, y el sistema
   la vuelve a programar. Adentro no hay esperas ni reintentos propios:
   reintentar es trabajo del sistema, que sabe cuándo conviene.

`lib/tarea_de_fondo.dart` es una **segunda raíz de composición**. La tarea
corre en otro isolate, que arranca de cero y no comparte nada con la
app: ni la memoria, ni los objetos que armó `main.dart`. Alguien tiene
que construirle sus propias piezas (Firebase, la base, el DAO y el
servicio), y ese alguien es ese archivo. Es el único lugar, además de
`main.dart`, donde se arman cosas.

### 3.21 Push

Un aviso **push** lo manda un servidor y llega aunque la app no haya
visto nada; el aviso local de 3.13, en cambio, lo decide la app cuando
nota que un reporte cambió. Los dos conviven.

- **Suscripción.** Se usa `firebase_messaging`. El interruptor de avisos
  de Ajustes es la única llave: al encenderlo la app se suscribe al topic
  `reportes` y al apagarlo se desuscribe (`aplicarAvisosAlPush`). Un topic
  es un buzón compartido: el municipio escribe una vez y le llega a todos
  los teléfonos suscriptos, así que la app no guarda ninguna lista. La
  suscripción no espera al permiso del sistema y un fallo (sin red, sin
  Google Play Services) no apaga el interruptor.
- **Reconciliación al arrancar.** La suscripción vive en el servidor de
  Firebase y la preferencia en el teléfono, y pueden quedar distintas: el
  vecino que activó los avisos antes de que existiera el push, o un pedido
  que falló sin red. `reconciliarPush` vuelve a aplicar la preferencia en
  cada arranque. "Restablecer la app" también desuscribe.
- **Quién lo muestra.** Los mensajes son de tipo *notification*. Con la
  app en segundo plano o cerrada los muestra **el sistema**, sin código
  nuestro. Con la app abierta no los muestra nadie, y entonces los muestra
  **nuestro servicio de notificaciones** (`PrincipalScreen` escucha
  `recibidos`).
- **El toque.** El mensaje trae en sus datos el campo `reporteId`. Tocarlo
  abre ese reporte por el mismo camino que los avisos locales: el payload
  `reporte:<id>` y `PoliticaDeAvisos`. Si no trae `reporteId`, solo abre
  la app. Con la app cerrada, el mensaje que la arrancó se entrega recién
  cuando alguien empieza a escuchar `abiertos`.
- **Canal por defecto.** El `AndroidManifest.xml` declara el meta-data
  `com.google.firebase.messaging.default_notification_channel_id` apuntando
  a `estado_reportes`, el canal que ya crean los avisos locales. Sin eso,
  el sistema muestra los push en un canal genérico de Firebase.
- **Qué se probó.** En un teléfono, con mensajes mandados desde la consola
  de Firebase al topic `reportes`, en los cuatro estados: primer plano,
  segundo plano, toque con la app atrás y toque con la app cerrada. Las
  pruebas automáticas (`push_test.dart`, `push_mensajes_test.dart`) cubren
  lo que se puede sin red, con `PushSimulado`.
- **Limitación conocida.** Un push y un aviso local del mismo cambio usan
  ids de notificación distintos (el del push sale del id del reporte y el
  local, del número que asigna el municipio), así que con la app abierta
  podrían aparecer los dos.

---

## 4. Cobertura de los apuntes

| Unidad | Apunte | Dónde está en la app |
|---|---|---|
| 1 | Widgets, Scaffold, composición | todas las pantallas; callbacks hijo → padre en `ReporteFila` |
| 1 | StatefulWidget, setState, TextEditingController | `nuevo_reporte_screen.dart` |
| 1 | Navigator | detalle, nuevo reporte y métricas con `push` / `pop` |
| 2 | Material Widgets | 3.8 |
| 2 | Layout, listas y grillas | `ListView.builder`, `GridView.builder`, `Wrap`, `Expanded` |
| 2 | Scrolling | `ListView`, `SingleChildScrollView`, `PageStorageKey` |
| 2 | Ciclo de vida y animaciones | 3.5 y 3.8 |
| 2 | pubspec y multiplataforma | `pubspec.yaml`, más el `<queries>` y el `Info.plist` de la sección 1 |
| 2 | ViewModel con ChangeNotifier | los tres ViewModels |
| 2 | Adaptativo y buenas prácticas | 3.6 |
| 2 | Arquitectura en capas | sección 2 |
| 3 | Código limpio | 3.10 |
| 3 | Refactoring | la v3 entera es el refactor de la v1; en la v4, `area_mapa.dart` y `mapa_simulado.dart` se borraron enteros al entrar el mapa real (3.16) |
| 3 | Capacidades y políticas | 3.2 |
| 4 | Future y async/await | 3.3 y 3.4 |
| 4 | Streams e isolates | 3.12 y 3.15 (el bus); el isolate, en `camara_service.dart` (la foto) |
| 5 | Notificaciones | 3.13 |
| 5 | Segundo plano | 3.14 |
| 5 | Persistencia | 3.11 |
| 5 | Eventos del sistema | 3.15 |
| — | Mapa real y ubicación | 3.16 y 3.17 (fuera de los apuntes, pedido del MVP) |

Lo que no se usó de los apuntes, y por qué:

- **`FutureBuilder` y `StreamBuilder`.** El estado asíncrono vive en los
  ViewModels con `EstadoCarga`, que es lo que recomiendan los dos
  apuntes para pantallas con lógica.
- **Isolates, salvo uno.** Casi nada es cálculo pesado: lo que tarda son
  esperas —la red, el disco— y para eso el `await` ya deja libre el
  hilo. La excepción es la foto: achicarla y comprimirla sí es cuenta
  pura y, en un teléfono, trabaría la pantalla. Eso corre con `compute`
  en `camara_service.dart` (en la web, donde no hay isolates, corre en el
  mismo hilo). Para lo demás, usar un isolate sería pagar el costo de
  crear uno y copiar los datos sin ganar nada. Si algún día las métricas
  se calculan sobre miles de reportes, ahí también entraría uno.
- **`CustomScrollView`** con slivers: ninguna pantalla lo necesita.
- **`didChangeDependencies`**: ver 3.5.

---

## 5. Pruebas

```
test/reporte_test.dart                  el modelo, Dart puro
test/metricas_test.dart                 el cálculo de las métricas
test/formato_test.dart                  las funciones de formato
test/plataforma_test.dart               capacidades y políticas
test/reporte_repository_test.dart       caché y refrescar
test/reportes_viewmodel_test.dart       los tres estados y los comandos
test/nuevo_reporte_viewmodel_test.dart  validación, 911 y crearReporte
test/preferencias_test.dart             clave-valor y el borrador
test/reporte_dao_test.dart              la base local, con sqflite ffi
test/repositorio_con_base_test.dart     el repositorio con la base enchufada
test/seguimiento_test.dart              el Stream de estados
test/avisos_test.dart                   la política de avisos y Ajustes
test/eventos_test.dart                  el bus y la conectividad
test/migracion_test.dart                onUpgrade, de la versión 1 a la 4
test/distancia_test.dart                metros entre dos coordenadas
test/parecidos_test.dart                duplicados y enfriamiento
test/ubicacion_test.dart                los finales del GPS
test/foto_test.dart                     achicar y comprimir la foto
test/foto_persistida_test.dart          la foto en la base (BLOB) y en el reporte
test/privacidad_test.dart               cámara y ubicación apagadas hasta que el vecino decide
test/tareas_test.dart                   la marca y el resultado de la tarea en segundo plano
test/subida_de_pendientes_test.dart     la tarea sube los pendientes de la base, sin repetir
test/envio_test.dart                    sin red el reporte queda pendiente y se reintenta al volver
test/reporte_service_firestore_test.dart  lo que se escribe y lo que se lee de Firestore
test/geocodificacion_test.dart          Nominatim y la calle en el formulario
test/reportes_screen_test.dart          la lista, ya con pantalla
test/detalle_screen_test.dart           el detalle sigue al ViewModel
test/nuevo_reporte_screen_test.dart     el diálogo de privacidad del formulario
test/mapa_screen_test.dart              el mapa con puntos, sin puntos y con el filtro vacío
test/push_test.dart                     la suscripción al topic y el interruptor
test/push_mensajes_test.dart            reconciliar, mostrar y enrutar el toque
test/ajustes_screen_test.dart           la marca de la tarea en Ajustes
test/aviso_abre_detalle_test.dart       tocar un aviso abre el detalle
```

**300 pruebas en 33 archivos**, todas en verde.

Casi todas corren **sin red, sin emulador, sin esperas reales y sin
levantar pantalla**, y eso no es casualidad: cada pieza recibe sus
dependencias por constructor y en las pruebas se le pasan las falsas de
`test/fakes.dart`. Las que sí levantan una pantalla (las `*_screen_test`
y las del formulario y el aviso) usan `testWidgets`, que arma el árbol en
memoria, sin emulador. Tres casos valen la pena señalarlos:

- Las de la base usan `sqflite_common_ffi` con `inMemoryDatabasePath`:
  es la misma API de sqflite sobre la biblioteca nativa, corriendo en la
  PC. Funciona porque `abrirBaseEcoRuta` recibe la fábrica por
  parámetro.
- Las de preferencias usan `InMemorySharedPreferencesAsync`.
- La hora también es una dependencia: `RelojFijo` es lo que permite
  verificar que al resolverse se guarda la fecha, sin que el resultado
  dependa de cuándo se corra la prueba.

Y dos que prueban lo que más se olvida: que `dispose` cancela la
suscripción a la conectividad, y que al descartar un ViewModel se corta
el seguimiento. Sin eso, cada vez que se abre y se cierra una pantalla
queda un oyente más colgado.

Una más que vale la pena señalar, porque la escribimos después de que
fallara: `area_mapa_test.dart` comparaba un `double` con `==` y daba
`0.500000000000071` en lugar de `0.5`. No era un error del código sino
de la prueba, y se corrigió con `closeTo`. Es el mismo fenómeno del caso
del centavo del práctico de Refactoring: dos cuentas algebraicamente
iguales no dan lo mismo en punto flotante. Ese archivo ya no existe
—se fue con el mapa simulado— pero la lección quedó.

---

## 6. Lo que falta para el MVP

Lo que la 3.0 tachó de la lista anterior: la app ya **guarda** lo que
pasa, el modo offline ya no es un `Timer` sino una tarea encargada al
sistema, el interruptor de avisos ya hace algo, y la app ya se entera de
que el vecino volvió o se quedó sin señal.

Lo que tachó la 4.0: **el mapa real y el GPS**, que eran los puntos 2 y
3 de la lista de la 3.0. El mapa muestra las calles de Mendoza y los
reportes caen en la coordenada donde se los cargó. Después entraron
**la cámara**, **la geocodificación inversa** (la calle en lugar de la
coordenada), **los avisos** y **la tarea en segundo plano**, estos dos
con sus plugins de verdad.

Lo que tachó la 6.0: **el backend**, que era el punto 1 de la lista
anterior, y con él **la tarea de fondo que no subía nada**, que dependía
de él. Los reportes viven en Firestore y la tarea sube los pendientes.

Lo que tachó el push: **los avisos push** están implementados y probados
en un teléfono (ver 3.21). Hoy se disparan a mano desde la consola de
Firebase. Lo que falta es la **automatización**: que el aviso salga solo
cuando el municipio cambia el estado de un reporte. Eso necesita Cloud
Functions, que exige el plan pago de Firebase, y por eso queda afuera
del MVP.

Lo que queda, ordenado por lo que más pesa:

1. **La zona del reporte.** Los reportes nuevos nacen con
   `zonaSinDeterminar` y por eso las métricas por zona que pidió la
   clienta todavía no se calculan sobre lo que carga el vecino. Ahora
   que hay coordenada, se resuelve de dos formas: con los polígonos de
   las zonas del municipio, o con la geocodificación inversa, que ya
   está para la calle pero todavía no se usa para la zona.
2. **El límite de reportes por dispositivo**, que la clienta aprobó.
   Tiene que vivir en el servidor, porque un límite que vive solo en el
   teléfono se saltea reinstalando la app. La otra regla que aprobó, la detección de
   duplicados, **ya está**: `DetectorDeParecidos` avisa si el vecino
   repite un reporte suyo o si otro vecino ya cargó algo parecido a 120
   metros, y usa la distancia real entre coordenadas.
3. **El manual de marca** de la Secretaría de Comunicación, que nunca
   llegó. Mientras tanto la identidad es nuestra: logo, isotipo e ícono
   de la app, en la paleta que ya usábamos. Si algún día llega el
   manual, se reemplazan los archivos de `assets/images/` y las cinco
   densidades del ícono, y no hace falta tocar ni una línea de Dart.

Lo que **no** falta: no hay login porque reportar sin registrarse es una
decisión de producto que la clienta aprobó, no algo pendiente.

---

## 7. Convenciones

Lo que acordamos en el grupo, a partir del apunte de Código limpio y de
cómo ya venía escrito el proyecto. Vale para todo lo que se agregue de
acá en adelante.

### Idioma

El código va en español, igual que el dominio: `reporte`, `zona`,
`estaResuelto`. Las únicas palabras en inglés son las que impone Flutter
(`build`, `initState`, `dispose`, `context`, `onPressed`) y los nombres
de los paquetes. Lo que no se hace es mezclar: si una capa dice
`obtenerReportes`, no puede haber al lado un `fetchPuntos`.

### Archivos y carpetas

Archivos en `snake_case`, una clase pública por archivo y el archivo se
llama como ella: `reporte_fila.dart` tiene `ReporteFila`. Las carpetas
agrupan por funcionalidad (`ui/mapa/`, `ui/metricas/`) y adentro van
`view_models/` y `widgets/`.

### Cómo se llama cada pieza de una pantalla

- La pantalla completa termina en `Screen`: `MapaScreen`,
  `DetalleScreen`.
- Su ViewModel termina en `ViewModel` y lleva el mismo prefijo:
  `MapaViewModel`.
- Un widget que usa solo esa pantalla es privado y empieza con guion
  bajo: `_AvisoEmergencia`, `_PasoDeSeguimiento`.
- Un widget que se reutiliza es público y sin sufijo: `ReporteFila`.
- Los repositorios terminan en `Repository` y los servicios en
  `Service`, como los nombra el apunte de arquitectura en capas.

### Verbos

- `obtener…` para pedir datos, en repositorios y servicios.
- `cargar()` para el comando del ViewModel que trae datos y mueve el
  estado; `refrescar()` cuando además tira la caché.
- `crear…`, `enviar…`, `cancelar…` para lo que cambia algo.
- `abrir…` para lo que sale de la app: `abrirDiscador`.
- `_avisar()` para nuestro `notifyListeners()`.
- Los booleanos son una pregunta en positivo y arrancan con `hay`, `es`,
  `esta` o `puede`: `hayReportes`, `estaResuelto`, `puedeLlamar`. Nunca
  en negativo.
- Los callbacks que recibe un widget arrancan con `on`: `onReintentar`,
  `onConfirmar`.

### Formato

80 columnas, comillas simples y `const` donde el analizador lo pida. El
`analysis_options.yaml` es el de la cátedra. Antes de cada entrega:
`dart format .`, `flutter analyze` sin avisos y `flutter test` en verde.

### Dónde están escritas

Todo lo de esta sección también está en `CONVENCIONES.md`, en la raíz:
las mismas reglas sin la explicación, en la versión operativa —qué se
puede y qué no—. Salieron de lo que ya estaba escrito en este README; el
README sigue siendo el lugar donde se cuenta el porqué.

Las aplican cinco skills en `.claude/skills/`, una por tarea:
`antes-de-entregar` (los tres comandos y el recuento de pruebas),
`cambiar-reglas-de-firestore`, `criterio-de-comentarios`,
`escribir-una-prueba` y `revision-de-capas` (la arquitectura, que se
verifica con búsquedas).

Dos piezas más en `.claude/`, que no son skills: un **hook** en Dart
(`hooks/formatear_dart.dart`) que corre `dart format` sobre cada `.dart`
que Claude edita, y un **subagente** de solo lectura
(`agents/buscador-de-estado-duplicado.md`) que recorre `lib/` buscando
datos que viven en dos lugares y solo reporta (ver §8, "Estado
duplicado").

Además se probaron las skills oficiales del equipo de Flutter
(`flutter/agent-plugins`): se instalaron las 25 y se revisaron una por
una contra estas convenciones. **Quedó una sola**,
`flutter-add-widget-test`, en `.agents/skills/`, porque cubre las
pruebas de widgets, que no teníamos, y no choca con ninguna regla. Está
ahí **como referencia, no como skill activa**: Claude Code solo carga
skills desde `.claude/skills/`, así que esta nunca se dispara sola. De
ella salió el criterio de las pruebas de widget, y la que sí se activa es
`escribir-una-prueba`, que es nuestra y está escrita con nuestras
convenciones. Las
demás o contradecían lo nuestro —mandaban `mockito`, `provider`, `dart:io`
o un pedido HTTP sin `timeout`— o se superponían con una skill propia más
específica. El detalle, skill por skill, está en `.agents/skills/README.md`.

---

## 8. Nota de verificación

La versión 2.0 se compiló y se corrieron las pruebas: `flutter analyze`
sin avisos y las 52 pruebas en verde con Flutter 3.47 y Dart 3.13.

Hasta el práctico de Código limpio el proyecto solo se había revisado a
mano y con chequeos estáticos propios. La primera corrida real de
`flutter analyze` encontró dos errores en
`lib/ui/bienvenida/widgets/bienvenida_screen.dart`: un color llamado
`texto` que en `ui/core/tema.dart` se llama `textoOscuro`. Las 52
pruebas no lo detectaban porque ninguna abre la pantalla de bienvenida,
así que ese archivo nunca se compilaba al correr los tests. Está
corregido.

De ahí salió la regla que seguimos desde entonces y que también se
aplicó a esta versión: antes de cada entrega, los tres comandos en este
orden, y ninguno puede marcar nada.

```bash
dart format .
flutter analyze
flutter test
```

**La 4.0 es la primera versión que se ejecutó en un teléfono.** Hasta la
3.0 el proyecto se había verificado solo con `flutter analyze` y
`flutter test`, que no necesitan las carpetas de plataforma. La 4.0 se
corrió en un Samsung S24 con Android 16 y también en el navegador, con
`flutter analyze` sin avisos y las 149 pruebas en verde.

Correrla encontró cinco cosas que ninguna prueba detectaba:

- El interruptor de avisos de Ajustes **aparecía encendido sin que nunca
  se hubiera pedido el permiso**, porque el valor por defecto de la
  preferencia era `true`. La pantalla le decía al vecino que los avisos
  funcionaban cuando no llegaba ninguno. Se corrigió a `false`: así el
  interruptor dice la verdad y encenderlo es el gesto que dispara el
  pedido de permiso, que es además lo que pide el apunte.
- Al corregir eso aparecieron **cuatro pruebas que pasaban por el motivo
  equivocado**: guardaban `false` y después verificaban que se leyera
  `false`, que es exactamente lo que devolvería el código si la
  escritura no hubiera hecho nada. Se dieron vuelta para que arranquen
  de `true`.

- **Al actualizar desaparecían los reportes del vecino.** La lista del
  municipio reemplazaba la tabla entera, y lo que el vecino había
  cargado no venía en esa lista porque no hay servidor al que subirlo.
  Pasaba al tocar Actualizar y también solo, al volver a la app. Ver
  3.11.
- **El permiso de avisos no sobrevivía a cerrar la app**, porque el
  servicio simulado lo guardaba en una variable en memoria mientras la
  preferencia del vecino sí se guardaba en disco. Ver 3.13.
- **La coordenada tomada no se veía en ningún lado** si el vecino ya
  había escrito una dirección a mano, porque el único lugar donde se
  mostraba era ese campo. Ver 3.17.

Las cinco confirman lo que dice el apunte de Refactoring sobre las
redes de seguridad: una prueba en verde no garantiza que el
comportamiento sea el correcto, solo que no cambió. Las tres últimas
aparecieron usando la app en el teléfono, y las tres tienen ahora una
prueba que las fija.

### De cinco a veinte

La lista siguió creciendo: a las cinco de arriba se sumaron quince, y son
veinte (los dos errores de la bienvenida son de la 2.0 y no entran en
la cuenta). De los quince, ocho son anteriores a la 6.0, cinco
aparecieron con el backend, uno salió de una revisión hecha con un
subagente, después de la 6.0 (el quinto caso de estado duplicado, abajo),
y uno apareció después, al ver el mapa vacío con el backend real. Los textos y comentarios viejos que se
corrigieron en la 6.0 no están numerados: son más livianos y sumarlos
inflaría la lista. Se mencionan abajo como ejemplos. El número
importa menos que lo que muestra, porque los hallazgos **se repiten en
tres formas**, y contar esas formas sirve más que contar hallazgos.

**Estado duplicado, cinco veces.** Un mismo dato vivía en dos lugares y
uno de los dos quedaba viejo:

- **El permiso de avisos** estaba en una variable en memoria mientras la
  preferencia del vecino estaba en disco. Al reiniciar, cada uno decía
  una cosa distinta (ya contado arriba, ver 3.13). Con el plugin real la
  segunda copia desapareció: `hayPermiso()` le pregunta al sistema, que
  es la fuente de verdad, y no guarda nada.
- **El `PageStorageKey` del acordeón** de categorías chocaba con el
  scroll del menú de la fila: los dos leían el mismo casillero del
  `PageStorageBucket`, uno esperando un `double` y el otro encontrando el
  `bool` del acordeón. Se sacó la clave: qué categoría está abierta lo
  maneja solo `ReportesScreen`, con su `Set`.
- **Ajustes tenía su propia copia de las preferencias de privacidad.**
  Si el vecino autorizaba la cámara desde el formulario, Ajustes —que
  lee las preferencias una sola vez— seguía mostrando el interruptor
  apagado. Ver 3.18.
- **El detalle estaba congelado.** Recibía un `Reporte` por constructor,
  una copia del estado con que se había abierto, y seguía diciendo
  "pendiente" aunque el municipio ya lo hubiera movido. Ahora observa al
  ViewModel y muestra siempre la versión actual.
- **La fecha de resolución en el ViewModel.** Al pasar un reporte a
  resuelto con la app abierta, el repositorio guardaba `estado` y la fecha
  de resolución, pero `_alCambiarEstado` copiaba solo el estado. La lista
  del ViewModel quedaba sin fecha hasta la próxima carga: las métricas no
  contaban ese reporte en el tiempo promedio de resolución y el detalle
  mostraba la zona en vez de "resuelto en N días". Es el caso del detalle
  congelado, una capa más abajo. Ahora el ViewModel le pide la fecha al
  repositorio, que es quien la pone, y no la calcula con su reloj: eso
  habría sido una tercera copia. Tiene una prueba que se vio fallar con
  el arreglo revertido.

Tres de los cinco se arreglaron igual: **dejando una sola copia**. Los
otros dos son la excepción, y conviene decirlo. En el de Ajustes las dos
copias siguen existiendo, y lo que se hizo fue mantenerlas al día con un
evento en el bus. Funciona y tiene prueba, pero es el arreglo más frágil:
una tercera pantalla que cambie esas preferencias sin publicar el evento
vuelve a dejar una copia vieja. En el de la fecha pasa algo parecido: la
lista del ViewModel sigue siendo una copia, y se pone al día cuando llega
el cambio de estado. Un cambio que no pase por `seguirEstado` la deja
vieja hasta la próxima carga.

**Dos copias que quedan, a propósito.** Estos dos casos los marcó la
revisión y no se tocaron:

- **El punto que se agrega a mano al mapa** al crear un reporte
  (`_agregarPuntoDelVecino`) no sale del repositorio, y es deliberado: así
  el vecino ve su reporte sin esperar al refresco. El próximo `cargar()`
  lo reemplaza por lo que traiga Firestore.
- **Limitación conocida: la caché puede decir "pendiente" de más.** La
  tarea de fondo corre en otro isolate y escribe en la base; la caché en
  memoria del repositorio no se entera hasta el próximo `refrescar()`. Si
  la tarea ya subió el reporte, la app puede seguir mostrando
  "pendiente" hasta que el vecino actualice o vuelva a la app. Es benigno:
  el envío es idempotente (el id del reporte es el del documento y se
  escribe con `merge`), así que un reenvío no duplica nada. No se
  confirmó si WorkManager corre la tarea con la app abierta; si no lo
  hace, el caso no se da.

**"Ninguna prueba abría esa pantalla", dos veces:**

- **Los dos errores de la bienvenida en la 2.0**, al principio de esta
  sección: 52 pruebas en verde y ninguna abría la pantalla, así que el
  archivo ni se compilaba al correrlas.
- **La marca de la última tarea en segundo plano** en Ajustes. El
  ViewModel ya leía la marca, pero el widget que la dibuja nunca se
  agregó al árbol, y ni `flutter analyze` ni las 219 pruebas de ese
  momento lo notaron: ninguna abría Ajustes.

Es el mismo error en dos momentos distintos, y es la razón por la que
ahora hay pruebas de widget (`testWidgets`, ver la sección 5): un
ViewModel perfecto no prueba que alguien lo esté mostrando.

**"Decía una cosa y hacía otra", tres veces, más dos ejemplos.** Un texto o un comentario
describía lo que el código hacía en otro momento, y nadie lo releyó
cuando el código cambió. Un texto equivocado no rompe ninguna prueba:
hay que releerlo.

- **El interruptor de avisos** (ya contado arriba): la pantalla decía que
  los avisos funcionaban y no llegaba ninguno.
- **La fecha de resolución.** Un comentario de `_guardarEstado` decía que
  se guardaba una sola vez, cuando el reporte pasa a resuelto. El código
  la escribía con la hora del teléfono cada vez que llegaba un
  "resuelto", aunque el reporte ya tuviera una, así que la fecha podía
  cambiar sola. Ahora solo se escribe si el reporte todavía no tiene una.
- **Un comentario sobre la tarea de fondo.** En `_enviarPendiente`, el
  `catch` decía "la tarea de fondo lo reintenta cuando haya red". La
  tarea solo dejaba una marca con la hora: no subía nada. El comentario
  se corrigió para decir lo que pasaba, y la tarea pasó a subir los
  pendientes recién en la 6.0 (ver 3.14).

Tres ejemplos más livianos, que no cuento como hallazgos. El pie de
Ajustes y la franja del mapa decían "datos de demostración" cuando los
reportes ya eran reales y estaban en Firestore; ahora dicen "Reportes
reales, en un proyecto de Firebase de prueba" y "datos de Firestore". Y
el README presentaba la skill de `.agents/skills/` como si estuviera
activa, cuando Claude Code solo lee `.claude/skills/`: era un archivo de
referencia, y ahora el texto lo dice. Y
el comentario de `agregar` decía "la cola simula que recuperó señal",
que describía el temporizador de la 2.0, cuando el código ya preguntaba
por la red antes de enviar; se reescribió. En la 6.0 también se
corrigieron cosas del mismo tipo en el `pubspec.yaml`, la skill de
entrega y `CONVENCIONES.md` (una cuenta de pruebas vieja, "todavía no la
usa nadie", "el único archivo que arma la app"). Un texto equivocado no
rompe ninguna prueba: lo salva releerlo.

Ningún hallazgo está contado en dos formas. Hay dos pares cercanos que
conviene no confundir: el permiso de avisos (estado duplicado) y el
interruptor de avisos (decía una cosa y hacía otra) tocan el mismo tema,
pero son dos errores distintos, con dos arreglos distintos. Lo mismo la
fecha de resolución: el comentario que decía "una sola vez" era del
repositorio y de la forma "decía una cosa y hacía otra"; la fecha que el
ViewModel no copiaba es del ViewModel y es estado duplicado. Y el modo avión podría
leerse como "decía una cosa y hacía otra" (la franja decía "sin
conexión" y el estado seguía cambiando); lo dejé entre los otros porque
la causa era un servicio simulado, no un texto viejo.

**Los otros once, que no son de ninguna de las tres formas.** Tres están
en la lista de la 4.0: las cuatro pruebas que pasaban por el motivo
equivocado, los reportes del vecino que desaparecían al actualizar y la
coordenada que no se veía. Los demás:

- **La barra de navegación del sistema tapaba el botón de enviar** en
  tres pantallas. Se envolvió el `body` en `SafeArea`, no el `Scaffold`.
- **Tocar un aviso con la app cerrada no abría el detalle del
  reporte**, solo la pestaña: en el arranque en frío el toque llega
  antes que la lista de reportes. Ver
  3.13.
- **El `errorBuilder` que faltaba** en la vista previa de la foto, que
  se cuenta abajo.
- **En modo avión el reporte seguía cambiando de estado.** La franja de
  "sin conexión" sí es real, pero `ReporteService` genera los cambios con
  un temporizador local y nunca sale a la red, así que la falta de señal
  no los afecta. Es una limitación del servicio simulado, no de la
  arquitectura: cuando haya backend, el mismo Stream va a venir de la
  red y el modo avión lo va a cortar. Es el hallazgo que más dice sobre
  lo que todavía no era de verdad.

  **Cerrado en la 6.0.** El seguimiento ahora viene de Firestore, y el
  envío se decide antes de escribir: sin red falla y el reporte queda
  realmente `pendiente`. Se reintenta al volver la red, con la app
  abierta, o lo sube la tarea de fondo, con la app cerrada.
- **Los avisos dejaron de llegar al pasar a Firestore.** Eran dos causas
  distintas, y arreglar una no arreglaba la otra:
  - `ReportesViewModel` solo seguía a los reportes creados en la sesión.
    Uno que venía de la base cambiaba en el servidor y nadie lo
    escuchaba: el estado se veía al actualizar, pero el aviso nunca
    salía. Ahora `cargar` sigue a todos los que todavía pueden cambiar,
    salvo los resueltos y los pendientes, que no existen en el servidor.
  - `idDeAviso` devolvía `null` cuando el número era "—", que es lo que
    tiene un reporte hasta que el municipio le asigna uno, y el aviso se
    descartaba. Ahora, sin número, el id se deriva del id del reporte con
    un hash propio: no sirve `hashCode`, porque Dart no garantiza que dé
    lo mismo entre ejecuciones y el segundo aviso no reemplazaría al
    primero.
- **Cuatro `return` silenciosos.** En `_avisarSiCorresponde` había cuatro
  salidas sin ningún registro: sin servicio de avisos, un estado que la
  política no avisa, avisos apagados y el `null` de arriba. Cuando el
  aviso no salía, no quedaba rastro de por qué y hubo que rastrearlo a
  mano. Ahora cada salida deja un `debugPrint` con el id del reporte y el
  motivo. El cuarto desapareció con la segunda causa de arriba.
- **Las reglas de Firestore denegaban un reenvío legítimo.** La condición
  del `update` leía `resource.data.estado`, un campo que el documento
  recién creado no tiene: la app no lo escribe. En las reglas leer un
  campo inexistente es un error, y el error deniega. Un reporte que se
  reenvía sin que el municipio lo haya tocado, por ejemplo cuando la
  tarea de fondo reintenta, habría dado `permission-denied`. Este no
  salió de usar la app: salió de leer las reglas y preguntarse en qué
  estado está el documento la segunda vez. La corrección es leer con
  `get('estado', null)` de los dos lados, el documento guardado y el
  resultante, porque con `merge` el resultante tampoco trae el campo.
  Ver 3.20.
- **La colección `puntos` nunca existió en Firestore y el mapa estaba
  vacío sin que nada lo avisara.** `obtenerPuntos` pide a Firestore, que
  devuelve una lista vacía sin error cuando la colección no existe, y el
  repositorio la guarda tal cual: `guardarTodos([])` borra la tabla local
  (`reporte_repository_remoto.dart`, `_pedirPuntosAlServicio`). Eso es
  correcto, porque si el municipio levanta todos los cortes la app tiene
  que mostrar ninguno. Lo que falla es que un mapa vacío sano y un mapa
  roto se ven igual. Y mientras la base local tenía puntos de la época
  del simulado, `obtenerPuntos` los devolvía sin preguntarle al servidor,
  así que el mapa parecía sano hasta el primer Actualizar. La causa de
  fondo: el servicio simulado siempre tuvo datos y Firestore empezó
  vacío, así que ningún doble devolvió nunca una lista vacía y ese camino
  no se probó nunca. Está emparentado con "ninguna prueba abría esa
  pantalla": también es un camino que ninguna prueba recorría, y
  además `MapaScreen` no tiene ninguna prueba de widget. Arreglado: con
  la lista vacía el mapa muestra un `EstadoVacio` ("No hay cortes, obras
  ni reportes informados"), el mismo widget que usa "Mis reportes". Se
  muestra solo cuando no hay ningún punto (`hayPuntos`), no cuando el
  filtro no devuelve nada, que es un estado normal. La pantalla del mapa
  no tenía ninguna prueba de widget hasta ahora: `mapa_screen_test.dart`
  cubre el vacío con el servidor devolviendo `[]` (contra el repositorio
  real, no contra un doble), el mapa con puntos y el filtro vacío.

**Cómo se encontró cada uno.** Los de la primera lista, y la mayoría de
los nuevos, aparecieron **usando la app en el teléfono**. Cinco salieron
de **leer el código**, no de usarla, y uno más salió de una revisión
automática (el último punto):

- El `errorBuilder` que faltaba en la vista previa de la foto del
  formulario: `prepararFoto` devuelve los bytes sin tocar cuando no los
  puede decodificar, y sin `errorBuilder` unos bytes corruptos rompían la
  vista previa.
- El comentario falso sobre la tarea de fondo.
- Las reglas de Firestore.
- **La fecha de resolución y los `return` silenciosos**, que salieron
  mientras se investigaba por qué habían dejado de llegar los avisos.
  Investigar una sola falla destapó otras dos al lado.
- **La fecha de resolución que el ViewModel no copiaba**, y es el único
  que no encontró una persona. Lo encontró el subagente
  `buscador-de-estado-duplicado` (`.claude/agents/`), que está escrito a
  partir de los cuatro casos anteriores de estado duplicado: recorrió
  `lib/` buscando datos en dos lugares y encontró un quinto. Es una forma
  distinta de buscar: ni usar la app ni leer con una pregunta abierta,
  sino leer con un patrón ya conocido. También marcó el punto del mapa
  y la caché contra la tarea de fondo, que quedaron como están (ver
  arriba).

Lo aclaramos porque las dos formas de buscar encuentran cosas distintas,
y mezclarlas haría parecer que usar la app alcanza.

---
