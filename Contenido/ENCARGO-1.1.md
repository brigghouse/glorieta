# Encargo de la versión 1.1: preguntas que hacen pensar

Lee `Contenido/GUIA.md` (reglas y formato), el tema actual en `Contenido/temas/NN-*.json` (para no repetir ni contradecir) y los artículos en `Contenido/leyes/`. Lo que no esté en la ley sale solo de `Contenido/FUENTES-MECANICA.md`.

Entrega en `Contenido/nuevas/NN-nombre.json` (mismo nombre que el tema): `{"apartados": [apartados nuevos si hacen falta], "bloques": {"id-de-apartado-existente": [bloques que se le añaden]}, "preguntas": [20 preguntas]}`. Ids de pregunta: siguen la numeración del tema desde 51. **No toques `Contenido/temas/`.**

## Qué es una pregunta difícil aquí
Difícil por lo que hay que saber o combinar, nunca por estar mal redactada:
- **Dos reglas a la vez**: lluvia y novel, autovía y remolque, carril bus y giro, agente y semáforo.
- **La excepción**: quién sí puede, cuándo no se aplica.
- **La cifra vecina**: las otras opciones son cifras reales de otro caso (otra vía, otro vehículo, otro plazo).
- **El caso con un dato que lo cambia todo**: el dato está en el enunciado y es relevante.
- **La intuición que falla**: lo que hace casi todo el mundo y está mal.
- **Consecuencia**: qué pasa después (puntos, delito, inmovilización, pérdida de vigencia).

Al menos 14 de las 20 con `dif: 3`, el resto `dif: 2`. Al menos 5 con imagen cuando el tema lo permita (escena o señal), y que la imagen sea necesaria para contestar. Las tres opciones tienen que ser creíbles para quien ha estudiado a medias.

La explicación dice qué regla decide y por qué falla la opción más tentadora. Si la pregunta usa algo que los apuntes no cuentan, añade el bloque al apartado (`bloques`), corto.

## Comprobación
1. Relee cada una con el artículo delante. Si hay dos respuestas defendibles o depende de algo que no dices, cámbiala.
2. Ejecuta `python3 Herramientas/probar_nuevas.py NN`, que une el tema con lo tuyo en una carpeta aparte y lo valida. Sin errores.
3. Responde al final solo con: número de preguntas, reparto de dificultad, apartados tocados y dudas reales que tengas. Nada más.
