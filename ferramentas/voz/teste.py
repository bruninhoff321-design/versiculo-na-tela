"""Compara vozes de IA abertas lendo a mesma oração, com música ao fundo."""
import sys, time, subprocess, os, numpy as np, soundfile as sf
qual = sys.argv[1]
FRASES = ["Pai querido, obrigado por mais uma manhã.",
 "Antes de olhar o celular e as preocupações do dia, eu quero olhar para ti.",
 "Tu conheces o meu coração e sabes do que eu preciso, até daquilo que eu nem sei pedir.",
 "Caminha comigo hoje, e que a tua paz chegue antes de mim em cada lugar onde eu entrar.",
 "Em nome de Jesus, amém."]
TEXTO = " ".join(FRASES)
HOMEM = "A Brazilian Portuguese middle-aged man with a warm, deep, gentle voice, native Brazilian accent, praying slowly and intimately, calm, heartfelt, soft-spoken, with natural pauses"
MULHER = "A Brazilian Portuguese woman in her thirties with a warm, gentle, soothing voice, native Brazilian accent, praying slowly and intimately, calm, heartfelt, soft-spoken, with natural pauses"
t = time.time()
if qual.startswith("qwen"):
    import torch
    from qwen_tts import Qwen3TTSModel
    m = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map="cpu", dtype=torch.float32)
    torch.manual_seed(7); t = time.time()
    w, sr = m.generate_voice_design(text=TEXTO, language="Portuguese", instruct=HOMEM if qual.endswith("homem") else MULHER)
    a = np.asarray(w[0])
elif qual.startswith("vox"):
    from voxcpm import VoxCPM
    m = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False); __import__("torch").manual_seed(7); t = time.time()
    a = m.generate(text=f"({HOMEM if qual.endswith('homem') else MULHER}){TEXTO}", cfg_value=2.0, inference_timesteps=10)
    a = np.asarray(a); sr = m.tts_model.sample_rate
else:
    from pocket_tts import TTSModel
    m = TTSModel.load_model(language="portuguese_24l")
    s = m.get_state_for_audio_prompt("rafael"); t = time.time()
    a = np.concatenate([np.r_[m.generate_audio(s, f).numpy().ravel(), np.zeros(int(m.sample_rate * .5), np.float32)] for f in FRASES]); sr = m.sample_rate
a = a.astype(np.float32).ravel(); dur = len(a) / sr
print(f"RESULTADO {qual}: {dur:.1f}s de áudio em {time.time()-t:.1f}s de cálculo (x{(time.time()-t)/dur:.2f})", flush=True)
os.makedirs("saida", exist_ok=True)
sf.write("voz.wav", np.r_[np.zeros(int(sr*1.5), np.float32), a, np.zeros(int(sr*3), np.float32)], sr); d = dur + 4.5
subprocess.run(["ffmpeg","-y","-loglevel","error","-i","voz.wav","-stream_loop","-1","-i","assets/musicas/amanhecer.mp3","-filter_complex",
 f"[0:a]loudnorm=I=-17:TP=-1.5,aresample=44100,aformat=channel_layouts=stereo[v];[1:a]aresample=44100,volume=-13dB,atrim=0:{d},afade=t=in:d=1.5,afade=t=out:st={d-3}:d=3[m];[v][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95[o]",
 "-map","[o]","-b:a","128k",f"saida/{qual}.mp3"], check=True)
