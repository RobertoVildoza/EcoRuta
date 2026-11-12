---
name: criterio-de-comentarios
description: Decidir qué comentarios se quedan y cuáles sobran en EcoRuta, según la regla del proyecto — un comentario se queda si al sacarlo alguien podría hacer un cambio equivocado. Usar al escribir código nuevo, al revisar comentarios existentes, o cuando se pide podar o limpiar comentarios.
---

# Criterio de comentarios

**Un comentario se queda si, al sacarlo, alguien podría hacer un cambio
equivocado.**

Esa es toda la regla. Los comentarios explican el **por qué**, no el
**qué**: el qué ya lo dice el código, y si no lo dice, el problema es el
nombre de la variable o la función, no el comentario que falta.

## Se queda

- **Una constante que parece arbitraria y no lo es.** El radio de 120 m
  y el enfriamiento de 12 h salieron de la clienta; sin el comentario,
  alguien los "ajusta" sin saber que son un acuerdo.
- **Una decisión que a primera vista parece de más.** Que en Mendoza un
  grado de longitud mide ~93 km y no 111 justifica la corrección del
  coseno. Sin esa frase, alguien borra la corrección pensando que sobra.
- **Una restricción externa.** Que Android 12 le saca al usuario la
  opción de ubicación aproximada si no declarás el permiso grueso. Eso
  no se deduce del código.
- **Un orden que no se puede alterar.** Los `if` de la migración van de
  menor a mayor y separados, no con `else`.
- **Una trampa conocida.** Que `getBool` devuelve `bool?` y el valor por
  defecto lo decidimos nosotros, no el framework.
- **Una decisión que evita un error silencioso.** Por qué el
  `PageStorageKey` del acordeón se sacó: dos widgets compartían casillero
  y el menú de la fila leía un `double` donde había un `bool`.

## Se va

- **Lo que el código ya dice.** `// incrementa el contador` arriba de
  `contador++`.
- **La teoría del tema.** Explicar qué es un Stream, qué hace
  `broadcast`, cómo funciona `async*`. Eso está en el apunte, no en el
  código.
- **El historial.** "Antes esto era un Timer y en la 3.0 se cambió". Para
  eso está `git log`.
- **Comentarios de encabezado que repiten el nombre del archivo.**
- **TODO sin dueño ni fecha.** O se hace, o se anota en el README como
  pendiente conocido.

## Cómo revisar

Por cada comentario, hacé la prueba: **tapalo y leé el código.
¿Alguien podría cambiar algo por no tener esa información?**

- Sí → se queda.
- No → se va.
- "Depende de cuánto sepa" → se queda, pero más corto.

Un comentario de diez líneas que dice una cosa útil se reescribe en dos,
no se borra.

## Al reportar

Listá los candidatos con **archivo:línea** y en cuál de las dos
categorías cae cada uno, con una frase de por qué. **No borres nada sin
confirmar**: un comentario que parece teoría puede estar protegiendo una
decisión que no se ve desde ahí.

Si se aplica una poda, va en **su propio commit**, sin mezclar con
cambios de código, y el diff de `test/` tiene que quedar vacío.
