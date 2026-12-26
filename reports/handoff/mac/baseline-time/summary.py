"""summary.py results.tsv   ->  the Markdown table: five runs, median, load before each."""
import collections, sys
rows = collections.OrderedDict()
for l in open(sys.argv[1]):
    what, run, load, n, name, ms = l.rstrip('\n').split('\t')
    rows.setdefault((what, int(n), name), []).append((int(run), float(load), float(ms)))
f = lambda x: '%.2f' % x if x < 10 else '%.0f' % x
print('| Part | Logins | Measurement | Runs (ms) | Median | Load |\n|---|---|---|---|---|---|')
for (what, n, name), r in rows.items():
    r.sort(); v = sorted(x[2] for x in r); k = len(v)
    med = v[k // 2] if k % 2 else (v[k // 2 - 1] + v[k // 2]) / 2
    ls = [x[1] for x in r]
    print(f"| {what} | {n:,} | {name} | {', '.join(f(x[2]) for x in r)}{'' if k == 5 else f' ({k} runs)'} | **{f(med)}** | {min(ls):.1f} to {max(ls):.1f} |")
