---
name: revision-de-capas
description: Revisar que el código de EcoRuta respete la arquitectura en capas — que domain/ no importe Flutter, que los ViewModel no toquen material.dart ni BuildContext, que todo lo que se suscribe se cancele, y que los nombres sigan la convención. Usar antes de cada entrega, después de agregar archivos nuevos, o cuando se pide revisar la arquitectura.
---

# Revisión de capas

Verificá las reglas de `CONVENCIONES.md` sobre el código actual. Son
reglas mecánicas: cada una se chequea con una búsqueda, y el resultado es
que se cumple o no se cumple. No son preferencias de estilo.

Revisá en este orden y reportá **solo lo que falla**, con archivo y línea.
Si todo pasa, decilo en una línea y no agregues nada más.

## 1. `domain/` es Dart puro

Ningún archivo bajo `lib/domain/` puede importar Flutter ni paquetes
externos. Ni `material.dart`, ni `foundation.dart`, ni `dart:io`.

Esta es la regla más importante del proyecto: es lo que permite probar
las reglas de negocio sin levantar pantalla.

## 2. Los ViewModel no conocen la interfaz

Bajo `lib/ui/*/view_models/`:

- Importan `foundation.dart` (por `ChangeNotifier`) y **nunca**
  `material.dart`.
- No reciben `BuildContext` como parámetro ni lo guardan como campo.
- Las listas que exponen salen con `List.unmodifiable`.

## 3. Nada de `dart:io`

En todo `lib/`. Buscá `dart:io`, `Platform.is` y `Platform.operating`.
Rompen la compilación para web. La alternativa es
`defaultTargetPlatform` y `kIsWeb`.

## 4. Todo lo que se abre se cierra

Por cada archivo que tenga `.listen(`, `addListener(`, `Timer(` o
`Timer.periodic(`, verificá que haya un `cancel()` o `removeListener()`
correspondiente en `dispose()`.

Reportá cada suscripción sin su cancelación: son fugas, y no las detecta
ninguna prueba salvo que esté escrita para eso.

## 5. `context.mounted` después de cada `await`

En los widgets: todo `await` seguido de un uso de `BuildContext`
—`Navigator`, `ScaffoldMessenger`, `showDialog`, `Theme.of`— necesita
antes `if (!context.mounted) return;`.

## 6. El SQL vive en `data/db/`

Buscá `rawQuery`, `rawInsert`, `query(`, `insert(`, `update(`, `delete(`
fuera de `lib/data/db/`. No debería haber ninguno.

## 7. Nombres

- Pantallas terminan en `Screen`; sus ViewModel, en `ViewModel` con el
  mismo prefijo; repositorios en `Repository`; servicios en `Service`.
- Widgets usados por una sola pantalla son privados (`_Nombre`).
- Los nombres son del dominio y en español.

## 8. Sin instancias globales

Buscá `static final` y `.instance` que representen servicios,
repositorios o bases. La inyección es por constructor y ocurre en
`main.dart`. Una sola instancia está bien; acceso global, no.

---

## Cómo reportar

Una lista corta. Por cada hallazgo: **archivo:línea**, qué regla rompe,
y la corrección concreta. Sin preámbulo y sin repetir las reglas que sí
se cumplen.

**No corrijas nada sin preguntar.** Reportá primero. Varios de estos
hallazgos pueden tener una razón que el código no explica, y en ese caso
lo que falta es un comentario, no un cambio.
