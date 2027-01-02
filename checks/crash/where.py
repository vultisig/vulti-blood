#!/usr/bin/env python3
"""where.py NAMED SHIPPED [ADDRESS...]      which function of a shipped program is at an address, by the same link with its names left in (release/named-cc).

First the proof that they are one link: every section that is loaded has the same address, size and bytes in both. Where one has not, nothing is said and it ends with 1.
ADDRESS: in the file (a crash's address less the place where the program was loaded), in hex. There are no lines: a build without the crash text has none (decision 116)."""
import bisect, hashlib, re, subprocess, sys


def run(*a): return subprocess.run(a, capture_output=True, text=True, check=True).stdout


def loaded(f):
    b = open(f, "rb").read(); out = {}
    for l in run("readelf", "-WS", f).splitlines():
        m = re.match(r"\s*\[\s*\d+\]\s+(\S+)\s+(\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+\S+\s+(\S*)", l)
        if m and "A" in m[6]: out[m[1]] = (m[3], m[5], "" if m[2] == "NOBITS" else hashlib.sha256(b[int(m[4], 16):int(m[4], 16) + int(m[5], 16)]).hexdigest())
    return out


def main(named, shipped, *at):
    a, b = loaded(named), loaded(shipped); odd = [s for s in sorted(set(a) | set(b)) if a.get(s) != b.get(s)]
    if odd or ".text" not in a: print(f"where: {named} is NOT the link of {shipped}: {' '.join(odd) or 'no .text'} differ"); return 1
    print(f"where: one link: {len(a)} loaded sections alike, .text {int(a['.text'][1], 16):,} bytes")
    names = sorted((int(p[0], 16), int(p[1], 16), p[3]) for p in (l.split(None, 3) for l in run("nm", "-S", "--defined-only", named).splitlines()) if len(p) == 4 and p[2] in "tTwW")
    if not names: print("where: no names in it"); return 1
    for x in at:
        v = int(x, 16); i = bisect.bisect_right(names, (v, 1 << 62, "")) - 1
        print(f"{x}  {names[i][2]} +{v - names[i][0]:#x}" if i >= 0 and v < names[i][0] + names[i][1] else f"{x}  no function")
    return 0


if __name__ == "__main__": sys.exit(main(*sys.argv[1:]) if len(sys.argv) > 2 else __doc__)
