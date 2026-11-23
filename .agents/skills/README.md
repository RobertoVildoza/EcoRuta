# Skills de terceros

## Estado: referencia, no skill activa

Claude Code solo carga skills desde `.claude/skills/`. Lo que está en
`.agents/skills/` **no se activa nunca solo**: es material de consulta.
De `flutter-add-widget-test` salió el criterio de las pruebas de widget;
la skill que sí se activa es `escribir-una-prueba`, que es nuestra y está
escrita con nuestras convenciones. Para usar esta, hay que leerla a mano.

## De dónde salieron

De `flutter/agent-plugins`, las skills oficiales del equipo de Flutter,
instaladas con `npx skills add flutter/agent-plugins`.

## Qué se hizo

Se instalaron 25 y se revisaron una por una contra `CONVENCIONES.md` y
las skills de `.claude/skills/`. Se conservó solo `flutter-add-widget-test`.

## Las que contradecían

- **dart-generate-test-mocks**: genera dobles con `mockito` y `build_runner`; nuestros dobles están escritos a mano en `test/fakes.dart`.
- **dart-add-unit-test**: manda usar `mockito` y espeja `lib/` dentro de `test/`; nuestros tests son planos y con `fakes.dart`.
- **flutter-apply-architecture-best-practices**: registra las dependencias en `provider` o `get_it`, usa `freezed`, propone otra estructura de carpetas y nombres en inglés.
- **flutter-use-http-package**: importa `dart:io`, hace el pedido desde el widget con `FutureBuilder` y no pone `timeout`.

## Las que se superponían

Quedaron afuera porque las nuestras son más específicas:

- **flutter-implement-json-serialization**: ya tenemos `desdeJson`, `desdeFila` y `aFila`, en español.
- **dart-write-documentation**: empuja a documentar toda API pública; `criterio-de-comentarios` solo deja lo que evita un error.
- **dart-run-static-analysis**: pisa a `antes-de-entregar` y propone otro `analysis_options.yaml` y otro ancho de `dart format`.

## Por qué quedó solo esta

`flutter-add-widget-test` cubre algo que no tenemos (pruebas de widgets,
hoy todas las pruebas son de ViewModel) y no choca con ninguna regla. El
resto era sobre algo que no usamos (`go_router`, `intl`, FFI, CLI,
`package:checks`, integración, previews) o no aportaba nada nuevo.

Ojo al usarla: su ejemplo mete `MaterialApp` y `setState` dentro del
widget; acá la lógica va en el ViewModel y los dobles salen de
`test/fakes.dart`.
