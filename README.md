# EcoRuta 3.0

App ciudadana del Programa EcoRuta: consultar cortes de calle y obras en
la vía pública, y reportar incidentes viales al municipio.

Es la app de la primera entrega, reescrita sobre lo visto en clase:
arquitectura en capas, `ChangeNotifier`, carga asíncrona con sus tres
estados, capacidades y políticas, diseño adaptativo y las reglas de
código limpio de Effective Dart.

La versión 3.0 suma lo de la unidad 5. Ahora la app **guarda lo que pasa
en el teléfono**, sigue el estado de cada reporte con un `Stream`, avisa
cuando el municipio lo mueve, le encarga al sistema que suba los
pendientes cuando haya red, y se entera de que el vecino se fue, volvió
o se quedó sin señal. El mapa sigue siendo simulado con coordenadas
`x` / `y` porque todavía no vimos conexión a APIs.

43 archivos en `lib/`, 13 de pruebas.

---

## 1. Cómo correrlo

El proyecto se entrega solo con `lib/`, `test/`, `pubspec.yaml` y
`analysis_options.yaml`. Las carpetas de plataforma (`android/`, `ios/`,
`web/`) las genera Flutter:

```bash
flutter create --org ar.gob.mendoza --project-name ecoruta ecoruta_app
# copiar lib/, test/, pubspec.yaml, analysis_options.yaml y assets/
# dentro de ecoruta_app/, sobreescribiendo los que crea Flutter
cd ecoruta_app
flutter pub get
flutter run
```

Las dependencias nuevas de esta versión (`shared_preferences`,
`sqflite`, `path` y `connectivity_plus`, más `sqflite_common_ffi` para
las pruebas) ya están en el `pubspec.yaml`, así que `flutter pub get`
alcanza. Ninguna necesita tocar Gradle ni el `AndroidManifest.xml`.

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

---

## 2. Estructura

```
lib/
├── main.dart                     arma el árbol y crea todas las piezas
├── domain/                       Dart puro, sin Flutter
│   ├── models/
│   │   ├── reporte.dart              + aFila / desdeFila (SQLite)
│   │   ├── punto.dart                + aFila / desdeFila (SQLite)
│   │   ├── borrador.dart             lo escrito y no enviado
│   │   └── metricas.dart             cálculo de las métricas
│   ├── politica_de_avisos.dart   QUÉ merece interrumpir
│   └── eventos.dart              el bus: sealed class + broadcast
├── plataforma/                   lo que se PUEDE y lo que se DEBE
│   ├── capacidades.dart
│   └── politicas.dart
├── data/
│   ├── services/                 hablan con el "afuera", sin estado
│   │   ├── reporte_service.dart      datos crudos; Stream de estados
│   │   ├── llamada_service.dart      abre el discador del teléfono
│   │   ├── notificaciones_service.dart  abstracta + simulada
│   │   ├── tareas_service.dart       abstracta + simulada
│   │   ├── conectividad_service.dart abstracta + connectivity_plus
│   │   └── reloj.dart                la hora, inyectable
│   ├── preferencias/             clave-valor (shared_preferences)
│   │   └── preferencias.dart
│   ├── db/                       SQLite: todo el SQL vive acá
│   │   ├── base_ecoruta.dart         esquema y apertura
│   │   ├── reporte_dao.dart
│   │   └── punto_dao.dart
│   └── repositories/             la verdad de los datos + caché
│       ├── reporte_repository.dart
│       └── reporte_repository_remoto.dart
└── ui/
    ├── core/                     tema, medidas, formato, diálogos
    └── <funcionalidad>/
        ├── view_models/          ChangeNotifier, sin BuildContext
        └── widgets/              pantallas y widgets privados
```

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

`ReporteRepository` es abstracto y tiene dos implementaciones: la
simulada que usa la app y `RepositorioFalso` en `test/fakes.dart`. Por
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
| `requiereDialogoDePermiso` | el sistema pide permiso de GPS o cámara |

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

