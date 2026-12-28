"""Lee las láminas del catálogo oficial (RD 465/2025) y saca cada señal: código, nombre, definición y recorte.

Escribe Contenido/senales-leidas.json; el recorte se guarda en Contenido/recortes/<código>.png.
"""
import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np

R = Path(__file__).resolve().parent.parent / "Contenido"
SAL = R / "recortes"
SAL.mkdir(exist_ok=True)


def ocr(im, psm):
    im = cv2.resize(im, None, fx=2, fy=2, interpolation=cv2.INTER_CUBIC)
    im = cv2.copyMakeBorder(im, 20, 20, 20, 20, cv2.BORDER_CONSTANT, value=(255, 255, 255))
    ok, b = cv2.imencode(".png", im)
    t = subprocess.run(["tesseract", "-", "-", "-l", "spa", "--psm", str(psm)], input=b.tobytes(), capture_output=True).stdout.decode()
    return re.sub(r"\s+", " ", re.sub(r"-\n(?=[a-zñáéíóú])", "", t)).strip()


def lamina(f):
    im = cv2.imread(str(f))
    g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
    H, W = g.shape
    n, _, st, _ = cv2.connectedComponentsWithStats((g > 170).astype(np.uint8), connectivity=4)
    celdas = [tuple(int(v) for v in s[:4]) for s in st[1:] if s[2] > 60 and s[3] > 45 and s[2] < W * .97 and s[4] > s[2] * s[3] * .3 and s[3] < H * .9]
    izq = sorted([c for c in celdas if c[0] < W * .11 and c[2] < W * .5 and c[3] > 90], key=lambda c: c[1])
    sal = []
    for x, y, w, h in izq:
        der = sorted([c for c in celdas if c[0] >= x + w and c[1] >= y - 6 and c[1] + c[3] <= y + h + 6], key=lambda c: (round(c[1] / 12), c[0]))
        if len(der) < 2:
            sal.append(dict(lamina=f.stem, raro=[(x, y, w, h), der]))
            continue
        rec = lambda c: im[c[1] + 3:c[1] + c[3] - 3, c[0] + 3:c[0] + c[2] - 3]
        cod = ocr(rec(der[0]), 7).replace("—", "-").replace("–", "-").replace(" ", "")
        fila = dict(lamina=f.stem, codigo=cod, nombre=ocr(rec(der[1]), 6), definicion=" ".join(ocr(rec(c), 6) for c in der[2:]), caja=[x, y, w, h])
        dib = rec((x, y, w, h))
        m = np.where((dib < 243).any(axis=2))
        if len(m[0]):
            a, b, c, d = m[0].min(), m[0].max() + 1, m[1].min(), m[1].max() + 1
            fila["dibujo"] = [int(x + 3 + c), int(y + 3 + a), int(d - c), int(b - a)]
            cv2.imwrite(str(SAL / f"{re.sub(r'[^A-Za-z0-9-]', '_', cod) or 'x'}.png"), dib[a:b, c:d])
        sal.append(fila)
    return sal


fs = [f for f in (R / "laminas").glob("12199_15781073_*.webp") if re.fullmatch(r"\d+", f.stem.split("_")[-1])]
fs.sort(key=lambda f: int(f.stem.split("_")[-1]))
with ThreadPoolExecutor(3) as ex:
    todo = [s for l in ex.map(lamina, fs) for s in l]
(R / "senales-leidas.json").write_text(json.dumps(todo, ensure_ascii=False, indent=1), encoding="utf-8")
print(len(todo), "señales;", sum("raro" in s for s in todo), "raras")
for s in todo:
    print(s["lamina"].split("_")[-1], s.get("codigo"), "|", s.get("nombre", s.get("raro")), "|", s.get("definicion", "")[:60])
