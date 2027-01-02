"""Graba las voces con VoxCPM2 (Apache 2.0) y puntúa cada toma. uso: python actores.py voces | python actores.py tomas <grupo...|todo> [n] | python actores.py elige
Espera a que la gráfica esté libre: no molesta a otras grabaciones."""
import hashlib, json, subprocess, sys, time, unicodedata, re
from pathlib import Path
import numpy as np, soundfile as sf
A = Path(__file__).parent; sys.path.insert(0, str(A)); from direccion import REPARTO, FRASES
V, T = A / "voces", A / "tomas"; V.mkdir(exist_ok=True); T.mkdir(exist_ok=True)
PENDIENTES = (A / "pendientes.txt").read_text().split() if (A / "pendientes.txt").exists() else []
def clave(q, t, modo): return hashlib.sha1(f"{q}|{t}|{modo}".encode()).hexdigest()[:12]
def turno():
    import torch
    if not torch.cuda.is_available(): return
    while True:
        libre = int(subprocess.run(["nvidia-smi", "--query-gpu=memory.free", "--format=csv,noheader,nounits"], capture_output=True, text=True).stdout.split()[0])
        if libre > 6300: return
        print("gráfica ocupada, espero", libre, flush=True); time.sleep(20)
def motor():
    turno(); from voxcpm import VoxCPM; m = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False); return m, m.tts_model.sample_rate
CIFRAS = {"uno con noventa y nueve": "199", "con noventa y nueve": "99", "con 99": "99", "forty-nine": "49", "one 49": "149", "cuatrocientos": "400", "four hundred": "400", "treinta y cuatro": "34", "thirty-four": "34", "twenty-three": "23", "veintitres": "23", "diecinueve": "19", "nineteen": "19", "tres": "3", "three": "3", "cuatro": "4", "four": "4", "cinco": "5", "five": "5", "seis": "6", "six": "6", "siete": "7", "seven": "7", "dos": "2", "two": "2", "zum": "zoom"}
def numeros(t):
    t = "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn")
    for a, b in CIFRAS.items(): t = re.sub(rf"\b{a}\b", b, t)
    return t
def limpia(t): t = numeros(t); t = unicodedata.normalize("NFD", re.sub(r"\[.*?\]", "", t).lower()); return re.sub(r"[^a-z0-9]", "", "".join(c for c in t if unicodedata.category(c) != "Mn"))
def dist(a, b):
    d = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        p, d[0] = d[0], i
        for j, y in enumerate(b, 1): p, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, p + (x != y))
    return d[-1] / max(1, len(a))
def nota(ruta, dicho, lengua, w):
    import librosa
    x, sr = sf.read(ruta, dtype="float32"); y = librosa.resample(x, orig_sr=sr, target_sr=16000); s, _ = w.transcribe(y, language=lengua, beam_size=5, condition_on_previous_text=False); o = " ".join(q.text for q in s)
    f0 = librosa.yin(y, fmin=70, fmax=500, sr=16000, frame_length=1024, hop_length=160); e = librosa.feature.rms(y=y, frame_length=1024, hop_length=160)[0]
    n = min(len(f0), len(e)); v = f0[:n][e[:n] > .15 * e.max()]; v = v[(v > 75) & (v < 480)]; st = 12 * np.log2(v / np.median(v)) if len(v) > 8 else np.zeros(2); st = st[abs(st) < 12]
    return dict(oido=o.strip(), fallo=round(dist(limpia(dicho), limpia(o)), 3), tono=round(float(st.std()), 2), hz=round(float(np.median(v))) if len(v) else 0, dur=round(len(x) / sr, 2))
def zetas(ruta, dicho):
    """Parte de las ces y zetas que suenan castellanas (θ), con un modelo de fonemas."""
    import librosa, torch; n = len(re.findall(r"z|c[eiéí]", dicho.lower()))
    if not n: return None
    if "f" not in _F:
        from transformers import Wav2Vec2ForCTC, Wav2Vec2FeatureExtractor; from huggingface_hub import hf_hub_download
        N = "facebook/wav2vec2-lv-60-espeak-cv-ft"; _F["f"] = (Wav2Vec2FeatureExtractor.from_pretrained(N), Wav2Vec2ForCTC.from_pretrained(N).eval(), {v: k for k, v in json.load(open(hf_hub_download(N, "vocab.json"), encoding="utf-8")).items()})
    e, m, voc = _F["f"]; x, _ = librosa.load(ruta, sr=16000)
    with torch.no_grad(): i = m(e(x, sampling_rate=16000, return_tensors="pt").input_values).logits[0].argmax(-1).tolist()
    t = "".join(voc[k] for a, k in zip([-1] + i, i) if k != a and voc[k] not in ("<pad>", "<s>", "</s>", "|")); return round(min(1, t.count("θ") / n), 2)
_F = {}
def oreja():
    from faster_whisper import WhisperModel; return WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=4)
