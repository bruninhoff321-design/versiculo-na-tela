"""Monta o catálogo de novidades: orações com áudio nas duas vozes."""
import json, os, sys
L = json.load(open("assets/oracoes.json")); ok = []
for p in L:
    t = {}
    for v in ("homem", "mulher"):
        f = f"audio/tempos/{v}/oracoes-{p['id']}.json"
        if os.path.exists(f):
            j = json.load(open(f))
            if len(j["tempos"]) == len(p["frases"]): t[v] = j["tempos"]
    if len(t) == 2: ok.append({**p, "nuvem": True, "tempos": t})
json.dump({"formato": 1, "oracoes": ok, "versos": [], "frases": [], "atos": [], "curiosidades": [], "perguntas": []}, open("catalogo.json", "w"), ensure_ascii=False)
print(len(ok), "de", len(L)); sys.exit(0 if ok else 1)
