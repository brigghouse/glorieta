"""Une un tema con Contenido/nuevas/<tema> en tmp/ y lo valida, sin tocar el tema. Uso: probar_nuevas.py 08"""
import json
import subprocess
import sys
from pathlib import Path

R = Path(__file__).resolve().parent.parent
f = next((R / "Contenido/nuevas").glob(sys.argv[1] + "-*.json"))
t, n = json.loads((R / "Contenido/temas" / f.name).read_text(encoding="utf-8")), json.loads(f.read_text(encoding="utf-8"))
t["apartados"] += n.get("apartados", [])
for a in t["apartados"]:
    a["bloques"] += n.get("bloques", {}).get(a["id"], [])
sobra = set(n.get("bloques", {})) - {a["id"] for a in t["apartados"]}
if sobra:
    sys.exit(f"apartados que no existen: {sobra}")
t["preguntas"] += n["preguntas"]
print("nuevas:", len(n["preguntas"]), "difíciles:", sum(q["dif"] == 3 for q in n["preguntas"]), "con imagen:", sum(bool(q.get("imagen")) for q in n["preguntas"]),
      "correctas:", [sum(q["c"] == i for q in n["preguntas"]) for i in range(3)])
d = R / "tmp/pruebas"
d.mkdir(parents=True, exist_ok=True)
(d / f.name).write_text(json.dumps(t, ensure_ascii=False, indent=1), encoding="utf-8")
sys.exit(subprocess.run([sys.executable, str(R / "Herramientas/validar.py"), str(d / f.name)]).returncode)