- `enviarPendiente()` pregunta una vez y recibe **una** respuesta: el
  número que le asignó el municipio. Eso es un `Future`.
- `seguirEstado()` no pregunta nada y recibe **muchas**, a medida que
  van ocurriendo. Eso es un `Stream`.

`ReporteService.seguirReporte` es una función `async*` que emite con
`yield` el nombre crudo de cada estado, como vendría del servidor. El
repositorio lo recorre con `await for`, lo convierte en `EstadoReporte`,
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

El **id** del aviso es el número que le dio el municipio. Como mostrar
otro con el mismo id reemplaza al anterior, la bandeja nunca se llena
con el historial completo de un mismo reporte. El **payload** es
`reporte:<id>`, y es lo que permite abrir la pantalla correcta cuando el
vecino lo toca en vez de la de inicio.

**Esta versión usa un servicio simulado** (`NotificacionesSimuladas`),
que escribe el aviso en la consola en lugar de mostrarlo. La
arquitectura es la definitiva; lo que falta es el plugin. Ver la
sección 9.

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

**También es un servicio simulado** en esta versión: deja escrito en la
consola lo que le habría encargado al sistema. Ver la sección 9.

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
| 3 | Refactoring | esta versión entera es el refactor de la v1 |
| 3 | Capacidades y políticas | 3.2 |
| 4 | Future y async/await | 3.3 y 3.4 |
| 4 | Streams e isolates | 3.12 y 3.15 (el bus) |
| 5 | Notificaciones | 3.13 |
| 5 | Segundo plano | 3.14 |
| 5 | Persistencia | 3.11 |
| 5 | Eventos del sistema | 3.15 |

Lo que no se usó de los apuntes, y por qué:

- **`FutureBuilder` y `StreamBuilder`.** El estado asíncrono vive en los
  ViewModels con `EstadoCarga`, que es lo que recomiendan los dos
  apuntes para pantallas con lógica.