import os, time; TROZO, TROZOS = int(os.environ.get("TROZO", 0)), int(os.environ.get("TROZOS", 1)); orden = sys.argv[1]; SOLO = set(sys.argv[2].split(",")) if len(sys.argv) > 2 and orden == "voces" else set(REPARTO)
for q in set(REPARTO) - SOLO: del REPARTO[q]
ACENTO = ["Castilian Spanish accent from Madrid, Spain. ", "Native speaker from Valladolid, Spain, European Spanish with strong Castilian lisp (c and z pronounced like English th). ", "Español de España, acento castellano de Burgos, con ceceo de ce y zeta. ", "European Spanish from Spain, radio drama actor. "]
DE, A_ = int(os.environ.get("DE", 0)), int(os.environ.get("A", 6))
if orden == "voces":
    import torch; m, sr = motor()
    for q, (l, d, t) in REPARTO.items():
        for k in range(DE, A_):
            f = V / f"{q}-{k}.wav"
            if f.exists(): continue
            torch.manual_seed(17 * k + 5); dd = d.replace(ACENTO[0], ACENTO[k % 4]) if l == "es" and k >= 6 else d; sf.write(f, np.asarray(m.generate(text=f"({dd}){t}", cfg_value=2.0, inference_timesteps=12)), sr); print(f.name, flush=True)
    del m; torch.cuda.is_available() and torch.cuda.empty_cache(); w = oreja(); R = {f"{q}-{k}": dict(nota(V / f"{q}-{k}.wav", t, l, w), z=zetas(V / f"{q}-{k}.wav", t) if l == "es" else None) for q, (l, d, t) in REPARTO.items() for k in range(DE, A_)}
    (V / "notas.json").write_text(json.dumps(R, ensure_ascii=False, indent=0), encoding="utf-8")
elif orden == "tomas":
    import torch; g = [a for a in sys.argv[2:] if not a.isdigit()]; n = ([int(a) for a in sys.argv[2:] if a.isdigit()] or [3])[0]; g = list(FRASES) if g == ["todo"] else g
    E = json.loads((A / "elegidas.json").read_text(encoding="utf-8")); m, sr = motor()
    for G in g:
        for i, (q, _, t, modo) in enumerate(FRASES[G]):
            c = clave(q, t, modo)
            if (PENDIENTES and c not in PENDIENTES[TROZO::TROZOS]) or (not PENDIENTES and i % TROZOS != TROZO): continue
            for k in range(n):
                f = T / f"{c}-{k}.wav"
                if f.exists(): continue
                torch.manual_seed(101 * k + 7); t0 = time.time(); sf.write(f, np.asarray(m.generate(text=f"({modo}){t}", reference_wav_path=str(V / f"{E[q]}.wav"), cfg_value=2.0, inference_timesteps=12)), sr); print(f.name, q, round(time.time() - t0), "s", flush=True)
        print("grupo", G, flush=True)
if orden in ("tomas", "notas"):
    if orden == "tomas": del m; torch.cuda.is_available() and torch.cuda.empty_cache()
    p = T / "notas.json"; R = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}; w = oreja()
    for G, L in FRASES.items():
        for q, _, t, modo in L:
            for f in sorted(T.glob(clave(q, t, modo) + "-*.wav")):
                if f.stem not in R: R[f.stem] = dict(nota(f, t, REPARTO[q][0], w), z=zetas(f, t) if REPARTO[q][0] == "es" else None)
    p.write_text(json.dumps(R, ensure_ascii=False, indent=0), encoding="utf-8")
if orden == "elige":  # una toma por frase: que se entienda, con vida, sin prisas raras y con el timbre del personaje
    R = json.loads((T / "notas.json").read_text(encoding="utf-8")); E = json.loads((A / "elegidas.json").read_text(encoding="utf-8")); N = json.loads((V / "notas.json").read_text(encoding="utf-8")); S = A / "elegidas"; S.mkdir(exist_ok=True); ind = {}
    for G, L in FRASES.items():
        for q, corto, t, modo in L:
            ref = N[E[q]]; letras = len(limpia(t)); op = []
            for f in sorted(T.glob(clave(q, t, modo) + "-*.wav")):
                r = dict(R[f.stem]); r["fallo"] = round(dist(limpia(t), limpia(r["oido"])), 3); ritmo = letras / max(.1, r["dur"]); lejos = abs(12 * np.log2(max(60, r["hz"]) / max(60, ref["hz"])))
                op.append((.6 * ((r.get("z") if r.get("z") is not None else 1) - 1) - 3 * r["fallo"] + .09 * min(r["tono"], 5) - .07 * max(0, lejos - 4) - .12 * max(0, 7 - ritmo) - .12 * max(0, ritmo - 19), f, r))
            if not op: print("SIN TOMAS", G, q, corto); continue
            n, f, r = max(op, key=lambda o: o[0]); x, sr = sf.read(f, dtype="float32"); c = clave(q, t, modo); sf.write(S / f"{c}.ogg", x, sr, format="OGG", subtype="VORBIS"); ind[f"{q}|{corto}"] = dict(f=c, dicho=t, **r, nota=round(n, 2)); print(G, q, "f", r["fallo"], "z", r.get("z"), "v", r["tono"], r["hz"], r["dur"], "|", t, "|", r["oido"] if r["fallo"] > .08 else "")
    (S / "indice.json").write_text(json.dumps(ind, ensure_ascii=False, indent=0), encoding="utf-8")
print("FIN", flush=True)
