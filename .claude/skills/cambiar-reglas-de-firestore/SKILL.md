---
name: cambiar-reglas-de-firestore
description: Cambiar las reglas de seguridad de Firestore de EcoRuta sin romper un envío legítimo y sin que el archivo, la consola y el README queden distintos. Usar al editar firestore.rules, al agregar un campo que la app escribe, o al preguntarse si las reglas dejan pasar algo.
---

# Cambiar las reglas de Firestore

Las reglas existen en **tres lugares** que tienen que decir lo mismo:
`firestore.rules`, la consola de Firebase y el bloque copiado en el
README 3.20. Nada las obliga a coincidir salvo este checklist.

Una vez la condición del `update` negaba un reenvío legítimo y nadie lo
vio usando la app: apareció leyendo las reglas. Por eso la primera
pregunta no es "¿compila?" sino la que sigue.

## Antes de escribir la condición

1. **¿Cómo está el documento la segunda vez que se escribe?** La app crea
   el documento con `merge` y manda solo los campos del vecino. `estado`,
   `numero` y `fecha_resolucion` los pone el municipio, así que un
   documento recién creado **no los tiene**.
2. **¿La condición lee un campo que puede faltar?** En las reglas, leer
   un campo inexistente es un error, y el error deniega. Se lee con
   `get('campo', null)`, de los dos lados: `resource.data` (lo guardado)
   y `request.resource.data`.
3. **Con `merge`, `request.resource.data` es el documento resultante**,
   no lo que mandó la app. Un campo que la app no manda tampoco está ahí
   si nunca existió.
4. **¿Qué pasa con un reenvío que el municipio no tocó?** Es el caso que
   ya falló. Hay que poder describirlo en una línea antes de dar la
   regla por buena.

## Después de escribirla

5. Editar `firestore.rules`.
6. **Publicar en la consola** y recién entonces commitear: el archivo del
   repo tiene que coincidir con lo publicado, no con lo que se pensaba
   publicar.
7. **Copiar el bloque al README 3.20**, tal cual, y actualizar la
   explicación bloque por bloque que está debajo.
8. Revisar "Lo que estas reglas no cubren": si algo dejó de ser cierto,
   se saca; si apareció una limitación nueva, se agrega.
9. Comparar los tres a ojo, línea por línea. Si una línea difiere, no se
   entrega.

## Qué no hacer

No cerrar `create` ni `update` "para estar seguro" sin pensar el caso 4:
una regla más estricta que rechaza un reenvío legítimo es un error, no
una mejora de seguridad.
