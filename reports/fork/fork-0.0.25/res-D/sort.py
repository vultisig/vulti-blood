#!/usr/bin/env python3
"""sort.py <$R/res> [folder] [lang-dev|lang-release]: sorts the results of suite.sh, test by test, and writes the lists into the folder, or beside this file.
needs clang 23 = the failure's own text is that of ir_judge_cc() returning "": `assert cc != ""` or an empty command. UNTESTED."""
import re, sys, glob, os
res, here = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.abspath(__file__))
run = sys.argv[3] if len(sys.argv) > 3 else 'suite'; rows = {}
for t in sorted(glob.glob(res + ('/suite-[123].txt' if run == 'suite' else f'/{run}.txt'))):
    for l in open(t):
        side, f, rc, rest = (l.rstrip('\n').split(' ', 3) + [''])[:4]
        rows[side, f] = (int(rc), rest)
def text(side, f): return open(f'{res}/{run}/{side}.{f.replace("/", "_")}', errors='replace').read()
def fails(side, f):
    """{test name: its failure text}"""
    out, name, prev = {}, None, ''
    for l in text(side, f).splitlines():
        if re.match(r'  fail\b', l): name = re.sub(r' \(depth \d+.*$', '', prev); out[name] = l + '\n'
        elif name and l.startswith('  rerun:'): name = None
        elif name: out[name] += l + '\n'
        prev = l
    return out
NOCC = re.compile(r'sh: 1: : Permission denied|^"" == ""$', re.M)
SAN = re.compile(r'cannot find \S*libclang_rt|libclang_rt\S*: No such file')
OOM = re.compile(r'out of memory|Cannot allocate|cannot allocate|signal 9|SIGKILL', re.I)
L = {k: [] for k in ('ours', 'upstream', 'clang23', 'sanitizer', 'notest', 'pending', 'other')}; passed = tests = 0
for (side, f), (rc, rest) in sorted(rows.items()):
    if side != 'fork': continue
    m = re.search(r'passed=(\d+)', rest); tests += int(m[1]) if m else 0
    if rc == 0: passed += 1; continue
    t = text('fork', f)
    if rc == 2 and 'no matching tests' in t: L['notest'].append(f); continue
    if rc in (124, 137) or not rest or 'superseded' in t or OOM.search(t) or not fails('fork', f):
        L['other'].append(f'{f} | rc={rc} {rest} | {" ".join(t.split())[-300:]}'); continue
    p = rows.get(('plain', f)); pf = fails('plain', f) if p and p[0] else {}
    for n, why in fails('fork', f).items():
        first = ' '.join(why.split())[:260]
        if NOCC.search(why): L['clang23'].append(f'{f} | {n}')
        elif SAN.search(why): L['sanitizer'].append(f'{f} | {n}')
        elif p is None and os.path.exists(f'{res}/../src-plain/{f}'): L['pending'].append(f'{f} | {n} | {first}')
        elif n in pf: L['upstream'].append(f'{f} | {n} | {first}')
        else: L['ours'].append(f'{f} | {n} | {first}')
names = {'ours': 'OURS: fails on the fork, not on plain 0.0.25', 'upstream': 'fails on plain 0.0.25 too',
 'clang23': 'needs clang 23: UNTESTED here', 'sanitizer': 'needs libclang-rt-23-dev: UNTESTED until it is in, at the end of the run',
 'notest': 'no test for this machine (rc 2)', 'pending': 'failed, plain not run yet',
 'other': 'no verdict: timeout, memory, refused, not compiled'}
for k, v in L.items(): open(f'{here}/{k}.txt', 'w').write(f'# {names[k]}\n' + ''.join(x + '\n' for x in v))
nf = sum(s == 'fork' for s, _ in rows)
s = f'{nf} files run; {passed} passed whole ({tests} tests passed in all files)\n' + ''.join(
 f'{names[k]}: {len(v)} {"tests in " + str(len({x.split(" | ")[0] for x in v})) + " files" if k not in ("notest", "other") else "files"}\n' for k, v in L.items())
open(here + '/summary.txt', 'w').write(s); print(s, end='')
