#!/usr/bin/env python3
"""The test's inputs, made of the real files: `rtl`, the files with right-to-left and combining text added; and broken packs, each made of files
that differ from the real ones in one thing. Usage: fixtures.py <words folder> <out folder>"""
import json, shutil, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "blood/i18n"))
from pack import pack

words, out = Path(sys.argv[1]), Path(sys.argv[2])
read = lambda f, l: json.loads((f / f"{l}.json").read_text(encoding="utf-8"))
def write(f, l, d): (f / f"{l}.json").write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
def copy(name):
    f = out / name
    shutil.rmtree(f, ignore_errors=True)
    shutil.copytree(words, f)
    return f

rtl = copy("rtl")
for p in rtl.glob("*.json"):
    d = read(rtl, p.stem)
    d["rtl arabic {0}"] = "\u200fقفل الخزنة {0}\u200f"
    d["rtl hebrew"] = "נעל את הכספת"
    d["combining"] = "e\u0301 \U0001F468\u200D\U0001F469 ｶﾞ"
    d["rtl {0} items"] = {"one": "عنصر {0}", "other": "{0} عناصر"}
    write(rtl, p.stem, d)
(out / "rtl.pack").write_bytes(pack(rtl))
(out / "stored.pack").write_bytes(pack(words, store=True))

f = copy("wrong")
d = read(f, "ko"); k = next(k for k, v in d.items() if isinstance(v, str)); d[k] += "."; write(f, "ko", d)
(out / "wrong-value.pack").write_bytes(pack(f))
f = copy("plural")
d = read(f, "pl"); k = next(k for k, v in d.items() if isinstance(v, dict)); d[k]["few"] += "."; write(f, "pl", d)
(out / "wrong-plural.pack").write_bytes(pack(f))
f = copy("missing")
d = read(f, "ja"); del d[next(k for k, v in d.items() if isinstance(v, str))]; write(f, "ja", d)
(out / "missing-key.pack").write_bytes(pack(f))
f = copy("swapped")
es, it = read(f, "es"), read(f, "it"); write(f, "es", it); write(f, "it", es)
(out / "swapped-language.pack").write_bytes(pack(f))
f = copy("gone")
(f / "nl.json").unlink()
(out / "missing-language.pack").write_bytes(pack(f))
