#!/usr/bin/env python3
"""The words of the standard menus, as rows for `STANDARD` in blood/ui_app/screens/d_menus.blood.
menutable.py <menu-words.tsv from menuwords.sh>           prints the rows
menutable.py <menu-words.tsv> <d_menus.blood>             says where the file says otherwise, and exits 1 if it does"""
import re, sys
LANGS = ["de", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt-BR", "zh-Hans"]
WANT = ["About Vulti", "Services", "Hide Vulti", "Hide Others", "Show All", "Quit Vulti", "File", "Close", "Close All", "Edit", "Undo", "Redo", "Cut", "Copy", "Paste",
        "Delete", "Select All", "View", "Window", "Minimize", "Zoom", "Bring All to Front", "Help"]
rows = {}
for line in open(sys.argv[1], encoding="utf-8"):
    language, depth, action, key, shown, title = line.rstrip("\n").split("\t")
    rows.setdefault(language, []).append((depth, action, key, title))
# The same menu in each language, so a title's place says what it is.
for l in LANGS: assert [r[:3] for r in rows[l]] == [r[:3] for r in rows["en"]], l
english = [r[3] for r in rows["en"]]
table = {en: [rows[l][english.index(en)][3] for l in LANGS] for en in WANT}
q = lambda s: '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
if len(sys.argv) == 2:
    for en, words in table.items(): print(f"    ({q(en)}, [{', '.join(map(q, words))}])")
    sys.exit(0)
theirs = {m[1]: re.findall(r'"((?:\\.|[^"\\])*)"', m[2]) for m in re.finditer(r'^    \("([^"]+)", \[(.*)\]\)$', open(sys.argv[2], encoding="utf-8").read(), re.M)}
bad = 0
for en, words in table.items():
    if en not in theirs: print(f"{en}: not in the file"); bad += 1; continue
    for l, mac, file in zip(LANGS, words, theirs[en]):
        if mac != file: print(f"{en}, {l}: the Mac says {mac}, the file {file}"); bad += 1
print(f"{bad} differences"); sys.exit(bad != 0)
