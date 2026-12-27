#!/usr/bin/env python3
"""parts.py APK ...: a watch app's size by part: as it lies in the APK, and by raw deflate 9, which is near what a download costs."""
import sys, zipfile, zlib
def part(n):
    if n.startswith("lib/"): return n[4:]
    if n.endswith(".dex"): return "the program (dex)"
    if n.startswith(("res/", "resources.arsc", "AndroidManifest")): return "resources and manifest"
    if n.startswith("META-INF/") or n.startswith("assets/dexopt"): return "META-INF, profiles"
    if n.endswith(".json"): return "words of the languages and other JSON"
    return "other"
for f in sys.argv[1:]:
    rows, total = {}, 0
    with zipfile.ZipFile(f) as z:
        for i in z.infolist():
            c = zlib.compressobj(9, 8, -15); d = z.read(i); k = len(c.compress(d) + c.flush())
            r = rows.setdefault(part(i.filename), [0, 0, 0]); r[0] += i.file_size; r[1] += i.compress_size; r[2] += min(k, len(d))
    print(f"\n{f.split('/')[-1]}\n| Part | Unpacked | In the APK | Deflated |\n|---|--:|--:|--:|")
    for k, v in sorted(rows.items(), key=lambda x: -x[1][1]): print(f"| {k} | " + " | ".join(f"{x:,}" for x in v) + " |")
    print("| all | " + " | ".join(f"{sum(v[i] for v in rows.values()):,}" for i in range(3)) + " |")
