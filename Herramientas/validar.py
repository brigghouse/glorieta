"""Comprueba los temas: esquema, ids, artículos que existen, señales que existen, longitudes y reparto."""
import collections
import json
import re
import sys
from pathlib import Path

R = Path(__file__).resolve().parent.parent / "Contenido"
LEY = {l: set(json.loads((R / f"leyes/{l}.json").read_text())) for l in ("rgc", "ltsv", "rgcond", "rgv", "itv", "seguro", "zbe", "penal")}
f = R / "senales.json"
SEN = {s["codigo"] for s in json.loads((f if f.exists() else R / "senales-leidas.json").read_text()) if s.get("codigo")}
AG = "brazo-arriba brazos-extendidos luz-balanceo brazo-abajo-arriba silbato moto-bandera-roja moto-bandera-verde moto-bandera-amarilla moto-brazo-abajo coche-luz-roja".split()
VEH = "coche moto bici camion bus ambulancia patinete tractor".split()
LIN = "continua discontinua doble mixta-izq mixta-der".split()
LUZ = "roja roja-int amarilla amarilla-int verde flecha-verde-der flecha-negra-roja-izq aspa flecha-abajo flecha-oblicua peaton-rojo peaton-verde bus-horizontal bus-vertical".split()
errores, avisos = [], []
vistos = {}


def pal(t):
    return len(t.split())


def escena(e, d):
    t = e.get("tipo")
    ids = [v.get("id") for v in e.get("vehiculos", [])]
    if len(ids) != len(set(ids)):
        errores.append(f"{d}: vehículos repetidos")
    for v in e.get("vehiculos", []):
        if v.get("v", "coche") not in VEH:
            errores.append(f"{d}: vehículo {v.get('v')}")
    if t in ("cruce", "glorieta"):
        ra = e.get("ramas", "NSEO")
        if set(ra) - set("NSEO") or len(ra) < 3:
            errores.append(f"{d}: ramas {ra}")
        for v in e.get("vehiculos", []):
            for k in ("rama", "va", "dentro"):
                if v.get(k) and v[k] not in ra:
                    errores.append(f"{d}: {k}={v[k]} no está en {ra}")
            if not v.get("rama") and not v.get("dentro"):
                errores.append(f"{d}: {v.get('id')} sin rama")
        for r, s in e.get("senales", {}).items():
            if r not in ra or s not in SEN:
                errores.append(f"{d}: señal {r}:{s}")
    elif t == "recta":
        c = e.get("carriles", [])
        if not 1 <= len(c) <= 5 or set(c) - {"s", "b"}:
            errores.append(f"{d}: carriles {c}")
        if len(e.get("lineas", [])) != len(c) - 1 or set(e.get("lineas", [])) - set(LIN):
            errores.append(f"{d}: lineas {e.get('lineas')} para {len(c)} carriles")
        for v in e.get("vehiculos", []):
            if v.get("carril") != "arcen" and not (isinstance(v.get("carril"), int) and 1 <= v["carril"] <= len(c)):
                errores.append(f"{d}: carril {v.get('carril')}")
            if not 0 <= v.get("pos", -1) <= 1:
                errores.append(f"{d}: pos de {v.get('id')}")
        if e.get("senal") and e["senal"] not in SEN:
            errores.append(f"{d}: señal {e['senal']}")
    elif t == "semaforo":
        if e.get("luz") not in LUZ:
            errores.append(f"{d}: luz {e.get('luz')}")
    else:
        errores.append(f"{d}: escena {t}")


def leyes(l, d):
    for x in l:
        a, _, b = x.partition(":")
        if a not in LEY or b not in LEY[a]:
            errores.append(f"{d}: artículo {x} no existe")


def tema(p):
    t = json.loads(p.read_text(encoding="utf-8"))
    n = p.stem
    if t["id"] != n:
        errores.append(f"{n}: id {t['id']}")
    aps = {a["id"] for a in t["apartados"]}
    for a in t["apartados"]:
        d = f"{n}/{a['id']}"
        leyes(a.get("ley", []), d)
        for b in a["bloques"]:
            k = b["t"]
            if k in ("texto", "clave", "ojo", "nuevo"):
                if pal(b["v"]) > 75:
                    avisos.append(f"{d}: bloque de {pal(b['v'])} palabras")
            elif k == "lista":
                assert isinstance(b["v"], list)
            elif k == "tabla":
                if len(b["cab"]) > 3 or any(len(x) != len(b["cab"]) for x in b["filas"]):
                    errores.append(f"{d}: tabla descuadrada")
            elif k == "senales":
                for s in b["v"]:
                    if s not in SEN:
                        errores.append(f"{d}: señal {s}")
            elif k == "escena":
                escena(b["v"], d)
            else:
                errores.append(f"{d}: bloque {k}")
    pos, mas = collections.Counter(), 0
    for q in t["preguntas"]:
        d = f"{n}/{q['id']}"
        if q["id"] in vistos:
            errores.append(f"{d}: id repetido")
        vistos[q["id"]] = 1
        if len(q["o"]) != 3 or q["c"] not in (0, 1, 2) or len({o.strip().lower() for o in q["o"]}) != 3:
            errores.append(f"{d}: opciones")
        if pal(q["p"]) > 32:
            errores.append(f"{d}: enunciado de {pal(q['p'])} palabras")
        if max(map(pal, q["o"])) > 19:
            errores.append(f"{d}: opción de {max(map(pal, q['o']))} palabras")
        if pal(q["explica"]) > 55:
            errores.append(f"{d}: explicación de {pal(q['explica'])} palabras")
        if q.get("ap") not in aps:
            errores.append(f"{d}: apartado {q.get('ap')}")
        if q.get("dif") not in (1, 2, 3):
            errores.append(f"{d}: dif")
        leyes(q.get("ley", []), d)
        if not q.get("ley") and not (q.get("fuente") or {}).get("url"):
            errores.append(f"{d}: sin artículo ni fuente")
        if re.search(r"todas (las|son)|ambas (son|respuestas)|ninguna de las", " ".join(q["o"]).lower()):
            errores.append(f"{d}: opción comodín")
        im = q.get("imagen")
        if im:
            if "senal" in im and im["senal"] not in SEN:
                errores.append(f"{d}: señal {im['senal']}")
            if "agente" in im and im["agente"] not in AG:
                errores.append(f"{d}: agente {im['agente']}")
            if "escena" in im:
                escena(im["escena"], d)
        pos[q["c"]] += 1
        L = [len(o) for o in q["o"]]
        mas += L[q["c"]] == max(L) and L.count(max(L)) == 1
    N = len(t["preguntas"])
    if N and (max(pos.values()) > N * .45 or len(pos) < 3):
        errores.append(f"{n}: reparto de la correcta {dict(pos)}")
    if N and mas > N * .5:
        errores.append(f"{n}: la correcta es la más larga en {mas} de {N}")
    print(f"{n}: {len(aps)} apartados, {N} preguntas, correcta {dict(sorted(pos.items()))}, más larga {mas}, con imagen {sum('imagen' in q and bool(q['imagen']) for q in t['preguntas'])}")


for p in [Path(a) for a in sys.argv[1:]] or sorted((R / "temas").glob("*.json")):
    try:
        tema(p)
    except (KeyError, AssertionError, TypeError, ValueError) as e:
        errores.append(f"{p.stem}: formato roto ({type(e).__name__}: {e})")
for a in avisos:
    print("aviso:", a)
for e in errores:
    print("ERROR:", e)
sys.exit(bool(errores))
