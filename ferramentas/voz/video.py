import json, os, sys, soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qwen import Voz
L = ["Três da manhã, e a cabeça não para.", "Você só queria ouvir uma palavra de Deus.", "Por isso nasceu o Bíblia e Oração.",
 "Você conta como está o seu coração, e o app prepara uma palavra para esse momento.",
 "Tem oração nova de manhã e de noite, com uma voz calma para você ouvir.",
 "Quando a ansiedade aperta, você respira com Deus por um minuto.",
 "Tem a Bíblia completa para ler, do seu jeito.",
 "E uma palavra de fé na tela do seu celular.",
 "Quer para você? Comenta amém, que eu te mando."]
n = sys.argv[1]; os.makedirs(f"saida/{n}{sys.argv[2]}", exist_ok=True); v = Voz(n, leve="bf16"); R = []
for k in range(3):
    for i in range(0, 9, 3):
        a, q = v.falar(L[i:i+3], minimo=.96, tentativas=4)
        for j, (x, y) in enumerate(zip(a, q)):
            sf.write(f"saida/{n}{sys.argv[2]}/{i+j}_{k}.wav", x, v.sr); R.append([i+j, k, round(y, 2), round(len(x)/v.sr, 2)]); print(R[-1], L[i+j], flush=True)
json.dump(R, open(f"saida/{n}{sys.argv[2]}/notas.json", "w"))
