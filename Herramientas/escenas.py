"""Dibuja las escenas vistas desde arriba (cruces, glorietas, rectas y semáforos).

    python3 Herramientas/escenas.py            todas las de Contenido/temas -> Contenido/escenas/<huella>.png
    python3 Herramientas/escenas.py hoja SAL   además, láminas de revisión
"""
import hashlib
import json
import math
import sys
from pathlib import Path

import cairocffi as cairo
import cv2
import numpy as np

R = Path(__file__).resolve().parent.parent / "Contenido"
W, H, K = 300, 220, 3
CX, CY = W / 2, H / 2
SUELO, ASFALTO, BORDILLO, BLANCO = (.80, .85, .77), (.36, .38, .41), (.93, .93, .91), (1, 1, 1)
COL = {"A": (.86, .17, .15), "B": (.13, .40, .83), "C": (.95, .67, .10), "D": (.16, .58, .36), "E": (.52, .33, .75), "F": (.25, .27, .3)}
TAM = {"coche": (18, 36), "moto": (8, 26), "bici": (7, 24), "camion": (22, 58), "bus": (22, 60), "ambulancia": (20, 42), "patinete": (7, 16), "tractor": (22, 32)}
ANG = {"S": -90, "E": 0, "N": 90, "O": 180}  # ángulo de cada rama, y hacia arriba
RUMBO = {"S": 0, "E": -90, "N": 180, "O": 90}  # giro del coche que llega por esa rama (0 = mira arriba)
_sen = {}


