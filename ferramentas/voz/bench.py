import sys, time, os, numpy as np, soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qwen import Voz
nome, modelo = sys.argv[1:3]
T = ["O Senhor é meu pastor, nada me faltará.", "Ele me faz deitar em pastos verdes, e me leva a águas quietas.",
 "Ele restaura minha alma, e me guia pelos caminhos da justiça por seu nome.",
 "Ainda que eu venha a andar pelo vale da sombra da morte, não temerei mal algum, porque tu estás comigo; tua vara e teu cajado me consolam.",
 "Tu preparas uma mesa diante de mim à vista de meus adversários; unges a minha cabeça com azeite, meu cálice transborda.",
 "Certamente o bem e a bondade me seguirão todos os dias de minha vida; e habitarei na casa do Senhor por muitos e muitos dias."]
v = Voz(nome, modelo); os.makedirs("saida", exist_ok=True)
for lote in (1, 6):
    t = time.time(); a = []
    for i in range(0, 6, lote): a += v._gera(T[i:i + lote])
    g = time.time() - t; d = sum(map(len, a)) / v.sr; t = time.time(); n = [v.nota(x, y) for x, y in zip(a, T)]
    print(f"RESULTADO {nome} {modelo} lote={lote}: {d:.1f}s em {g:.1f}s (x{g/d:.2f}) conferir {time.time()-t:.0f}s notas {[round(x[0],2) for x in n]}", flush=True)
    sf.write(f"saida/{nome}_{modelo}_{lote}.wav", np.concatenate([np.r_[x, np.zeros(int(v.sr * .6), np.float32)] for x in a]), v.sr)
