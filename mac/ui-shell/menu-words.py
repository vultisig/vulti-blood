#!/usr/bin/env python3
"""The words of STANDARD in blood/ui_app/screens/d_menus.blood beside AppKit's own tables, for the items that no menu of a small app shows ("Enter Full Screen").
  menu-words.py [folder with .loctable files]        on a Mac; reads /System/Library/Frameworks/AppKit.framework/Resources, starts and changes nothing
An English title may stand under several keys with several translations: "yes" when ours is one of them, else all of them are printed. Exit 1 if one is not."""
import plistlib, re, sys
from pathlib import Path
LANGS = ["de", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt-BR", "zh-Hans"]
TABLE = {"pt-BR": ["pt_BR", "pt-BR", "pt"], "zh-Hans": ["zh_CN", "zh-Hans", "zh_Hans"]}
folder = Path(sys.argv[1] if len(sys.argv) > 1 else "/System/Library/Frameworks/AppKit.framework/Resources")
source = (Path(__file__).parents[2] / "blood/ui_app/screens/d_menus.blood").read_text(encoding="utf-8")
ours = {m[1]: re.findall(r'"((?:\\.|[^"\\])*)"', m[2]) for m in re.finditer(r'(?m)^    \("([^"]+)", \[(.*)\]\)$', source)}
assert ours and all(len(v) == len(LANGS) for v in ours.values()), "d_menus.blood is not as expected"
found = {}  # English title -> language -> {translation: where}
def flat(d):
    for k, v in d.items():
        if isinstance(v, str): yield k, v
tables = 0
for f in sorted(folder.glob("*.loctable")):
    try: t = plistlib.loads(f.read_bytes())
    except Exception as e: print(f"{f.name}: not read ({type(e).__name__})"); continue
    if not isinstance(t.get("en"), dict): continue
    tables += 1
    for key, title in flat(t["en"]):
        if title not in ours: continue
        for l in LANGS:
            for name in TABLE.get(l, [l]):
                if isinstance(t.get(name), dict) and isinstance(t[name].get(key), str):
                    found.setdefault(title, {}).setdefault(l, {}).setdefault(t[name][key], f"{f.name} {key}"); break
if not tables: sys.exit(f"no tables in {folder}")
bad = 0
for title, words in ours.items():
    if title not in found: print(f"{title}: in no table"); bad += title == "Enter Full Screen"; continue
    for l, word in zip(LANGS, words):
        there = found[title].get(l, {})
        if word not in there: bad += 1; print(f"{title}, {l}: ours is {word}, AppKit's {there or 'not there'}")
print(f"{tables} tables, {len(found)} of {len(ours)} titles found, {bad} not the same"); sys.exit(bad != 0)
