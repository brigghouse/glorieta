"""Añade a cada tema lo escrito en Contenido/nuevas/NN-*.json: {"apartados": [...], "bloques": {"ap": [...]}, "preguntas": [...]}.

Se puede repetir: lo que ya está en el tema (mismo id) se sustituye. Los bloques sueltos solo se añaden si no estaban.
"""
import json
from pathlib import Path

C = Path(__file__).resolve().parent.parent / "Contenido"
for f in sorted((C / "nuevas").glob("*.json")):
    p = C / "temas" / f.name
    t, n = json.loads(p.read_text(encoding="utf-8")), json.loads(f.read_text(encoding="utf-8"))
    for k in ("apartados", "preguntas"):
        por = {x["id"]: x for x in n.get(k, [])}
        t[k] = [por.pop(x["id"], x) for x in t[k]] + list(por.values())
    for a in t["apartados"]:
        a["bloques"] += [b for b in n.get("bloques", {}).get(a["id"], []) if b not in a["bloques"]]
    p.write_text(json.dumps(t, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f.stem, len(t["preguntas"]), "preguntas")