- **Isolates.** No hay ningún cálculo pesado: todo lo que tarda son
  esperas —la red, el disco— y para eso el `await` ya deja libre el
  hilo. Usar un isolate acá sería pagar el costo de crear uno y copiar
  los datos sin ganar nada. Si algún día las métricas se calculan sobre
  miles de reportes, ahí sí entra `Isolate.run`.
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
```

Todas corren **sin red, sin emulador, sin esperas reales y sin levantar
pantalla**, y eso no es casualidad: cada pieza recibe sus dependencias
por constructor y en las pruebas se le pasan las falsas de
`test/fakes.dart`. Tres casos valen la pena señalarlos:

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

---

## 6. Lo que falta para el MVP

Lo que la 3.0 tachó de la lista anterior: la app ya **guarda** lo que
pasa, el modo offline ya no es un `Timer` sino una tarea encargada al
sistema, el interruptor de avisos ya hace algo, y la app ya se entera de
que el vecino volvió o se quedó sin señal.

Lo que queda, ordenado por lo que más pesa:

1. **Backend.** Es lo único verdaderamente bloqueante. `ReporteService`
   es una simulación: los números de reporte los inventa un contador
   local y los cambios de estado los emite una función `async*` con una
   demora. Sin un servidor del municipio no hay reportes de verdad, no
   hay moderación y no hay estados reales. Hace falta HTTP contra una
   API y alguien del lado del municipio que la atienda.
2. **Mapa real.** Hoy `Punto` tiene `x` / `y` de 0 a 1 sobre una imagen.
   Faltan `google_maps_flutter` o `flutter_map`, una API key con
   facturación y pasar el modelo a latitud/longitud. Cuando se haga se
   cambia `ReporteRepositoryRemoto` y no se toca ninguna pantalla:
   justamente para eso está la capa.
3. **GPS y cámara.** Ajustes explica los permisos, pero la app no los
   pide ni los usa: la dirección se escribe a mano y la foto es un
   ícono. Faltan `geolocator`, `image_picker` y `permission_handler`.
   Sin GPS tampoco hay zona: por eso los reportes nuevos nacen con
   `zonaSinDeterminar`, y por eso las métricas por zona que pidió la
   clienta todavía no se pueden calcular sobre lo que carga el vecino.
4. **Avisos y tareas de verdad.** La arquitectura está; faltan los dos
   plugins y la configuración de Android. Ver la sección 9.
5. **Las dos reglas que la clienta aprobó y no están**: detección de
   duplicados y límite de reportes por dispositivo. Las dos dependen del
   backend, porque un límite que vive solo en el teléfono se saltea
   reinstalando la app.
6. **El manual de marca** de la Secretaría de Comunicación. La paleta
   actual es provisoria y `assets/images/` está vacío.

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

---

## 9. Cómo encender los avisos y las tareas de verdad

Las dos implementaciones de esta versión son simuladas: escriben en la
consola lo que harían. Se eligió así para no tocar la configuración de
Android en la misma entrega en que cambió media app. **La arquitectura
es la definitiva**: todo el mundo depende de la clase abstracta y no del
plugin, así que encenderlos es cambiar una clase y una línea de
`main.dart`.

### Notificaciones

1. `flutter pub add flutter_local_notifications`.
2. En `android/app/build.gradle.kts`, activar el *desugaring*:
   `isCoreLibraryDesugaringEnabled = true` y la dependencia
   `coreLibraryDesugaring`. Sin esto el proyecto no compila.
3. En el `AndroidManifest.xml`, el permiso `POST_NOTIFICATIONS`.
4. Escribir `NotificacionesConPlugin implements ServicioDeNotificaciones`
   al lado de `NotificacionesSimuladas`, con `initialize`, el canal
   ("Estado de tus reportes"), `show` y el `Stream` de toques. El canal
   fija su sonido e importancia **al crearse**: cambiarlos después en el
   código no tiene efecto, hay que desinstalar o usar otro id de canal.
5. En `main.dart`, cambiar `NotificacionesSimuladas()` por la nueva.
6. Al arrancar, antes de `runApp`, preguntar con
   `getNotificationAppLaunchDetails()` si la app se abrió por un aviso y
   tomar su payload: con la app cerrada, el callback de `initialize` no
   alcanza.

Si además hiciera falta un aviso a hora fija con la app cerrada
—recordarle al vecino un reporte sin novedades—, es `zonedSchedule` con
`TZDateTime`, `androidScheduleMode: inexactAllowWhileIdle` (el exacto
pide un permiso que desde Android 14 viene desactivado y acá no hace
falta) y los dos receptores del Manifest, uno de ellos para reprogramar
las alarmas cuando se reinicia el teléfono.

### Tareas en segundo plano

1. `flutter pub add workmanager`.
2. Escribir el `callbackDispatcher` **de nivel superior** y anotado con
   `@pragma('vm:entry-point')`. Las dos cosas son obligatorias: el
   sistema lo busca por nombre al arrancar la app sin pantalla, y sin la
   anotación el compilador puede borrarlo en release. Es el error que
   funciona en debug y falla en release.
3. `Workmanager().initialize(callbackDispatcher)` en `main`.
4. `TareasConWorkmanager implements ServicioDeTareas`, con
   `registerOneOffTask` y `Constraints(networkType: NetworkType.connected)`.
5. En `main.dart`, cambiar `TareasSimuladas()` por la nueva.

Dos cosas a tener en cuenta cuando se haga: la tarea corre en **otro
isolate**, así que no ve nada de la memoria de la app y tiene que leer
todo del almacenamiento —ya está preparado, por eso usamos
`SharedPreferencesAsync`, que no tiene caché— y tiene que ser
**idempotente**: si el sistema la reintenta, subir dos veces el mismo
reporte no puede crear dos reportes.

---
