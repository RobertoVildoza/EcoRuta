# Convenciones de EcoRuta

Las reglas del proyecto, en un solo lugar. Las skills de `.claude/skills/`
las aplican; este archivo es la fuente.

El README es la explicación larga de cada decisión. Esto es la versión
operativa: qué se puede y qué no.

---

## La dirección de las dependencias

```
Vista  →  ViewModel  →  Repositorio  →  Servicio  →  Modelo
```

Nadie mira hacia atrás. En concreto:

- **`lib/domain/` no importa Flutter.** Ni `material.dart`, ni
  `foundation.dart`, ni ningún paquete. Es Dart puro y se prueba sin
  levantar pantalla. Esta regla es verificable con una búsqueda, y si
  falla es un error, no una discusión.
- **Los ViewModel importan `foundation.dart`** por `ChangeNotifier` y
  **nunca `material.dart`**. No reciben `BuildContext` ni lo guardan.
- **Los servicios no guardan estado.** La caché vive en el repositorio.
- **Los repositorios no se conocen entre sí.**
- **Todo el SQL vive en `lib/data/db/`.** Ningún otro archivo escribe una
  consulta.
- **Dos archivos saben cómo está cableada la app: `main.dart` y
  `tarea_de_fondo.dart`.** El segundo existe porque la tarea en segundo
  plano corre en otro isolate, que arranca de cero y no comparte nada con
  la app: alguien tiene que armarle sus propias piezas. Fuera de esos
  dos, nadie arma nada. Toda la inyección es por constructor y ocurre
  ahí. No hay singletons ni instancias globales: una sola instancia sí,
  acceso global no.

---

## Nombres

- Pantalla completa: termina en `Screen` — `MapaScreen`, `DetalleScreen`.
- Su ViewModel: mismo prefijo y termina en `ViewModel` — `MapaViewModel`.
- Repositorios terminan en `Repository`; servicios, en `Service`.
- Un widget que usa una sola pantalla es **privado**, con guion bajo:
  `_AvisoEmergencia`, `_PasoDeSeguimiento`.
- Un widget reutilizado es **público y sin sufijo**: `ReporteFila`.
- Los nombres son del dominio y en español: `reporte`, `vecino`,
  `enfriamiento`. No `data`, no `item`, no `handler`.

---

## Estado

- **Si al cerrar la pantalla el dato deja de importar, va con
  `setState`.** La pestaña elegida, las categorías abiertas, los
  controllers de texto.
- Lo que comparten varias pantallas o sobrevive a una, va al ViewModel.
- Las listas que el ViewModel expone salen con `List.unmodifiable`.
- **Todo lo que se abre se cierra en `dispose`**: `Timer`, suscripciones
  de Stream, listeners. Sin excepciones.
- Un ViewModel que puede terminar de esperar después de que la pantalla
  se cerró no llama `notifyListeners()` directo: usa `_avisar()`, que
  chequea la bandera `_descartado`.
- Después de cada `await` en un widget, `if (!context.mounted) return;`.

---

## Asincronía

- Todo pedido que sale de la app lleva `timeout`. Un Future que no
  termina nunca deja la pantalla cargando para siempre.
- El aviso que saca a la pantalla de "cargando" va en el **`finally`**,
  no en el `try`.
- Pedidos independientes van en paralelo con `.wait` sobre un **record**,
  no `Future.wait` sobre una lista: la lista hace que cada elemento
  pierda su tipo.
- Un Future entrega una respuesta; un Stream, muchas. Si algo cambia
  varias veces en el tiempo, es un Stream.
- Un `StreamController` que escucha más de uno tiene que ser
  `broadcast`.

---

## Plataforma

- **Nunca `dart:io`.** Ni `Platform.isAndroid`. `dart:io` no existe en la
  web y rompe la compilación para navegador. Se usa
  `defaultTargetPlatform` y `kIsWeb`, de `foundation.dart`.
- Lo que el dispositivo **puede** va en `plataforma/capacidades.dart`.
  Lo que la app **debe** va en `plataforma/politicas.dart`. Están
  separados porque cambian por motivos distintos.
- Los getters se llaman por lo que habilitan, no por el sistema:
  `puedeLlamar`, no `esAndroid`.

---

## Persistencia

- **Colecciones a SQLite** (`data/db/`); **valores sueltos y chicos a
  preferencias** (`data/preferencias/`). No hay almacenamiento seguro
  porque no hay credenciales: reportar es anónimo.
- SQLite no tiene `bool` ni fechas. Fechas en `INTEGER` con
  milisegundos; enums en `TEXT` con `.name`; booleanos en `INTEGER` con
  1 y 0.
- Al leer un `REAL`, `(x as num).toDouble()` y no `as double`: un valor
  sin decimales puede volver como `int`.
- **Nunca concatenar valores en el SQL.** Siempre `where: 'id = ?'` con
  `whereArgs`.
- Migraciones: un `if` por paso, **separados y de menor a mayor**, nunca
  `else`. Un teléfono que viene de la versión 1 corre todos los pasos.
- Una tabla que es **copia de un servidor** se puede tirar y recrear. Una
  tabla con **datos que cargó la persona** se migra con
  `ALTER TABLE ADD COLUMN`. Una migración que borra datos del usuario es
  un error grave.
- Las claves de preferencias son constantes `static const String`, nunca
  literales sueltos: una clave mal tipeada no da error, lee `null` para
  siempre.
- `getBool` devuelve `bool?`. El valor por defecto lo decide nuestro
  código en un solo lugar, con `?? false`.
- `borrarTodo` usa `allowList` con nuestras claves. `clear()` a secas
  borraría también las de otros paquetes.
- Se usa `SharedPreferencesAsync`, **sin caché**: una tarea en segundo
  plano corre en otro isolate y no compartiría la caché.

---

## Comentarios

**Un comentario se queda si, al sacarlo, alguien podría hacer un cambio
equivocado.** Explican el *por qué*, no el *qué*.

No van: lo que el código ya dice, la teoría del tema, ni el historial de
versiones anteriores.

Sí van: una constante que parece arbitraria y no lo es, una decisión que
a primera vista parece de más, una restricción externa, un orden que no
se puede alterar.

---

## Antes de cada entrega

```bash
dart format .
flutter analyze
flutter test
```

En ese orden, y **ninguno puede marcar nada**. La regla salió de que la
primera corrida real de `analyze` encontró dos errores que las pruebas de
entonces no detectaban, porque ninguna abría esa pantalla.

`git status` limpio antes de entregar.

---

## Dependencias

Cada dependencia en `pubspec.yaml` lleva un comentario que dice **por qué
está y quién la usa**. Una dependencia que no se puede justificar en una
línea se saca.

No se agregan paquetes de gestión de estado ni de inyección: se usa
`ChangeNotifier` y `ListenableBuilder` del framework, y la inyección es
por constructor en `main.dart`.
