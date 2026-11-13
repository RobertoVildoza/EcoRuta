---
name: escribir-una-prueba
description: Escribir una prueba nueva para EcoRuta con las convenciones del proyecto — el nombre dice el caso, los dobles salen de fakes.dart, la hora la fija RelojFijo, la base corre en memoria, y hay que verla fallar antes de darla por buena. Usar al agregar una funcionalidad, al corregir un error, o cuando se pide escribir o revisar pruebas.
---

# Escribir una prueba

Hay dos motivos para escribir una prueba, y arrancan de lugares
distintos.

**Del requisito**: una regla nueva que hay que fijar.
**Del error**: algo que falló y no puede volver.

En los dos casos, el paso que no se saltea es **verla fallar**.

---

## Si arranca del requisito

1. **Traducí el requisito a una regla con números.** Si no se puede
   escribir con números, el requisito todavía está flojo y eso es lo
   primero a resolver.
2. **Listá la familia de casos antes de escribir nada.** El que debería
   dispararse, los que no, y los bordes. En este proyecto la proporción
   normal es que la mayoría de los casos sean los que **no** deberían
   disparar: el camino feliz se ve a ojo usando la app, los otros no.
3. **Escribí un caso por prueba**, en tres partes: preparar, ejecutar,
   verificar.
4. **Vela fallar**: rompé a propósito la línea del código que la prueba
   cubre, corré, confirmá que se pone roja, y volvé a dejarla.

## Si arranca de un error

1. **Escribí primero la prueba que lo reproduce** y vela fallar. Si no
   falla, todavía no entendiste la causa — y arreglar sin entender es
   cómo se reintroduce el mismo error un mes después.
2. Arreglá.
3. Confirmá que ahora pasa, y que el resto sigue pasando.

---

## Convenciones del proyecto

**El nombre dice el caso, no la función.** "no hay parecido si pasó el
enfriamiento" te dice qué se rompió cuando falla; "test de buscar
parecidos" no dice nada.

**Los dobles salen de `test/fakes.dart`.** No se usa `mockito` ni
generación de código: los dobles están escritos a mano, y para este
tamaño eso es más simple y más legible. Si hace falta un doble nuevo, va
ahí.

**La hora se fija con `RelojFijo`.** Nunca `DateTime.now()` en una
prueba: una prueba que depende de la hora real falla sola algún martes.

**La base corre en memoria** con `baseEnMemoria()` de `fakes.dart`, que
usa `sqflite_common_ffi` e `inMemoryDatabasePath`. Funciona porque
`abrirBaseEcoRuta` recibe la `DatabaseFactory` por parámetro: esa es la
costura, no la toques.

**Sin red y sin emulador, nunca.** Si una prueba necesita alguna de las
dos, no está probando nuestra lógica.

**Sin levantar pantalla, salvo que lo que se prueba viva en el árbol de
widgets.** Las pruebas de la lógica no abren pantallas: si para probar
una regla hace falta una, la regla está en el lugar equivocado. Las de
widget son para lo que solo existe ahí: que un toque no explote, que
cada estado dibuje lo que corresponde, que un diálogo aparezca y lo que
el usuario elige llegue al ViewModel. Tres de los ocho errores que
encontramos usando la app estaban en el árbol y ninguna prueba unitaria
podía verlos.

**Para comparar `double`, `closeTo` y no `==`.** Dos cuentas
algebraicamente iguales no dan el mismo resultado en punto flotante.

**Probá también que no queden fugas** cuando corresponda: que `dispose`
cancele las suscripciones y los `Timer`. Hay ejemplos en
`test/eventos_test.dart` y `test/seguimiento_test.dart`.

---

## El error a evitar

Una prueba escrita contra **lo que el código hace** en vez de contra **lo
que debería hacer** pasa siempre y no sirve para nada.

El caso real de este proyecto: cuatro pruebas guardaban `false` y después
verificaban que se leyera `false` — exactamente lo que devolvería el
código **si la escritura no hiciera nada**. Pasaban por el motivo
equivocado y nadie las había visto fallar nunca. Se dieron vuelta para
que arranquen de `true`.

Antes de dar una prueba por buena, preguntate: **¿esta prueba pasaría
igual si la función que estoy probando no hiciera nada?** Si la respuesta
es sí, está mal escrita.

---

## Al terminar

Corré `flutter test` y confirmá que el total subió **exactamente** en la
cantidad de pruebas agregadas. Un salto distinto significa que algo más
cambió.
