#!/bin/zsh
# collate.sh : every run of the three kinds through osread.py -> os-all.tsv (kind size step measure ms, one line a run), then medians.
cd ${0:A:h}; : > os-all.tsv; O=baseline-time/r1
for n in 1000 10000; do for r in 1 2 3 4 5; do
 for k in main beside; do python3 osread.py $k $n os/$k-$n-$r/A.log os/$k-$n-$r/samp.tsv | sed "s/^/$r	/" >> os-all.tsv; done
 python3 osread.py swift $n $O/logs/app-os-$n-$r.log $O/logs/samp-$n-$r.tsv | sed "s/^/$r	/" >> os-all.tsv
done; done
python3 - <<'P' > os-table.md
import collections, statistics
d = collections.OrderedDict()
for l in open('os-all.tsv'):
    r, k, n, s, m, v = l.rstrip('\n').split('\t'); d.setdefault((int(n), s, m), {}).setdefault(k, []).append(float(v))
f = lambda x: '%.1f' % x if x < 10 else '%.0f' % x
print('| Logins | Step | Measure, ms | Swift: runs | **median** | Blood, jobs on threads: runs | **median** | Blood as main\'s walk: runs | **median** |\n|--:|---|---|---|--:|---|--:|---|--:|')
for (n, s, m), x in d.items():
    c = []
    for k in ('swift', 'beside', 'main'):
        v = x.get(k)
        c.append(f"{', '.join(map(f, v))}{'' if len(v) == 5 else ' (%d runs)' % len(v)} | **{f(statistics.median(v))}**" if v else ' | ')
    print(f"| {n:,} | {s} | {m} | {' | '.join(c)} |")
P
