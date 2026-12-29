"""Junta temas, señales, leyes citadas e imágenes en lo que viaja dentro de la app: Glorieta/Contenido/."""
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

import cv2

sys.path.insert(0, str(Path(__file__).parent))
import escenas

R = Path(__file__).resolve().parent.parent
C, S = R / "Contenido", R / "Glorieta/Contenido"
REVISADO = "2026-12-29"
ICONO = {"01": "S-1a", "02": "R-404", "03": "P-19", "04": "R-301", "05": "S-61a", "06": "R-1", "07": "S-22", "08": "R-305",
         "09": "R-308", "10": "R-413", "11": "P-3", "12": "P-50", "13": "R-417", "14": "P-20a", "15": "S-103", "16": "S-105",
         "17": "P-21a", "18": "S-16", "19": "S-100"}
LEYES = {"rgc": ("Reglamento General de Circulación", "BOE-A-2003-23514"), "ltsv": ("Ley sobre Tráfico y Seguridad Vial", "BOE-A-2015-11722"),
         "rgcond": ("Reglamento General de Conductores", "BOE-A-2009-9481"), "rgv": ("Reglamento General de Vehículos", "BOE-A-1999-1826"),
         "itv": ("Real Decreto de la inspección técnica", "BOE-A-2017-12841"), "seguro": ("Ley de responsabilidad civil y seguro", "BOE-A-2004-18911"),
         "zbe": ("Real Decreto de zonas de bajas emisiones", "BOE-A-2022-22689"), "penal": ("Código Penal", "BOE-A-1995-25444")}
ANEXO = {"rgc:A1": "Anexo I.1. Señales de los agentes", "rgc:A2": "Anexo I.2. Señalización circunstancial", "rgc:A3": "Anexo I.3. Balizamiento",
         "rgc:A4": "Anexo I.4. Semáforos", "rgc:A5": "Anexo I.5. Catálogo de señales", "rgc:A6": "Anexo I.6. Marcas viales"}
AG = {"brazo-arriba": (1, 55, 0, 145, 140), "brazos-extendidos": (1, 280, 0, 502, 140), "luz-balanceo": (1, 588, 0, 692, 140),
      "brazo-abajo-arriba": (1, 50, 255, 162, 397), "silbato": (1, 580, 255, 695, 398),
      "moto-bandera-roja": (2, 52, 10, 172, 156), "moto-bandera-verde": (2, 252, 10, 370, 156), "moto-bandera-amarilla": (2, 412, 10, 525, 156),
      "moto-brazo-abajo": (2, 578, 10, 685, 156), "coche-luz-roja": (2, 12, 250, 192, 407)}
AG_D = {"brazo-arriba": "Agente con un brazo levantado en vertical", "brazos-extendidos": "Agente con uno o los dos brazos extendidos en horizontal",
        "luz-balanceo": "Agente que balancea una luz roja o amarilla", "brazo-abajo-arriba": "Agente con el brazo extendido que lo mueve de arriba abajo",
        "silbato": "Agente que toca el silbato", "moto-bandera-roja": "Agente en moto con una bandera roja", "moto-bandera-verde": "Agente en moto con una bandera verde",
        "moto-bandera-amarilla": "Agente en moto con una bandera amarilla", "moto-brazo-abajo": "Agente en moto con el brazo extendido hacia abajo, inclinado y fijo",
        "coche-luz-roja": "Coche de policía con luz roja intermitente hacia delante"}
VEH = {"coche": "coche", "moto": "moto", "bici": "bicicleta", "camion": "camión", "bus": "autobús", "ambulancia": "ambulancia", "patinete": "patinete", "tractor": "tractor"}
LADO = {"S": "abajo", "N": "arriba", "E": "la derecha", "O": "la izquierda"}
LUZ = {"roja": "luz roja fija", "roja-int": "luz roja intermitente", "amarilla": "luz amarilla fija", "amarilla-int": "luz amarilla intermitente", "verde": "luz verde fija",
       "flecha-verde-der": "luz roja y flecha verde a la derecha", "flecha-negra-roja-izq": "flecha negra a la izquierda sobre luz roja", "aspa": "aspa roja sobre un carril",
       "flecha-abajo": "flecha verde hacia abajo sobre un carril", "flecha-oblicua": "flecha blanca oblicua sobre un carril", "peaton-rojo": "peatón rojo", "peaton-verde": "peatón verde",
       "bus-horizontal": "franja blanca horizontal", "bus-vertical": "franja blanca vertical"}



