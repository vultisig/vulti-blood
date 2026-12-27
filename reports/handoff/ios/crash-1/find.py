#!/usr/bin/env python3
# find.py MARKERFILE [FILE]    searches FILE (or stdin) for the marker in every form a crash file could carry it.
# Prints FOUND and the forms (never the marker or the matching line), or NOT FOUND.
import base64, json, re, sys

def forms(m):
    out = {"ascii": m, "ascii-first-8": m[:8], "ascii-last-8": m[-8:], "hex-of-bytes": m.hex().encode(),
           "hex-of-bytes-upper": m.hex().upper().encode(), "base64": base64.b64encode(m)}
    for i in range(4):
        chunk = m[8 * i:8 * i + 8]
        for order in ("little", "big"):
            v = int.from_bytes(chunk, order)
            out[f"word{i}-{order}-decimal"] = str(v).encode()
            out[f"word{i}-{order}-hex"] = f"{v:016x}".encode()
            out[f"word{i}-{order}-HEX"] = f"{v:016X}".encode()
        for j in (0, 4):                      # a 32-bit half, as a w register or a hex dump would show it
            v = int.from_bytes(chunk[j:j + 4], "little")
            out[f"word{i}-half{j // 4}-hex"] = f"{v:08x}".encode()
    return out

def search(m, data):
    return [k for k, v in forms(m).items() if v in data]

def registers(m, data):
    """Which registers of an .ips thread state hold a marker word (names only)."""
    words = {int.from_bytes(m[8 * i:8 * i + 8], "little"): i for i in range(4)}
    hits = []
    try:
        body = json.loads(data.split(b"\n", 1)[1])
    except Exception:
        return hits
    for t in body.get("threads", []):
        s = t.get("threadState")
        if not s: continue
        for i, r in enumerate(s.get("x", [])):
            if r.get("value") in words: hits.append(f"x{i}=word{words[r['value']]}")
        for k in ("fp", "lr", "sp", "pc", "far"):
            if isinstance(s.get(k), dict) and s[k].get("value") in words: hits.append(f"{k}=word{words[s[k]['value']]}")
    return hits

if __name__ == "__main__":
    m = open(sys.argv[1], "rb").read()
    data = open(sys.argv[2], "rb").read() if len(sys.argv) > 2 else sys.stdin.buffer.read()
    got = search(m, data)
    if got:
        short = sorted(set(re.sub(r"word\d", "word", g) for g in got))
        print("FOUND:", ", ".join(short), "| registers:", " ".join(registers(m, data)) or "-")
    else:
        print("NOT FOUND")
