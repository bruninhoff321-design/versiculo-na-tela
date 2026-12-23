"""Voz suave para a respiração guiada. Uso: respire.py <voz>"""
import gc, json, os, sys, numpy as np, soundfile as sf, torch
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQUI)
import qwen
from qwen import Voz, Qwen3TTSModel
nome = sys.argv[1]; os.makedirs(f"saida/{nome}", exist_ok=True)
QUEM = {"homem": "A Brazilian Portuguese middle-aged man with a warm, deep, gentle voice, native Brazilian accent",
        "mulher": "A Brazilian Portuguese woman in her thirties with a warm, gentle, soothing voice, native Brazilian accent"}[nome]
TXT = "Inspire a paz de Deus. Solte a ansiedade, bem devagar. Deus está aqui com você, agora. Descanse o seu coração nele."
d = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map="cpu", dtype=torch.float32)
refs = []
for s in (7, 11, 23):
    torch.manual_seed(s)
    w, sr = d.generate_voice_design(text=TXT, language="Portuguese", max_new_tokens=350, instruct=QUEM + ", leading a guided breathing meditation, speaking very softly and tenderly, close to the microphone, almost whispering, very slow and relaxed, peaceful, with long natural pauses")
    refs.append((np.asarray(w[0], np.float32).ravel(), sr))
del d; gc.collect()
v = Voz(nome, leve="bf16"); v.sr = refs[0][1]
notas = []
for i, (a, sr) in enumerate(refs):
    sf.write(f"saida/{nome}/ref{i}.wav", a, sr); notas.append(v.nota(a, TXT)[0]); print("ref", i, len(a) / sr, notas[-1], flush=True)
linhas = []
for s in json.load(open("assets/respire.json")):
    linhas += [(s["id"], "intro", s["intro"])] + [(s["id"], f"{i}{l}", t) for i, c in enumerate(s["ciclos"]) for l, t in zip("ab", c)] + [(s["id"], "fim", s["fim"])]
unicos = sorted({t for _, _, t in linhas}, key=len)
from collections import OrderedDict
for modo in ("suave", "original"):
    if modo == "suave":
        k = int(np.argmax(notas)); print("usando ref", k)
        v.p = v.m.create_voice_clone_prompt(ref_audio=refs[k], ref_text=TXT)
    else: v.p = v.m.create_voice_clone_prompt(ref_audio=f"{AQUI}/ref/{nome}.wav", ref_text=qwen.REF)
    som = {}
    for i in range(0, len(unicos), 4):
        g = unicos[i:i + 4]; a, n = v.falar(g, minimo=.97, tentativas=6)
        for t, x, q in zip(g, a, n): som[t] = x; print(modo, f"{q:.2f} {len(x)/v.sr:.1f}s", t, flush=True)
    os.makedirs(f"saida/{nome}/{modo}", exist_ok=True)
    for id, p, t in linhas: sf.write(f"saida/{nome}/{modo}/{id}-{p}.wav", som[t], v.sr)