def familia(c):
    n = int(re.search(r"\d+", c)[0])
    if c[0] == "P":
        return "peligro"
    if c[0] == "R":
        return "prioridad" if n < 100 else "prohibicion" if n < 400 else "obligacion" if n < 500 else "fin"
    return "indicacion" if n < 50 else "carriles" if n < 100 else "servicio" if n < 200 else "orientacion" if n < 800 else "panel" if n < 900 else "otras"


def limpio(t):
    t = re.sub(r"\s+", " ", t).strip()
    return re.sub(r"\boO\b", "o", t).replace(" ,", ",").replace("( ", "(").replace(" )", ")")


def describe(e):
    t = e["tipo"]
    if t == "semaforo":
        return "Semáforo con " + LUZ[e["luz"]] + "."
    f = []
    if t == "recta":
        s, b = e["carriles"].count("s"), e["carriles"].count("b")
        f.append(f"Vía vista desde arriba con {s} {'carril' if s == 1 else 'carriles'} en tu sentido" + (f" y {b} en el contrario." if b else "."))
        li = {"continua": "continua", "discontinua": "discontinua", "doble": "doble continua", "mixta-izq": "doble, discontinua en el lado izquierdo", "mixta-der": "doble, discontinua en el lado derecho"}
        for i, l in enumerate(e.get("lineas", [])):
            f.append(f"Entre los carriles {i + 1} y {i + 2}, una mediana." if e.get("mediana") == i + 1 else f"Entre los carriles {i + 1} y {i + 2}, línea {li[l]}.")
        for v in sorted(e.get("vehiculos", []), key=lambda v: v["pos"]):
            d = f"{VEH[v.get('v', 'coche')].capitalize()} {v['id']} " + ("por el arcén" if v["carril"] == "arcen" else f"en el carril {v['carril']}")
            if v.get("flecha"):
                d += {"izq": ", se mueve a la izquierda", "der": ", se mueve a la derecha", "recto": ", sigue recto"}[v["flecha"]]
            f.append(d + ".")
        if e.get("senal"):
            f.append(f"Señal {e['senal']} a la derecha.")
        return " ".join(f)
    f.append({"cruce": "Cruce", "glorieta": f"Glorieta de {'dos carriles' if e.get('carriles') == 2 else 'un carril'}"}[t] + " visto desde arriba." if t == "cruce" else f"Glorieta de {'dos carriles' if e.get('carriles') == 2 else 'un carril'} vista desde arriba.")
    q = {"S": "ONE", "E": "SON", "N": "ESO", "O": "NES"}
    for v in e.get("vehiculos", []):
        n = f"{VEH[v.get('v', 'coche')].capitalize()} {v['id']} "
        if v.get("dentro"):
            f.append(n + f"ya circula dentro, a la altura de la salida de {LADO[v['dentro']]}" + (f", y sale por {LADO[v['va']]}." if v.get("va") else "."))
        else:
            g = ""
            if v.get("va"):
                g = ", da la vuelta" if v["va"] == v["rama"] else ", " + ("gira a la izquierda", "sigue recto", "gira a la derecha")[q[v["rama"]].index(v["va"])] if t == "cruce" else f", sale por {LADO[v['va']]}"
            f.append(n + f"llega desde {LADO[v['rama']]}{g}.")
    for r, s in e.get("senales", {}).items():
        f.append(f"Señal {s} en la entrada de {LADO[r]}.")
    for r, l in e.get("semaforos", {}).items():
        f.append(f"Semáforo {l.replace('-int', ' intermitente')} en la entrada de {LADO[r]}.")
    for r in e.get("peatones", []):
        f.append(f"Peatones cruzando por el paso de {LADO[r]}.")
    return " ".join(f)


# --- señales
leidas = json.loads((C / "senales-leidas.json").read_text(encoding="utf-8"))
arreglos = json.loads((C / "senales-arreglos.json").read_text(encoding="utf-8")) if (C / "senales-arreglos.json").exists() else {}
sen = []
for s in leidas:
    a = arreglos.get(s["codigo"], {})
    if a.get("fuera"):
        continue
    sen.append(dict(codigo=s["codigo"], nombre=limpio(a.get("nombre", s["nombre"])).rstrip("."), definicion=limpio(a.get("definicion", s["definicion"])), familia=familia(s["codigo"])))
nombres = [s["nombre"] for s in sen]
for s in sen:
    s["test"] = s["familia"] in ("peligro", "prioridad", "prohibicion", "obligacion", "fin", "indicacion", "servicio") and nombres.count(s["nombre"]) == 1 and not arreglos.get(s["codigo"], {}).get("notest")

