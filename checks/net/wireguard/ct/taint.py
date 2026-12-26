#!/usr/bin/env python3
"""Sums up valgrind's report of ct.c (taint.py REPORT PROGRAM): each place where a branch or an
address depended on a secret, with its instruction and the last call before it."""
import collections, re, subprocess, sys
places, kind, first = collections.Counter(), None, None
code = {}
order = []
fn = "?"
for l in subprocess.run(["objdump", "-d", "--no-show-raw-insn", sys.argv[2]], stdout=subprocess.PIPE, text=True).stdout.splitlines():
    if m := re.match(r"^[0-9a-f]+ <(.+)>:$", l): fn = m[1]
    if m := re.match(r"^ +([0-9a-f]+):\t(\S.*)$", l):
        code[int(m[1], 16)] = len(order)
        order.append((int(m[1], 16), re.sub(r"\s+", " ", m[2]).strip(), fn))
def name(s): return re.sub(r"[$_][0-9a-f]{26,}$", "", re.sub(r"^(blood\$)?(wireguard_|wgct_)?", "", s))
for l in open(sys.argv[1]):
    l = re.sub(r"^==\d+== ?", "", l.rstrip())
    if "Conditional jump" in l: kind = "branch"
    elif "Use of uninit" in l: kind = "address"
    elif m := re.match(r"\s+at 0x([0-9A-F]+): (\S+)", l):
        if kind: places[(kind, int(m[1], 16), m[2])] += 1
        kind = None
    elif l.startswith("inner"): print(l)
    elif l and not l.startswith(" "): print("  ", l)
rows = []
for (k, a, f), n in places.items():
    i = code.get(a - 0x108000, code.get(a - 0x400000 + 0x400000))
    if i is None: rows.append((f, 0, f"  {k}: {f}")); continue
    call = next((order[j][1] for j in range(i, max(0, i - 40), -1) if order[j][1].startswith("call") and order[j][2] == order[i][2]), "none near")
    call = name(re.sub(r".*<(.*)>", r"\1", call))
    rows.append((name(order[i][2]), order[i][0], f"  {k}: {name(order[i][2])} at {order[i][0]:x}: {order[i][1].split('<')[0].strip()}; before it: {order[i-1][1].split('<')[0]}; last call {call}"))
for _, _, r in sorted(rows): print(r)
print(f"{len(rows)} places depend on a secret")
# Read one by one (reports/net/wireguard.md): each asks for a verdict that has been worked out without
# branches, for the time stamp, or for the length and version of a packet that was authentic.
KNOWN = {"memset", "std.bytes.cmp", "std.crypto.chacha20_poly1305_open", "std.crypto.chacha20_poly1305_open_into",
         "std.crypto.x25519_shared_into", "wgct.vn_wg_session", "wireguard.Tunnel.receive"}
new = sorted({f for f, _, _ in rows if not any(f.startswith(k) for k in KNOWN)})
here = sum(f.startswith("wireguard.Tunnel.receive") for f, _, _ in rows)
if new or here > 8: print("NEW PLACES:", new, here)
