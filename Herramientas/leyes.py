"""Saca de los XML del BOE la versión vigente de cada artículo.

    python3 Herramientas/leyes.py [AAAAMMDD]

Deja Contenido/leyes/<ley>.txt (para leer y buscar) y <ley>.json {id: {titulo, desde, norma, texto}}.
"""
import datetime
import json
import re
import sys
import xml.etree.ElementTree as E
from pathlib import Path

L = Path(__file__).resolve().parent.parent / "Contenido/leyes"
HOY = sys.argv[1] if len(sys.argv) > 1 else datetime.date.today().strftime("%Y%m%d")


def parrafos(v):
    for e in v:
        if e.tag == "blockquote":
            # Sin clase o con caducidad son notas de redacción del BOE; "sangrado" es texto de la norma.
            if e.get("class") == "sangrado" and not "".join(e.itertext()).strip().startswith("Tomo II"):
                yield from parrafos(e)
            continue
        if e.tag == "table":
            for f in e.iter("tr"):
                celdas = []
                for c in f:
                    t = " ".join("".join(c.itertext()).split())
                    im = [i.get("src") for i in c.iter("img")]
                    celdas.append(" ".join([t] + [f"[img {i}]" for i in im]).strip())
                yield " | ".join(celdas)
        else:
            t = " ".join("".join(e.itertext()).split())
            for i in e.iter("img"):
                t += f" [img {i.get('src')}]"
            if t:
                yield t


# Del Código Penal solo interesan la seguridad vial y la omisión de socorro; de la ley del seguro, la obligación y sus consecuencias.
SOLO = {"seguro": {"a1", "a12", "a2", "a3", "a4", "a5", "a6", "a7", "a8", "a9", "a10", "a11"},
        "penal": {"a195", "a379", "a380", "a381", "a382", "a382bis", "a383", "a384", "a385", "a385bis", "a385ter"}}
for ley in ("rgc", "ltsv", "rgcond", "rgv", "itv", "seguro", "zbe", "penal"):
    if not (L / f"{ley}-texto.xml").exists():
        print(ley, "sin XML, se deja como está")
        continue
    r = E.parse(L / f"{ley}-texto.xml").getroot()
    sal, txt = {}, []
    for b in r.findall(".//bloque"):
        vs = [v for v in b.findall("version") if (v.get("fecha_vigencia") or "0") <= HOY]
        if ley in SOLO and re.sub(r"[^a-z0-9]", "", b.get("id")) not in SOLO[ley]:
            continue
        if (b.get("fecha_caducidad") or "99999999") <= HOY:
            continue  # precepto derogado
        if not vs or b.get("tipo") in ("preambulo", "firma"):
            continue
        v = max(vs, key=lambda v: (v.get("fecha_vigencia"), v.get("fecha_publicacion")))
        ps = list(parrafos(v))
        sal[b.get("id")] = dict(titulo=b.get("titulo"), desde=v.get("fecha_vigencia"), norma=v.get("id_norma"), texto=ps)
        txt.append(f"\n@@ {b.get('id')} | {b.get('titulo')} | vigente desde {v.get('fecha_vigencia')} ({v.get('id_norma')})\n" + "\n".join(ps))
    (L / f"{ley}.json").write_text(json.dumps(sal, ensure_ascii=False, indent=0), encoding="utf-8")
    (L / f"{ley}.txt").write_text("\n".join(txt), encoding="utf-8")
    print(ley, len(sal), "bloques,", sum(len(t) for t in txt), "letras")
