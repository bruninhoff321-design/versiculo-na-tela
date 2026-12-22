"""Voz clonada das amostras aprovadas (Qwen3-TTS Base, Apache 2.0), com conferência por transcrição."""
import os, re, time, difflib, unicodedata, numpy as np, torch
from qwen_tts import Qwen3TTSModel
AQUI = os.path.dirname(os.path.abspath(__file__))
REF = "Pai querido, obrigado por mais uma manhã. Antes de olhar o celular e as preocupações do dia, eu quero olhar para ti."
torch.set_num_threads(os.cpu_count())

def norm(t):
    from num2words import num2words
    t = re.sub(r"\d+", lambda m: num2words(int(m[0]), lang="pt_BR"), t)
    t = unicodedata.normalize("NFD", t.lower()); t = "".join(c for c in t if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9 ]", "", t).split()

class Voz:
    def __init__(self, nome, modelo="1.7B", conferir=True, leve=False):
        self.m = Qwen3TTSModel.from_pretrained(f"Qwen/Qwen3-TTS-12Hz-{modelo}-Base", device_map="cpu", dtype=torch.bfloat16 if leve == "bf16" and "avx512_bf16" in open("/proc/cpuinfo").read() else torch.float32, attn_implementation="sdpa")
        self.p = self.m.create_voice_clone_prompt(ref_audio=f"{AQUI}/ref/{nome}.wav", ref_text=REF)
        if leve and leve != "bf16":
            for n in leve.split(","):
                alvo = self.m.model.talker if n == "talker" else self.m.model
                torch.ao.quantization.quantize_dynamic(alvo, {torch.nn.Linear}, dtype=torch.qint8, inplace=True)
        self.w = None
        if conferir:
            from faster_whisper import WhisperModel
            self.w = WhisperModel("small", device="cpu", compute_type="int8")

    def _gera(self, textos):
        teto = int(12.5 * (max(map(len, textos)) / 7 + 3))
        w, self.sr = self.m.generate_voice_clone(text=textos, language=["Portuguese"] * len(textos), voice_clone_prompt=self.p, max_new_tokens=teto)
        return [self._apara(np.asarray(a, np.float32).ravel()) for a in w]

    def _apara(self, a):
        f = self.sr // 100; n = len(a) // f
        if n < 5: return a
        r = np.sqrt((a[:n * f].reshape(n, f) ** 2).mean(1)); on = np.where(r > max(.004, r.max() * .02))[0]
        if not len(on): return a
        a = a[max(0, on[0] - 6) * f:(on[-1] + 14) * f].copy(); k = min(len(a), int(self.sr * .02))
        a[:k] *= np.linspace(0, 1, k); a[-k:] *= np.linspace(1, 0, k); return a

    def nota(self, a, texto):
        n = int(len(a) * 16000 / self.sr); x = np.interp(np.linspace(0, len(a) - 1, n), np.arange(len(a)), a).astype(np.float32)
        s, _ = self.w.transcribe(x, language="pt", beam_size=1, condition_on_previous_text=False)
        ouvido = " ".join(i.text for i in s)
        return difflib.SequenceMatcher(None, "".join(norm(texto)), "".join(norm(ouvido))).ratio(), ouvido

    def falar(self, textos, minimo=.9, tentativas=4):
        melhor = [(-1, None, "")] * len(textos); falta = list(range(len(textos)))
        for t in range(tentativas):
            for i, a in zip(falta, self._gera([textos[i] for i in falta])):
                n, o = self.nota(a, textos[i]) if self.w else (1, "")
                if n > melhor[i][0]: melhor[i] = (n, a, o)
            falta = [i for i in falta if melhor[i][0] < minimo]
            if not falta: break
        for i in falta: print(f"CONFERIR nota={melhor[i][0]:.2f} | {textos[i]} | ouvi: {melhor[i][2]}", flush=True)
        return [m[1] for m in melhor], [m[0] for m in melhor]
