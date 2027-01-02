# saved_row.py FOLDER     of four raw screens (form1, form2, closed1, closed2) the row of pixels that is the same in both lists and in neither form, with the most
# colours in it. Prints the row, its first byte (counted from 1), its length, and its MD5: what the phone then compares.
import hashlib, struct, sys
i = [open(f"{sys.argv[1]}/{n}", "rb").read() for n in ("form1", "form2", "closed1", "closed2")]
w, h = struct.unpack("<II", i[0][:8])
best = None
for y in range(80, h - 100):
    o = 16 + y * w * 4
    f1, f2, c1, c2 = (x[o:o + w * 4] for x in i)
    n = len({c1[k:k + 4] for k in range(0, w * 4, 4)})
    if c1 == c2 and c1 not in (f1, f2) and n > 3 and (best is None or n > best[0]):
        best = (n, y, o + 1, w * 4, hashlib.md5(c1).hexdigest())
if not best:
    sys.exit("no such row")
print(*best[1:])
