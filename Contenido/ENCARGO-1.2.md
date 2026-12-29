# Encargo de la versión 1.2: que no falte materia

Lee antes `Contenido/GUIA.md` (reglas y formato), `Contenido/ENCARGO-1.1.md` (qué es una buena pregunta) y `Contenido/FUENTES-MANUAL.md`. Mira `Contenido/temas/16-mecanica.json` como modelo de tema.

## Regla de oro: cada dato con su respaldo
- Solo se afirma lo que está en `Contenido/leyes/` o en `FUENTES-MANUAL.md` / `FUENTES-MECANICA.md`. El apartado «Comprobado punto por punto» manda sobre el resto; lo de la lista «NO está en el manual» no se usa salvo que lo diga una ley de `leyes/`.
- Si te falta un dato, no lo pongas y apúntalo en tu respuesta final. Nunca lo rellenes de memoria ni inventes una fuente o un enlace.
- Si la ley y el manual no coinciden, gana la ley.
- La fuente de cada pregunta es la que de verdad la respalda. Texto propio: ni frases del manual ni preguntas de otras páginas o de la DGT.
- No preguntes cifras de siniestralidad que cambian cada año. No des cuentas de cuánto esperar para conducir después de beber.

## Entregas
- Tema nuevo: `Contenido/nuevas/NN-nombre.json` con el tema completo, mismo esquema que `16-mecanica.json`. Unas 60 preguntas, al menos 20 con `dif: 3`, de 7 a 9 apartados con apuntes que cubran todo lo que se pregunta.
- Ampliación: formato de `ENCARGO-1.1.md`, con ids que sigan la numeración real del tema.
- No toques `Contenido/temas/`, ni git, ni la red. Archivos temporales con nombre propio dentro de `tmp/`.
- Comprueba con `python3 Herramientas/probar_nuevas.py NN` (o con `validar.py` sobre una copia si el tema es nuevo) hasta que no haya errores.
- Respuesta final: número de preguntas, dudas reales y datos que te hayan faltado. Nada más.
