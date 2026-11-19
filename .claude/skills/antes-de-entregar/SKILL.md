---
name: antes-de-entregar
description: Correr la verificación completa de EcoRuta antes de entregar o commitear — dart format, flutter analyze y flutter test en orden, el recuento de pruebas y git status limpio. Usar antes de cada entrega, antes de un commit importante, o cuando se pide verificar que el proyecto esté en condiciones.
---

# Antes de entregar

Tres comandos, en este orden, y **ninguno puede marcar nada**.

```bash
dart format .
flutter analyze
flutter test
```

## Por qué en ese orden

`format` primero, para que `analyze` no reporte cosas que el formateo ya
iba a arreglar. `analyze` antes que `test`, porque es más rápido y
encuentra errores de compilación en archivos que **ninguna prueba abre**.

Esa última parte no es teórica: la primera corrida real de `analyze` en
este proyecto encontró dos errores en la pantalla de bienvenida que las
52 pruebas de entonces no detectaban, porque ninguna prueba abría esa
pantalla y por lo tanto ese archivo nunca se compilaba al correr los
tests. De ahí salió la regla.

## Qué esperar

- `dart format .` → "Formatted N files (0 changed)". Si cambió archivos,
  revisá el diff antes de seguir: el formateo es seguro, pero conviene
  verlo.
- `flutter analyze` → **"No issues found!"**. Cualquier otra cosa se
  arregla antes de continuar. Si son avisos del linter con corrección
  conocida, `dart fix --dry-run` muestra qué cambiaría y
  `dart fix --apply` lo aplica.
- `flutter test` → **"All tests passed!"**. Anotá el número y comparalo
  con el esperado.

## El recuento de pruebas

Al día de hoy son **284**. Si el número bajó sin que se hayan borrado
pruebas a propósito, algo se rompió: una prueba que no corre no es una
prueba que pasa.

Si se agregaron pruebas, el número tiene que subir en la cantidad
exacta que se agregó. Un salto distinto significa que algo más cambió.

## Después de los tres comandos

- `git status` tiene que estar limpio, o con exactamente los cambios que
  se van a commitear.
- Si el cambio toca interfaz o comportamiento visible, **probarlo en el
  teléfono**. Las 284 pruebas son casi todas unitarias: las de widget
  (`testWidgets`) son pocas y cubren solo lo que ahí se probó, así que
  casi nada de lo que pasa en el árbol de widgets está cubierto. Los seis errores documentados en el README §8 se
  encontraron corriendo la app, no corriendo las pruebas.

## Qué no hacer

No commitear con `analyze` marcando algo "para arreglarlo después". No
saltear `flutter test` porque "el cambio era chico". Los dos errores de
la bienvenida y los seis hallazgos del §8 vienen exactamente de ahí.
