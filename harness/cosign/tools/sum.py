#!/usr/bin/env python3
# Adds up the slices run-full.sh wrote: each test's counts, then the totals.
import glob, os, re, sys, collections
tests = collections.OrderedDict()
for f in sorted(glob.glob(os.path.join(sys.argv[1], '*.txt'))):
    name = re.sub(r'-\d+\.txt$', '', os.path.basename(f))
    t = tests.setdefault(name, [collections.Counter(), 0, 0, 0, 0, 0])
    text = open(f).read()
    t[4] += 1
    t[5] += len(re.findall(r'^test result: ok\. 1 passed', text, re.M))
    for w, n in re.findall(r'^  (.{44}) (\d+)$', text, re.M):
        t[0][w.rstrip()] += int(n)
    for c, r, m in re.findall(r'comparisons (\d+), refused by both (\d+), mismatches (\d+)', text):
        t[1] += int(c); t[2] += int(r); t[3] += int(m)
# Slices that overlap would be counted twice: every range must be its own.
ranges = collections.defaultdict(list)
for f in sorted(glob.glob(os.path.join(sys.argv[1], '*.txt'))):
    for n, a, b in re.findall(r'^(\S+): seed \S+, cases (\d+)\.\.(\d+)$', open(f).read(), re.M):
        ranges[n].append((int(a), int(b)))
for n, r in ranges.items():
    r.sort()
    for x, y in zip(r, r[1:]):
        if y[0] != x[1]: sys.exit(f'{n}: slices {x} and {y} overlap or leave a gap: no totals')
    if r[0][0] != 0: sys.exit(f'{n}: starts at {r[0][0]}: no totals')
total = [0, 0, 0]
for name, (notes, c, r, m, files, ok) in tests.items():
    print(f'{name}: comparisons {c}, refused by both {r}, mismatches {m}; slices passed {ok}/{files}')
    for w in sorted(notes): print(f'  {w:<44} {notes[w]}')
    total = [total[0] + c, total[1] + r, total[2] + m]
print('TOTAL: comparisons {}, refused by both {}, mismatches {}'.format(*total))
failed = os.path.join(sys.argv[1], 'failed')
print(open(failed).read() if os.path.exists(failed) else 'no slice failed')
