# Guía de contenido de Glorieta

App de iPhone, gratis, sin anuncios, sin cuenta y sin conexión, para aprobar el teórico del **permiso B** en España.
Fecha de referencia de la normativa: **28/12/2026**. Público: quien se examina por primera vez; muchos no tienen el español como lengua materna.

## Lo que nos hace mejores que las demás
1. **Normativa vigente.** El Reglamento General de Circulación cambió el 01/10/2026 (RD 518/2026) y las señales el 01/07/2025 (RD 465/2025). Muchas apps siguen con lo viejo.
2. **Cada respuesta lleva su artículo** y se puede leer dentro de la app.
3. Explica por qué las otras opciones fallan.

## Fuentes
- `Contenido/leyes/{rgc,ltsv,rgcond,rgv}.txt`: texto consolidado vigente del BOE. Cada bloque empieza por `@@ <id> | <título> | vigente desde`. **La ley manda sobre lo que recuerdes**: antes de escribir una cifra o una regla, léela aquí.
- Ojo: el RGC tiene artículos y anexos con números repetidos. Usa el `<id>` exacto del bloque (`a85`, `a1-4`, `A4`, `ltsv:ani`).
- Señales: `Contenido/senales-leidas.json` (código, nombre y definición oficiales).
- Lo que no está en esas leyes (primeros auxilios, mecánica, seguridad): fuente oficial en la web (DGT, Ministerio, INSST, Cruz Roja, ERC, BOE), con URL. Si no la encuentras, no lo escribas.
- Bulos frecuentes en webs: que ya hay vídeos en el examen (falso), que la tasa general de alcohol es 0,2 g/l (falso: 0,5 g/l y 0,25 mg/l; noveles y profesionales 0,3 y 0,15), que siguen valiendo los triángulos en turismos (desde el 01/01/2026 la V-16 conectada es la obligatoria; compruébalo en `rgv`).

## Preguntas: originales
**Prohibido copiar o parafrasear preguntas de la DGT, de autoescuelas o de otras apps.** Se escriben desde la ley y desde situaciones reales inventadas. No digas nunca que son oficiales.

- Tres opciones, una sola correcta. 30 por tema. Reparte la posición de la correcta (0, 1, 2) a partes iguales.
- Enunciado de 25 palabras como mucho; opciones de 15 como mucho, parecidas en largo: la correcta no puede ser siempre la más larga.
- Nada de «todas son correctas», dobles negaciones, trampas de lectura ni humor. Se pregunta lo que importa para conducir.
- Mitad regla, mitad situación («Circulas por…, ¿qué haces?»). Tutea.
- `explica`: 1 a 3 frases, 45 palabras como mucho. Primero por qué es esa; luego por qué falla la más tentadora.
- Dificultad: 1 fácil, 2 media, 3 difícil. Más o menos 10, 13 y 7.
- Si la respuesta depende del tipo de vía, vehículo o permiso, el enunciado lo dice. Una pregunta con dos respuestas defendibles se tira.
- Señales: usa `imagen: {"senal": "R-1"}` y no la describas en el texto. Unas 8 preguntas por tema llevan imagen cuando aporte.

## Apuntes
Se leen en el móvil. Por tema, 5 a 8 apartados; cada uno cabe en una o dos pantallas. Frases cortas, palabras normales y el término legal cuando entra en el examen. Primero la regla, luego el matiz. Nada de relleno, exclamaciones ni «recuerda que». No uses guiones largos como pausa.

