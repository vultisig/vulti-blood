import sys, collections, statistics as st
r = collections.OrderedDict()
for l in open(sys.argv[1]):
    k, n, load, w, v = l.rstrip("\n").split("\t"); r.setdefault(w, collections.OrderedDict()).setdefault(k, []).append((float(v), float(load)))
for w, d in r.items():
    for k, v in d.items():
        x = sorted(a for a, _ in v); q = st.quantiles(x, n=4) if len(x) > 3 else (0, 0, 0)
        print(f"{w} | {k} | n {len(x)} | median {st.median(x):.0f} | {x[0]:.0f} to {x[-1]:.0f} | quarters {q[0]:.0f}, {q[2]:.0f} | {' '.join('%.0f' % a for a in x)} | load {min(b for _, b in v)} to {max(b for _, b in v)}")
