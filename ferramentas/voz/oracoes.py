"""Grava orações (com música) e palavras de conforto. Uso: oracoes.py <voz> <parte> <total>"""
import gc, json, os, re, subprocess, sys, time, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qwen import Voz
nome, parte, total = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
def sent(t):
    out = []
    for f in re.split(r"(?<=[.!?])\s+", t.strip()):
        if out and (len(f) < 16 or len(out[-1]) < 16): out[-1] += " " + f
        else: out.append(f)
    return out
fila = []
cont = {}
for o in json.load(open("assets/oracoes.json")):
    k = o["tema"] or o["periodo"]; cont[k] = cont.get(k, 0) + 1; i = cont[k]
    mus = {"manha": ("amanhecer", "esperanca"), "noite": ("presenca", "descanso")}.get(o["periodo"], ("aguas_tranquilas", "presenca"))[(i - 1) % 2]
    fila.append(("oracoes", o["id"], o["frases"], mus))
for tema, ms in json.load(open("assets/palavras_conforto.json"))["mensagens"].items():
    for i, m in enumerate(ms): fila.append(("conforto", f"{tema}_{i}", sent(m), None))
REFAZER = {"homem": ["noite_28", "manha_22", "familia_2:oracoes", "noite_24"], "mulher": ["familia_2:oracoes", "forca_1:conforto", "perdao_3"]}[nome]
minha = [(t, i, [x.replace("dEle", "dele") for x in f], m) for t, i, f, m in fila if i in REFAZER or f"{i}:{t}" in REFAZER]
v = Voz(nome, leve="bf16"); t0 = time.time(); seg = 0
for tipo, id, frases, mus in minha:
    os.makedirs(f"saida/{tipo}/{nome}", exist_ok=True); os.makedirs(f"saida/tempos/{nome}", exist_ok=True)
    aud, notas = [], []
    for k in range(0, len(frases), 4):
        a, n = v.falar(frases[k:k + 4], minimo=.985, tentativas=7); aud += a; notas += n
    gc.collect()
    ini, gap, fim = (1.8, .75, 4) if mus else (.2, .45, .4)
    sil = lambda s: np.zeros(int(v.sr * s), np.float32)
    out, pos, tempos = [sil(ini)], ini, []
    for a in aud:
        tempos.append(round(pos, 2)); out += [a, sil(gap)]; pos += len(a) / v.sr + gap
    x = np.concatenate(out + [sil(fim)]); d = len(x) / v.sr; seg += d
    voz = "loudnorm=I=-17:TP=-1.5,aresample=44100"
    c = ["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(v.sr), "-ac", "1", "-i", "-"]
    if mus:
        c += ["-stream_loop", "-1", "-i", f"assets/musicas/{mus}.mp3", "-filter_complex",
              f"[0:a]{voz}[v];[1:a]aresample=44100,aformat=channel_layouts=mono,volume=-13dB,atrim=0:{d:.2f},afade=t=in:d=1.5,afade=t=out:st={d-3.5:.2f}:d=3.5[m];[v][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95:level=0[o]", "-map", "[o]", "-b:a", "56k"]
    else: c += ["-af", voz, "-b:a", "48k"]
    subprocess.run(c + ["-ac", "1", "-c:a", "aac", "-movflags", "+faststart", f"saida/{tipo}/{nome}/{id}.m4a"], input=x.tobytes(), check=True)
    json.dump({"tempos": tempos, "notas": [round(n, 2) for n in notas], "dur": round(d, 2)}, open(f"saida/tempos/{nome}/{tipo}-{id}.json", "w"))
    print(f"{id} {d:.0f}s min={min(notas):.2f} total x{(time.time()-t0)/seg:.1f}", flush=True)
