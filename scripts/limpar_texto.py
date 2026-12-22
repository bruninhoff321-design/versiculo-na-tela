"""Limpa o texto da BLIVRE para leitura e narração (roda depois da importação).

- tira os colchetes que marcam palavras implícitas (as palavras ficam);
- corrige espaços em volta da pontuação;
- separa o título dos Salmos ("Salmo de Davi") do texto do versículo 1.
"""
import json
import re

ARQ = 'assets/verses.json'
versos = json.load(open(ARQ, encoding='utf-8'))
for v in versos:
    t = v['text'].replace('\xa0', ' ')
    if v['bookAbbr'] == 'sal':
        m = re.match(r'^([^:]{3,220}?) ?:(?=[^\s\d])', t)
        if m and (v['verse'] == 1 or t.startswith('[')):
            titulo = m.group(1).replace('[', '').replace(']', '').strip()
            v['heading'] = titulo
            t = t[m.end():]
    t = re.sub(r'- ?\[(\w+)\]', r'-\1', t)
    t = t.replace('[', '').replace(']', '')
    t = re.sub(r'\s+([,.;:!?])', r'\1', t)
    t = re.sub(r'([,;:.!?])(?=[A-Za-zÀ-ú(“])', r'\1 ', t)
    t = t.replace('Todo- Poderoso', 'Todo-Poderoso')
    t = re.sub(r'\s{2,}', ' ', t).strip()
    v['text'] = t
json.dump(versos, open(ARQ, 'w', encoding='utf-8'), ensure_ascii=False,
          separators=(',', ':'))
print(sum('heading' in v for v in versos), 'títulos separados')
