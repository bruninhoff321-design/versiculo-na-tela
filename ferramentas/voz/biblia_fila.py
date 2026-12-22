"""Lista os capítulos que faltam gravar, na ordem de prioridade."""
import json, subprocess, sys
nome = sys.argv[1]
PRIMEIRO = ["sal", "mat", "mar", "luc", "joa", "pro", "gen", "ato", "rom", "1co", "2co", "gal", "efe", "fil", "col", "tia", "1pe", "1jo", "exo", "isa", "apo", "ecl", "rut", "est", "dan"]
caps = {}
for v in json.load(open("assets/verses.json")): caps.setdefault(v["bookAbbr"], set()).add(v["chapter"])
ordem = [b for b in PRIMEIRO if b in caps] + [b for b in caps if b not in PRIMEIRO]
r = subprocess.run(["gh", "api", "--paginate", "repos/{owner}/{repo}/releases?per_page=100", "--jq", ".[].tag_name"], capture_output=True, text=True, check=True).stdout.split()
fila = []
for b in ordem:
    tag = f"audio-{nome}-{b}"; tem = set()
    if tag in r:
        tem = set(subprocess.run(["gh", "release", "view", tag, "--json", "assets", "--jq", ".assets[].name"], capture_output=True, text=True, check=True).stdout.split())
    else:
        subprocess.run(["gh", "release", "create", tag, "--latest=false", "--prerelease", "--title", f"Áudio da Bíblia ({nome}): {b}", "--notes", "Texto: Bíblia Livre (CC BY 3.0 BR). Narração por IA (Qwen3-TTS)."], check=True)
    fila += [[b, c] for c in sorted(caps[b]) if not {f"{b}.{c}.m4a", f"{b}.{c}.json"} <= tem]
json.dump(fila, open("fila.json", "w")); print(len(fila), "capítulos por gravar")
