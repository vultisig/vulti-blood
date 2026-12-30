"""pick.py CASES N OUT FUNCTION ...: N cases of each function that the Rust answered (not refused), out of what mac/differential's program made, and
of the cases before them only those that made an object they use, or changed it (a session counts its messages)."""
import collections, struct, sys
src, most, out, names = sys.argv[1], int(sys.argv[2]), sys.argv[3], set(sys.argv[4:])
place = lambda v: v >> 8 == 0x0B1EC70B1EC70B
cases, data = [], open(src, "rb").read(); at = 0
while True:
    n = struct.unpack_from("<I", data, at)[0]
    if not n: break
    b = memoryview(data)[at + 4:at + 4 + n]; at += 4 + n
    l = b[0] & 127; name = bytes(b[1:1 + l]).decode(); p = 1 + l; k = b[p]; p += 1; sizes = []
    for _ in range(k): m = struct.unpack_from("<I", b, p)[0]; p += 4 + m; sizes.append(m)
    xs = struct.unpack_from(f"<{b[p]}Q", b, p + 1); p += 1 + 8 * b[p]; r = struct.unpack_from("<I", b, p)[0]; p += 4 + r
    want = struct.unpack_from("<i", b, p)[0]; ans = bytes(b[p + 4:]) if want > 0 else b""
    made = []
    if want >= 9 and ans[0] == 0:
        i = 0
        while i < 8 and 9 + 8 * i <= want and place(v := struct.unpack_from("<Q", ans, 1 + 8 * i)[0]): made.append(v); i += 1
        if not made:
            while i < 8 and 9 + 8 * i <= want and place(v := struct.unpack_from("<Q", ans, want - 8 * (i + 1))[0]): made.append(v); i += 1
    cases.append((name, [x for x in xs if place(x)], made, want > 0 and (ans[0] == 0 or len(ans) < 9), b, tuple(sizes), b[0] >> 7))
# Of the many lengths, the commonest first: calls can only be held against others of the same lengths.
common = collections.Counter((c[0], c[5], len(c[4])) for c in cases if c[0] in names and c[3])
take, seen = set(), collections.Counter()
for i in sorted((i for i, c in enumerate(cases) if c[0] in names and c[3]), key=lambda i: (-common[cases[i][0], cases[i][5], len(cases[i][4])], i)):
    if seen[cases[i][0]] < most: take.add(i); seen[cases[i][0]] += 1
maker, uses, need = {}, {}, {}
for i, c in enumerate(cases):
    need[i] = [j for x in c[1] if x in maker for j in [maker[x]] + uses[x]]
    for x in c[1]:
        if x in maker and (c[6] or "session" in c[0]): uses[x].append(i)
    for x in c[2]: maker[x] = i; uses[x] = []
todo = list(take)
while todo:
    for j in need[todo.pop()]:
        if j not in take: take.add(j); todo.append(j)
# Two that share a place: the maker kept for a later one may stand before the use of an earlier object. In their order, each use has its latest maker.
with open(out, "wb") as o:
    for i in sorted(take): o.write(struct.pack("<I", len(cases[i][4])) + cases[i][4])
    o.write(bytes(4))
print(len(take), "cases:", dict(seen))