def huella(e):
    return "esc-" + hashlib.sha1(json.dumps(e, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:10]


def caja(c, x, y, w, h, r):
    c.new_sub_path()
    for a, (px, py) in enumerate(((x + w - r, y + r), (x + w - r, y + h - r), (x + r, y + h - r), (x + r, y + r))):
        c.arc(px, py, r, (a - 1) * math.pi / 2, a * math.pi / 2)
    c.close_path()


def rgb(c, col, a=1):
    c.set_source_rgba(*col, a)


def senal(c, cod, x, y, lado=30):
    if cod not in _sen:
        im = cv2.imread(str(R / f"senales/{cod}.png"))
        im = cv2.copyMakeBorder(im, 4, 4, 4, 4, cv2.BORDER_CONSTANT, value=(255, 255, 255))
        m = np.zeros((im.shape[0] + 2, im.shape[1] + 2), np.uint8)
        cv2.floodFill(im.copy(), m, (0, 0), 0, (14,) * 3, (14,) * 3, 4 | cv2.FLOODFILL_MASK_ONLY | (255 << 8))
        al = cv2.GaussianBlur(255 - m[1:-1, 1:-1], (3, 3), 0)
        pm = (np.dstack([im.astype(np.float32) * (al[..., None] / 255), al])).astype(np.uint8)
        _sen[cod] = np.ascontiguousarray(pm)
    a = _sen[cod]
    h, w = a.shape[:2]
    s = cairo.ImageSurface.create_for_data(bytearray(a.tobytes()), cairo.FORMAT_ARGB32, w, h, w * 4)
    k = lado / max(w, h)
    c.save()
    c.translate(x - w * k / 2, y - h * k / 2)
    c.scale(k, k)
    p = cairo.SurfacePattern(s)
    p.set_filter(cairo.FILTER_BEST)
    c.set_source(p)
    c.paint()
    c.restore()


def letra(c, t, x, y, r=7.2):
    c.arc(x, y, r, 0, 7)
    rgb(c, BLANCO)
    c.fill_preserve()
    c.set_line_width(.9)
    rgb(c, (.2, .22, .25))
    c.stroke()
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(r * 1.5)
    e = c.text_extents(t)
    c.move_to(x - e[2] / 2 - e[0], y - e[3] / 2 - e[1])
    rgb(c, (.1, .1, .12))
    c.show_text(t)


def persona(c, x, y, col=(.98, .8, .62), cuerpo=(.2, .25, .55)):
    c.new_path()
    c.save()
    c.translate(x, y)
    c.scale(1, .62)
    c.arc(0, 0, 6, 0, 7)
    c.restore()
    rgb(c, cuerpo)
    c.fill()
    c.arc(x, y, 3, 0, 7)
    rgb(c, col)
    c.fill()


def vehiculo(c, v, x, y, giro):
    t = v.get("v", "coche")
    w, h = TAM[t]
    col = COL.get(v["id"], COL["F"])
    c.save()
    c.translate(x, y)
    c.rotate(math.radians(giro))
    caja(c, -w / 2 + 1.5, -h / 2 + 2, w, h, min(w, 8) / 2.2)
    rgb(c, (0, 0, 0), .22)
    c.fill()
    if t in ("moto", "bici", "patinete"):
        for q in (-1, 1):
            caja(c, -1.6, q * h * .36 - h * .14, 3.2, h * .28, 1.4)
            rgb(c, (.08, .08, .1))
            c.fill()
        c.set_line_width(4.2 if t == "moto" else 2)
        c.move_to(0, -h * .3)
        c.line_to(0, h * .3)
        rgb(c, col)
        c.stroke()
        c.set_line_width(1.8)
        c.move_to(-5.5, -h * .24)
        c.line_to(5.5, -h * .24)
        rgb(c, (.15, .15, .17))
        c.stroke()
        c.save()
        c.scale(1, .7)
        c.arc(0, 2, 6.2, 0, 7)
        c.restore()
        rgb(c, col)
        c.fill()
    elif t == "camion":
        caja(c, -w / 2, -h / 2 + 15, w, h - 15, 2)
        rgb(c, (.93, .93, .94))
        c.fill()
        caja(c, -w / 2 + .5, -h / 2, w - 1, 13.5, 3.5)
        rgb(c, col)
        c.fill()
        caja(c, -w / 2 + 2.5, -h / 2 + 2.5, w - 5, 4, 1.5)
        rgb(c, (.16, .2, .26))
        c.fill()
    elif t == "tractor":
        for q in (-1, 1):
            caja(c, q * 9 - 3, 0, 6, 16, 2)
            rgb(c, (.1, .1, .1))
            c.fill()
            caja(c, q * 7 - 2, -15, 4, 8, 1.5)
            c.fill()
        caja(c, -5, -16, 10, 28, 3)
        rgb(c, col)
        c.fill()
    else:
        caja(c, -w / 2, -h / 2, w, h, 3 if t == "bus" else 5.5)
        rgb(c, (.97, .97, .97) if t == "ambulancia" else col)
        c.fill()
        cr = (.15, .19, .25)
        if t == "bus":
            caja(c, -w / 2 + 2, -h / 2 + 2, w - 4, 6, 1.5)
            rgb(c, cr)
            c.fill()
            for q in (-10, 14):
                caja(c, -5, q, 10, 9, 1.5)
                rgb(c, (0, 0, 0), .16)
                c.fill()
        else:
            for (y0, w0, w1, a) in ((-h * .27, w * .40, w * .34, h * .13), (h * .24, w * .32, w * .38, h * .1)):
                c.move_to(-w0, y0)
                c.line_to(w0, y0)
                c.line_to(w1, y0 + a)
                c.line_to(-w1, y0 + a)
                c.close_path()
                rgb(c, cr)
                c.fill()
            for q in (-1, 1):
                caja(c, q * w * .33 - 2.2, -h / 2 + .8, 4.4, 2.6, 1)
                rgb(c, (1, .96, .75))
                c.fill()
        if t == "ambulancia":
            c.rectangle(-w / 2, h * .12, w, 4)
            rgb(c, (.88, .15, .13))
            c.fill()
            for q, k in ((-1, (.1, .35, 1)), (1, (1, .2, .2))):
                caja(c, q * 4 - 3, -h * .12, 6, 3.4, 1)
                rgb(c, k)
                c.fill()
    c.restore()
    if t in ("moto", "bici", "patinete"):
        a = math.radians(giro)
        letra(c, v["id"], x - 12 * math.cos(a), y - 12 * math.sin(a), 6.4)
    else:
        letra(c, v["id"], x, y + (4 if t in ("camion", "bus") else 0))


def punta(c, x, y, a, col, s=8):
    c.move_to(x + math.cos(a) * s, y + math.sin(a) * s)
    for q in (2.5, -2.5):
        c.line_to(x + math.cos(a + q) * s, y + math.sin(a + q) * s)
    c.close_path()
    rgb(c, col)
    c.fill()


def trazo(c, pts, col):
    """Flecha por una lista de puntos, con borde blanco."""
    a = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    for g, k in ((5.4, BLANCO), (3, col)):
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.set_line_width(g)
        rgb(c, k)
        c.stroke()
        punta(c, *pts[-1], a, k, 10 if g > 4 else 7.5)
    c.set_line_cap(cairo.LINE_CAP_BUTT)


def bez(a, b, d, n=18):
    return [((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * b[0] + t * t * d[0], (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * b[1] + t * t * d[1]) for t in (i / n for i in range(n + 1))]


def girar(rama, x, y):
    """Pasa de coordenadas de la rama S (x a la derecha, y hacia fuera) a la pantalla."""
    a = math.radians({"S": 0, "E": -90, "N": 180, "O": 90}[rama])
    return CX + x * math.cos(a) - y * math.sin(a), CY + x * math.sin(a) + y * math.cos(a)


def en_rama(c, rama):
    c.save()
    c.translate(CX, CY)
    c.rotate(math.radians({"S": 0, "E": -90, "N": 180, "O": 90}[rama]))


def discontinua(c, x0, y0, x1, y1, d=(9, 8), g=2, col=BLANCO):
    c.set_dash(d)
    c.set_line_width(g)
    c.move_to(x0, y0)
    c.line_to(x1, y1)
    rgb(c, col)
    c.stroke()
    c.set_dash([])


def brazo(c, rama, m, dentro, e):
    """Asfalto y marcas de una rama; m = medio ancho, dentro = distancia del centro a la que empieza el cruce."""
    en_rama(c, rama)
    paso = rama in e.get("peatones", [])
    s = e.get("senales", {}).get(rama)
    fin = dentro + (22 if paso else 0)
    c.set_line_width(2.2)
    c.move_to(0, fin + 6)
    c.line_to(0, 200)
    rgb(c, BLANCO)
    c.stroke()
    if paso:
        x = -m + 4
        while x < m - 3:
            c.rectangle(x, dentro + 5, 5, 14)
            rgb(c, BLANCO)
            c.fill()
            x += 9.4
    if s == "R-1":
        x = 3
        while x < m - 4:
            c.rectangle(x, fin + 3, 5, 3.4)
            rgb(c, BLANCO)
            c.fill()
            x += 7.6
    elif s == "R-2" or e.get("semaforos", {}).get(rama):
        c.rectangle(2, fin + 2.5, m - 4, 4.4)
        rgb(c, BLANCO)
        c.fill()
    c.restore()
    return fin


def adornos(c, e, m, base):
    for r in e.get("peatones", []):
        persona(c, *girar(r, -m * .45, base + 12))
        persona(c, *girar(r, m + 9, base + 12), cuerpo=(.6, .25, .3))
    for r, s in e.get("senales", {}).items():
        senal(c, s, *girar(r, m + 20, base + (30 if r in e.get("peatones", []) else 18)), 32)
    for r, l in e.get("semaforos", {}).items():
        x, y = girar(r, m + (46 if r in e.get("senales", {}) else 13), base + 14)
        caja(c, x - 7, y - 17, 14, 34, 4)
        rgb(c, (.1, .1, .12))
        c.fill()
        for i, (n, k) in enumerate((("roja", (1, .2, .16)), ("amarilla", (1, .7, .1)), ("verde", (.15, .85, .4)))):
            c.arc(x, y - 10 + i * 10, 3.9, 0, 7)
            on = l.split("-")[0] in (n, {"roja": "rojo"}.get(n))
            rgb(c, k if on else (.27, .27, .29))
            c.fill()


def cruce(c, e):
    ra, m = e.get("ramas", "NSEO"), 32
    for g, k in ((m + 3, BORDILLO), (m, ASFALTO)):
        for r in ra:
            en_rama(c, r)
            c.rectangle(-g, -m if r in ra else 0, 2 * g, 260)
            rgb(c, k)
            c.fill()
            c.restore()
    c.rectangle(CX - m, CY - m, 2 * m, 2 * m)
    rgb(c, ASFALTO)
    c.fill()
    fin = {r: brazo(c, r, m, m, e) for r in ra}
    for v in e.get("vehiculos", []):
        r = v["rama"]
        largo = TAM[v.get("v", "coche")][1]
        y0 = fin[r] + 10 + largo / 2
        v["_p"] = girar(r, 16, y0)
        if v.get("va") and v["va"] != r:
            a, d = girar(r, 16, y0 - largo / 2 - 3), girar(v["va"], -16, m + 12)
            q = {"S": "N", "N": "S", "E": "O", "O": "E"}[r]
            if v["va"] == q:
                pts = [a, d]
            else:
                ce = girar(r, 16, m), girar(v["va"], -16, m)
                esq = (ce[0][0], ce[1][1]) if r in "NS" else (ce[1][0], ce[0][1])
                pts = [a] + bez(ce[0], esq, ce[1]) + [d]
            trazo(c, pts, COL.get(v["id"], COL["F"]))
        elif v.get("va") == r:
            a, b = girar(r, 16, y0 - largo / 2 - 3), girar(r, 16, 6)
            pts = [a, b] + [girar(r, 16 * math.cos(t), 6 - 14 * math.sin(t)) for t in (i * math.pi / 14 for i in range(15))] + [girar(r, -16, m + 12)]
            trazo(c, pts, COL.get(v["id"], COL["F"]))
    for v in e.get("vehiculos", []):
        vehiculo(c, v, *v.pop("_p"), RUMBO[v["rama"]])
    adornos(c, e, m, m)


def glorieta(c, e):
    ra, n = e.get("ramas", "NSEO"), e.get("carriles", 1)
    m, ri, ancho = 24, 34 if n == 1 else 26, 32 if n == 1 else 22
    ro = ri + ancho * n
    for g, k in ((3, BORDILLO), (0, ASFALTO)):
        for r in ra:
            en_rama(c, r)
            c.rectangle(-m - g, 0, 2 * (m + g), 260)
            rgb(c, k)
            c.fill()
            c.restore()
        c.arc(CX, CY, ro + g, 0, 7)
        rgb(c, k)
        c.fill()
    c.arc(CX, CY, ri, 0, 7)
    rgb(c, BORDILLO)
    c.fill()
    c.arc(CX, CY, ri - 3, 0, 7)
    rgb(c, (.45, .66, .42))
    c.fill()
    for x, y, r in ((0, 0, ri * .36), (-ri * .4, ri * .25, ri * .2), (ri * .42, -ri * .2, ri * .17)):
        c.arc(CX + x, CY + y, r, 0, 7)
        rgb(c, (.27, .5, .3))
        c.fill()
    if n == 2:
        c.arc(CX, CY, ri + ancho, 0, 7)
        c.set_dash((9, 8))
        c.set_line_width(2)
        rgb(c, BLANCO)
        c.stroke()
        c.set_dash([])
    base = ro - 2
    for r in ra:
        brazo(c, r, m, base, e)
    pol = lambda rad, g: (CX + rad * math.cos(math.radians(g)), CY - rad * math.sin(math.radians(g)))
    radio = lambda k: ro - ancho * (k - .5)
    for v in e.get("vehiculos", []):
        largo = TAM[v.get("v", "coche")][1]
        k = min(v.get("carril", 1), n)
        rad = radio(k)
        col = COL.get(v["id"], COL["F"])
        if v.get("dentro"):
            g0 = ANG[v["dentro"]] - 4
            v["_p"], v["_g"] = pol(rad, g0), -g0
            ini, pts = g0 + math.degrees((largo / 2 + 3) / rad), []
        else:
            r = v["rama"]
            y0 = base + 10 + largo / 2 + (22 if r in e.get("peatones", []) else 0)
            v["_p"], v["_g"] = girar(r, 12, y0), RUMBO[r]
            ini = ANG[r] + 24
            a, b = girar(r, 12, y0 - largo / 2 - 3), pol(rad, ini)
            pts = bez(a, girar(r, 13, rad * .96), b, 8)
        if v.get("va"):
            s = ANG[v["va"]]
            sal = s - 24
            while sal <= ini - (0 if v.get("dentro") else 1):
                sal += 360
            if sal - ini > 340 and v.get("dentro") == v["va"]:
                sal -= 360
            q = max(2, int((sal - ini) / 6))
            pts += [pol(rad, ini + (sal - ini) * i / q) for i in range(q + 1)]
            pts += bez(pts[-1], girar(v["va"], -13, rad * .96), girar(v["va"], -12, min(ro + 14, 96)), 8)[1:]
            trazo(c, pts, col)
    for v in e.get("vehiculos", []):
        vehiculo(c, v, *v.pop("_p"), v.pop("_g"))
    adornos(c, e, m, base)


def recta(c, e):
    ca, li, med = e["carriles"], e.get("lineas", []), e.get("mediana", 0)
    a = 34
    arc = 20 if e.get("arcen", True) else 0
    tot = len(ca) * a + (16 if med else 0) + 2 * arc + (0 if arc else 6)
    x0 = CX - tot / 2 - (18 if e.get("senal") else 0)
    c.rectangle(x0 - 3, 0, tot + 6, H)
    rgb(c, BORDILLO)
    c.fill()
    c.rectangle(x0, 0, tot, H)
    rgb(c, ASFALTO)
    c.fill()
    xs, x = [], x0 + (arc or 3)
    linea = lambda x: (c.rectangle(x - 1.1, 0, 2.2, H), rgb(c, BLANCO), c.fill())
    if arc:
        linea(x)
    for i in range(len(ca)):
        xs.append(x + a / 2)
        x += a
        if med == i + 1 and i + 1 < len(ca):
            linea(x)
            c.rectangle(x + 3, 0, 10, H)
            rgb(c, (.45, .66, .42))
            c.fill()
            x += 16
            linea(x)
        elif i < len(li):
            t = li[i]
            if t == "discontinua":
                discontinua(c, x, 4, x, H, (16, 13))
            elif t == "continua":
                linea(x)
            elif t == "doble":
                linea(x - 2.3)
                linea(x + 2.3)
            else:
                iz = t == "mixta-izq"
                linea(x + (2.4 if iz else -2.4))
                discontinua(c, x + (-2.4 if iz else 2.4), 4, x + (-2.4 if iz else 2.4), H, (16, 13))
    if arc:
        linea(x)
    for i, s in enumerate(ca):
        for yy in (30, 190) if len(e.get("vehiculos", [])) < 1 else (14,):
            c.save()
            c.translate(xs[i], yy)
            c.rotate(0 if s == "s" else math.pi)
            for p, q in (((-1.4, -2), (2.8, 13)),):
                c.rectangle(*p, *q)
            rgb(c, BLANCO, .6)
            c.fill()
            c.move_to(0, -10)
            c.line_to(5, -1)
            c.line_to(-5, -1)
            c.close_path()
            c.fill()
            c.restore()
    ps = []
    for v in e.get("vehiculos", []):
        k = v["carril"]
        largo = TAM[v.get("v", "coche")][1]
        baja = k != "arcen" and ca[k - 1] == "b"
        px = x + arc / 2 if k == "arcen" else xs[k - 1]
        if v.get("v") in ("bici", "patinete") and k != "arcen":
            px += -8 if baja else 8
        px += {"izq": -7.5, "der": 7.5}.get(v.get("lado"), 0) * (-1 if baja else 1)
        py = H - 26 - v["pos"] * (H - 60)
        ps.append((v, px, py, 180 if baja else 0))
        f = v.get("flecha")
        if f:
            s = -1 if not baja else 1
            y1 = py + s * (largo / 2 + 3)
            if f == "recto":
                trazo(c, [(px, y1), (px, y1 + s * 30)], COL.get(v["id"], COL["F"]))
            else:
                d = (-1 if f == "izq" else 1) * (1 if not baja else -1) * a
                u = [i / 16 for i in range(17)]
                trazo(c, [(px + d * (3 * t * t - 2 * t ** 3), y1 + s * 44 * t) for t in u] + [(px + d, y1 + s * 50)], COL.get(v["id"], COL["F"]))
    for v, px, py, g in ps:
        vehiculo(c, v, px, py, g)
    if e.get("senal"):
        senal(c, e["senal"], min(x + arc + 32, W - 28), 60, 46)


def semaforo(c, e):
    l = e["luz"]
    rojo, ama, ver, apag, bl = (1, .22, .17), (1, .70, .08), (.13, .84, .42), (.20, .21, .23), (.97, .97, 1)
    fig = (.11, .12, .14)

    def foco(x, y, r, k, on, inter=False):
        if on:
            for i in range(5, 0, -1):
                c.arc(x, y, r + i * 2.6, 0, 7)
                rgb(c, k, .06)
                c.fill()
        c.arc(x, y, r, 0, 7)
        rgb(c, k if on else apag)
        c.fill()
        if inter:
            c.set_line_width(3)
            for g in range(0, 360, 30):
                q = math.radians(g)
                c.move_to(x + math.cos(q) * (r + 6), y + math.sin(q) * (r + 6))
                c.line_to(x + math.cos(q) * (r + 13), y + math.sin(q) * (r + 13))
                rgb(c, k)
                c.stroke()

    def flecha(x, y, ang, s, k):
        c.save()
        c.translate(x, y)
        c.rotate(math.radians(ang))
        c.move_to(-s, 0)
        c.line_to(s * .5, 0)
        c.set_line_width(s * .3)
        rgb(c, k)
        c.stroke()
        c.move_to(s, 0)
        c.line_to(s * .15, -s * .62)
        c.line_to(s * .15, s * .62)
        c.close_path()
        c.fill()
        c.restore()
    rgb(c, (.62, .75, .88))
    c.paint()
    if l in ("aspa", "flecha-abajo", "flecha-oblicua"):
        c.rectangle(0, 40, W, 10)
        rgb(c, (.5, .53, .57))
        c.fill()
        caja(c, CX - 55, 44, 110, 110, 10)
        rgb(c, fig)
        c.fill()
        if l == "aspa":
            c.set_line_width(13)
            c.set_line_cap(cairo.LINE_CAP_ROUND)
            for s in (1, -1):
                c.move_to(CX - 28, 99 - 28 * s)
                c.line_to(CX + 28, 99 + 28 * s)
                rgb(c, rojo)
                c.stroke()
        else:
            flecha(CX, 99, 90 if l == "flecha-abajo" else 45, 36, ver if l == "flecha-abajo" else bl)
        return
    n = 2 if l.startswith("peaton") or l == "roja-int" else 3
    r = 27 if n == 3 else 34
    if l == "roja-int":
        c.rectangle(CX - 4, 110, 8, 120)
        rgb(c, (.45, .47, .5))
        c.fill()
        caja(c, CX - 92, 60, 184, 84, 16)
        rgb(c, fig)
        c.fill()
        foco(CX - 46, 102, 28, rojo, True, True)
        foco(CX + 46, 102, 28, rojo, False)
        return
    alto = n * (2 * r + 9) + 11
    y0 = CY - alto / 2
    c.rectangle(CX - 4, CY, 8, 130)
    rgb(c, (.45, .47, .5))
    c.fill()
    caja(c, CX - r - 12, y0, 2 * r + 24, alto, 16)
    rgb(c, fig)
    c.fill()
    ys = [y0 + 10 + r + i * (2 * r + 9) for i in range(n)]
    if l.startswith("bus"):
        for i, y in enumerate(ys):
            foco(CX, y, r, apag, False)
        i = 1 if l == "bus-horizontal" else 2
        c.set_line_width(9)
        c.move_to(CX - (19 if i == 1 else 0), ys[i] - (0 if i == 1 else 19))
        c.line_to(CX + (19 if i == 1 else 0), ys[i] + (0 if i == 1 else 19))
        rgb(c, bl)
        c.stroke()
        return
    if n == 2:
        for i, k in enumerate((rojo, ver)):
            foco(CX, ys[i], r, apag, False)
            if (l == "peaton-rojo") == (i == 0):
                x, y = CX, ys[i]
                rgb(c, k)
                c.arc(x, y - 20, 5.5, 0, 7)
                c.fill()
                c.set_line_cap(cairo.LINE_CAP_ROUND)
                c.set_line_width(6.5)
                seg = [((0, -11), (0, 5)), ((-3, 5), (-4, 23)), ((3, 5), (4, 23)), ((-7, -9), (-8, 5)), ((7, -9), (8, 5))] if i == 0 else [((1, -11), (0, 5)), ((0, 5), (-9, 22)), ((0, 5), (9, 21)), ((0, -9), (-10, 2)), ((1, -9), (11, 0))]
                for p, q in seg:
                    c.move_to(x + p[0], y + p[1])
                    c.line_to(x + q[0], y + q[1])
                    c.stroke()
        return
    b = l.split("-")[0]
    if l == "flecha-verde-der":
        foco(CX, ys[0], r, rojo, True)
        foco(CX, ys[1], r, ama, False)
        c.arc(CX, ys[2], r, 0, 7)
        rgb(c, (.05, .05, .06))
        c.fill()
        flecha(CX, ys[2], 0, 19, ver)
    elif l == "flecha-negra-roja-izq":
        foco(CX, ys[0], r, rojo, True)
        flecha(CX, ys[0], 180, 18, (.07, .07, .08))
        foco(CX, ys[1], r, ama, False)
        foco(CX, ys[2], r, ver, False)
    else:
        for i, (q, k) in enumerate((("roja", rojo), ("amarilla", ama), ("verde", ver))):
            foco(CX, ys[i], r, k, b == q, b == q and l.endswith("-int"))


def dibuja(e, sal):
    e = json.loads(json.dumps(e))
    s = cairo.ImageSurface(cairo.FORMAT_RGB24, W * K, H * K)
    c = cairo.Context(s)
    c.scale(K, K)
    rgb(c, (.82, .83, .82) if e.get("poblado") else SUELO)
    c.paint()
    {"cruce": cruce, "glorieta": glorieta, "recta": recta, "semaforo": semaforo}[e["tipo"]](c, e)
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(H * K, W * K, 4)[..., :3]
    cv2.imwrite(str(sal), a, [cv2.IMWRITE_PNG_COMPRESSION, 9])


def todas():
    for f in sorted((R / "temas").glob("*.json")):
        t = json.loads(f.read_text(encoding="utf-8"))
        for ap in t["apartados"]:
            for b in ap["bloques"]:
                if b["t"] == "escena":
                    yield f"{t['id']}/{ap['id']}", b["v"], b.get("pie", ""), None
        for q in t["preguntas"]:
            if (q.get("imagen") or {}).get("escena"):
                yield q["id"], q["imagen"]["escena"], q["p"], q


if __name__ == "__main__":
    d = R / "escenas"
    d.mkdir(exist_ok=True)
    hechas, lista = set(), list(todas())
    for _, e, _, _ in lista:
        h = huella(e)
        if h not in hechas:
            dibuja(e, d / f"{h}.png")
            hechas.add(h)
    for f in d.glob("esc-*.png"):
        if f.stem not in hechas:
            f.unlink()
    print(len(hechas), "escenas")
    if len(sys.argv) > 2:
        from PIL import Image, ImageDraw, ImageFont
        import textwrap
        fu = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
        for p in range(0, len(lista), 12):
            o = Image.new("RGB", (4 * 460, 3 * 480), "white")
            dr = ImageDraw.Draw(o)
            for i, (n, e, txt, q) in enumerate(lista[p:p + 12]):
                x, y = i % 4 * 460 + 5, i // 4 * 480 + 5
                o.paste(Image.open(d / f"{huella(e)}.png").resize((450, 330)), (x, y))
                t = f"{n}: {txt}" + ("" if not q else "".join(f"\n{'>' if k == q['c'] else ' '} {v}" for k, v in enumerate(q["o"])))
                dr.text((x, y + 334), "\n".join(l for s in t.split("\n") for l in textwrap.wrap(s, 62)), font=fu, fill="black")
            o.save(f"{sys.argv[2]}-{p // 12:02}.jpg", quality=85)
