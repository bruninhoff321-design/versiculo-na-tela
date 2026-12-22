"""Grava capítulos e publica nas releases. Uso: biblia.py <voz> <parte> <total> <horas>"""
import gc, json, os, re, subprocess, sys, time, numpy as np
from num2words import num2words
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qwen import Voz
nome, parte, total, horas = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), float(sys.argv[4])
t0 = time.time(); fila = json.load(open("fila.json"))[parte::total]
livro, versos = {}, {}
for v in json.load(open("assets/verses.json")):
    livro[v["bookAbbr"]] = v["book"]; versos.setdefault((v["bookAbbr"], v["chapter"]), []).append(v["text"])
qtd = {}
for b, c in versos: qtd[b] = qtd.get(b, 0) + 1

def limpa(t):
    t = re.sub(r"[A-ZÀ-Ý]{2,}", lambda m: m[0].capitalize(), t)
    t = re.sub(r"[“”\"‘’´()]", "", t).replace(" – ", ", ").replace(" - ", ", ")
    t = re.sub(r"^[-–] ?", "", t); t = re.sub(r"\d+", lambda m: num2words(int(m[0]), lang="pt_BR"), t)
    return re.sub(r"\s+", " ", t).strip()

def titulo(b, c):
    n, x = livro[b], num2words(c, lang="pt_BR")
    if b == "sal": return f"Salmo {x}."
    m = re.match(r"(\d) (.*)", n)
    if m:
        masc = m[2] in ("Samuel", "Reis", "Crônicas"); n = (["Primeiro", "Segundo", "Terceiro"] if masc else ["Primeira", "Segunda", "Terceira"])[int(m[1]) - 1] + " " + m[2]
    return f"{n}." if qtd[b] == 1 else f"{n}, capítulo {x}."

v = Voz(nome, modelo="0.6B", leve="bf16"); seg = 0
for b, c in fila:
    if time.time() - t0 > horas * 3600: print("tempo esgotado"); break
    try:
        txt = [titulo(b, c)] + [limpa(t) for t in versos[(b, c)]]
        # agrupa tamanhos parecidos: menos sobra no lote
        ordem = sorted(range(len(txt)), key=lambda i: len(txt[i])); aud, nota = [None] * len(txt), [0] * len(txt); k = 0
        while k < len(ordem):
            n = max(1, min(6, 1000 // max(1, len(txt[ordem[min(k + 5, len(ordem) - 1)]])))); g = ordem[k:k + n]; k += n
            for i, a, q in zip(g, *v.falar([txt[i] for i in g], minimo=.85, tentativas=3)): aud[i], nota[i] = a, q
        sil = lambda s: np.zeros(int(v.sr * s), np.float32); out, pos, tempos = [sil(.3)], .3, []
        for i, a in enumerate(aud):
            if i: tempos.append(round(pos, 2))
            g = .8 if i == 0 else .45; out += [a, sil(g)]; pos += len(a) / v.sr + g
        tempos.append(round(pos, 2)); x = np.concatenate(out + [sil(.8)]); seg += len(x) / v.sr
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(v.sr), "-ac", "1", "-i", "-", "-af", "loudnorm=I=-18:TP=-1.5,aresample=32000", "-ac", "1", "-c:a", "aac", "-b:a", "40k", "-movflags", "+faststart", f"{b}.{c}.m4a"], input=x.tobytes(), check=True)
        json.dump(tempos, open(f"{b}.{c}.json", "w"))
        for t in range(5):
            if subprocess.run(["gh", "release", "upload", f"audio-{nome}-{b}", f"{b}.{c}.m4a", f"{b}.{c}.json", "--clobber"]).returncode == 0: break
            time.sleep(60 * (t + 1))
        print(f"FEITO {b}.{c} {len(x)/v.sr:.0f}s nota min={min(nota):.2f} media={np.mean(nota):.3f} total x{(time.time()-t0)/seg:.1f}", flush=True)
        gc.collect()
    except Exception as e: print(f"FALHOU {b}.{c}: {e!r}", flush=True)