## Formato: `Contenido/temas/NN-nombre.json`
```json
{
 "id": "08-adelantar", "titulo": "Adelantar", "icono": "nombre de SF Symbol", "resumen": "Una frase de lo que se aprende",
 "apartados": [
  {"id": "separacion", "titulo": "Cuánto separarse", "ley": ["rgc:a85"], "bloques": [
    {"t": "texto", "v": "Párrafo corto. Admite **negrita**."},
    {"t": "lista", "v": ["punto", "punto"]},
    {"t": "clave", "v": "Lo que cae en el examen, en una frase."},
    {"t": "ojo", "v": "La confusión típica."},
    {"t": "nuevo", "v": "Qué cambió y cuándo (solo cambios desde 01/07/2025)."},
    {"t": "tabla", "cab": ["Vía", "Turismo"], "filas": [["Autopista y autovía", "120 km/h"]]},
    {"t": "senales", "v": ["R-305", "R-502"]},
    {"t": "escena", "v": {"tipo": "recta"}, "pie": "Qué se ve"}
  ]}
 ],
 "preguntas": [
  {"id": "adelantar-01", "p": "Enunciado", "o": ["A", "B", "C"], "c": 1, "explica": "…", "ley": ["rgc:a85"], "fuente": null, "dif": 2, "ap": "separacion",
   "imagen": {"senal": "R-305"}}
 ]
}
```
- `ley` es una lista de `ley:id`. Si no hay artículo aplicable, `ley: []` y `fuente: {"nombre": "Cruz Roja", "url": "https://…"}`.
- `ap` es el id del apartado que explica la respuesta. Toda pregunta tiene que poder contestarse con los apuntes.
- `tabla`: 3 columnas como mucho, celdas cortas.
- `imagen` puede ser `{"senal": …}`, `{"agente": …}` o `{"escena": {…}}`. Se omite si no aporta.

### Agentes (láminas oficiales)
`brazo-arriba`, `brazos-extendidos`, `luz-balanceo`, `brazo-abajo-arriba`, `silbato`, `moto-bandera-roja`, `moto-bandera-verde`, `moto-bandera-amarilla`, `moto-brazo-abajo`, `coche-luz-roja`.

### Escenas (las dibuja `Herramientas/escenas.py`, vista desde arriba)
Tu coche es siempre `A` (rojo). Los demás, `B`, `C`… `tipo` de vehículo: coche, moto, bici, camion, bus, ambulancia, patinete, tractor.

- **Cruce**: `{"tipo":"cruce","ramas":"NSEO","vehiculos":[{"id":"A","rama":"S","va":"N"},{"id":"B","rama":"E","va":"O","v":"moto"}],"senales":{"S":"R-1"},"semaforos":{"S":"verde"},"peatones":["E"],"poblado":true}`. `rama` es por donde llega; `va`, por donde sale (dibuja la flecha). `ramas` admite tres (`"SEO"`). En España se circula por la derecha: el que llega por S tiene a su derecha al que llega por E. `peatones`: ramas con paso de peatones y alguien cruzando.
- **Glorieta**: `{"tipo":"glorieta","carriles":2,"ramas":"NSEO","vehiculos":[{"id":"A","rama":"S","va":"N"},{"id":"B","dentro":"E","carril":1,"va":"O"}],"senales":{}}`. `dentro`: ya circula por el anillo a la altura de esa rama; carril 1 es el exterior.
- **Recta**: `{"tipo":"recta","carriles":["b","s","s"],"lineas":["continua","discontinua"],"arcen":true,"mediana":0,"vehiculos":[{"id":"A","carril":2,"pos":0.25},{"id":"B","carril":2,"pos":0.6,"v":"bici","flecha":"izq"}],"senal":"R-305"}`. Carriles de izquierda a derecha; `s` sube (tu sentido), `b` baja (contrario). `lineas`: entre carril y carril (`continua`, `discontinua`, `doble`, `mixta-izq`, `mixta-der`, donde el lado nombrado tiene la discontinua). `mediana`: tras qué carril va (0 si no hay). `pos`: 0 abajo, 1 arriba. `lado`: izq o der si va arrimado a un lado de su carril. `carril` empieza en 1; `"arcen"` si va por el arcén derecho. `flecha`: izq, der, recto.
- **Semáforo**: `{"tipo":"semaforo","luz":"amarilla-int"}` con luz `roja`, `roja-int`, `amarilla`, `amarilla-int`, `verde`, `flecha-verde-der`, `flecha-negra-roja-izq`, `aspa`, `flecha-abajo`, `flecha-oblicua`, `peaton-rojo`, `peaton-verde`, `bus-horizontal`, `bus-vertical`.

## Antes de entregar
`python3 Herramientas/validar.py Contenido/temas/NN-….json` sin errores. Después relee cada pregunta con el artículo delante y contesta tú sin mirar `c`.