# --- temas
S.mkdir(parents=True, exist_ok=True)
for d in ("senales", "escenas", "agentes"):
    (S / d).mkdir(exist_ok=True)
subprocess.run([sys.executable, str(R / "Herramientas/escenas.py")], check=True)
temas, citadas, usadas = [], set(), set()


def imagen(im):
    if "senal" in im:
        return "senales/" + im["senal"], f"Señal {im['senal']}."
    if "agente" in im:
        return "agentes/" + im["agente"], AG_D[im["agente"]] + "."
    h = escenas.huella(im["escena"])
    usadas.add(h)
    return "escenas/" + h, describe(im["escena"])


for f in sorted((C / "temas").glob("*.json")):
    t = json.loads(f.read_text(encoding="utf-8"))
    aps = []
    for a in t["apartados"]:
        bs = []
        for b in a["bloques"]:
            k, v = b["t"], b.get("v")
            if k == "escena":
                h, d = imagen({"escena": v})
                bs.append(dict(tipo=k, imagen=h, texto=b.get("pie", ""), lista=[d]))
            elif k == "tabla":
                bs.append(dict(tipo=k, cabecera=b["cab"], filas=b["filas"]))
            else:
                bs.append(dict(tipo=k, **({"lista": v} if isinstance(v, list) else {"texto": v})))
        aps.append(dict(id=a["id"], titulo=a["titulo"], ley=a.get("ley", []), bloques=bs))
        citadas.update(a.get("ley", []))
    ps = []
    for q in t["preguntas"]:
        im, d = imagen(q["imagen"]) if q.get("imagen") else (None, None)
        ps.append(dict(id=q["id"], tema=t["id"], apartado=q["ap"], enunciado=q["p"], opciones=q["o"], correcta=q["c"], explica=q["explica"], ley=q.get("ley", []),
                       fuente=q.get("fuente"), dificultad=q["dif"], imagen=im, descripcion=d))
        citadas.update(q.get("ley", []))
    temas.append(dict(id=t["id"], titulo=t["titulo"], resumen=t["resumen"], senal=ICONO[t["id"][:2]], apartados=aps, preguntas=ps))

# --- artículos citados, con su texto
arts = {}
bloques = {l: json.loads((C / f"leyes/{l}.json").read_text(encoding="utf-8")) for l in LEYES}
for x in sorted(citadas):
    l, b = x.split(":")
    v = bloques[l][b]
    ps = [re.sub(r"\s*\[img [^\]]+\]", "", p).strip(" |") for p in v["texto"]]
    ps = [p for p in ps if p]
    tit = ANEXO.get(x) or (ps[0] if ps[0].startswith(("Artículo", "ANEXO", "Disposición")) else v["titulo"])
    if ps and ps[0] == tit:
        ps = ps[1:]
    if x not in ANEXO and re.match(r"anexo", tit, re.I):
        tit = re.sub(r"^anexo", "Anexo", tit, flags=re.I).rstrip(".") + ". " + LEYES[l][0]
    arts[x] = dict(titulo=tit.rstrip("."), ley=LEYES[l][0], desde=v["desde"], texto=ps, url=f"https://www.boe.es/buscar/act.php?id={LEYES[l][1]}#{b}")

(S / "contenido.json").write_text(json.dumps(dict(revisado=REVISADO, temas=temas, senales=sen, articulos=arts, parecidas=json.loads((C / "parecidas.json").read_text(encoding="utf-8"))), ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
for s in sen:
    shutil.copyfile(C / f"senales/{s['codigo']}.png", S / f"senales/{s['codigo']}.png")
for f in (S / "escenas").glob("*.png"):
    if f.stem not in usadas:
        f.unlink()
for h in usadas:
    shutil.copyfile(C / f"escenas/{h}.png", S / f"escenas/{h}.png")
for n, (h, *q) in AG.items():
    im = cv2.imread(str(C / f"agentes-{h}.png"))
    k = im.shape[1] / 720
    x0, y0, x1, y1 = (round(v * k) for v in q)
    cv2.imwrite(str(S / f"agentes/{n}.png"), im[y0:y1, x0:x1])
print(f"{len(temas)} temas, {sum(len(t['preguntas']) for t in temas)} preguntas, {len(sen)} señales ({sum(s['test'] for s in sen)} en test), {len(arts)} artículos, {len(usadas)} escenas")
print("json", (S / "contenido.json").stat().st_size // 1024, "KB; total", sum(f.stat().st_size for f in S.rglob("*") if f.is_file()) // 1024, "KB")
