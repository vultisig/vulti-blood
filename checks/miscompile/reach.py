#!/usr/bin/env python3
"""For each nested-loop site of scan_src.py: can an exported function reach it, and does a harness name that export?

  python3 -I reach.py ROOT IR_DIR SITES     IR_DIR from emit_all.sh, SITES the output of scan_src.py

Reached means there is a path of calls (or references) in the library's IR. It is not a measurement that a
harness's inputs went through the loop.
"""
import re, sys, os, glob, collections
root, irdir, sites = sys.argv[1:4]
harness = ''
for p in glob.glob(root + '/harness*/**/*', recursive=True) + glob.glob(root + '/seam/*.h'):
    if os.path.isfile(p) and p.endswith(('.rs', '.c', '.kt', '.swift', '.sh', '.py')): harness += open(p, errors='replace').read() + '\n'
words = set(re.findall(r'\w+', harness))
def load(pk):
    calls, names = {}, collections.defaultdict(set); fn = None
    for ll in glob.glob(f'{irdir}/{pk}/**/*.ll', recursive=True):
        for line in open(ll, errors='replace'):
            if line.startswith('define '):
                m = re.search(r'@"?([^"( ]+)"?\(', line); fn = m[1]; calls.setdefault(fn, set())
                b = re.match(r'blood\$[^$]*?_?([\w.]+)\$', fn)
                if b: names[re.sub(r'_[0-9a-f]{12,}$', '', b[1].split('.')[-1])].add(fn)
            elif line.startswith('}'): fn = None
            elif fn: calls[fn].update(re.findall(r'@"?([\w.$]+)"?', line))
    return calls, names
def source(folder):
    r = collections.defaultdict(str)
    for p in glob.glob(folder + '/**/*.blood', recursive=True):
        if p.endswith('_tests.blood') or '/.blood/' in p: continue
        t = re.sub(r'//[^\n]*', '', open(p).read())
        for b in re.finditer(r'^[ \t]*(?:pub |priv )*fn\s+([\w.]+)(.*?)(?=^[ \t]*(?:pub |priv )*(?:fn\s|test\s|struct\s|enum\s)|\Z)', t, re.M | re.S):
            r[b[1].split('.')[-1]] += b[2]
    return r
out = collections.Counter(); cache = {}; src_calls = {}
for line in open(sites):
    m = re.match(r'(PAIR|TRI|DERIVED)( CARRIED)?\s+(blood/\S+):(\d+)\s+(\S+)', line)
    if not m or '_tests.blood' in m[3] or '/ui_' in m[3]: continue
    parts = m[3].split('/'); pk = parts[1] + ('_' + parts[2] if parts[1] == 'helpers' else '')
    where = f'{m[3]}:{m[4]} {m[5]}'
    if not os.path.isdir(f'{irdir}/{pk}'): out['no IR']; out['no IR'] += 1; print('no IR       ', where); continue
    if pk not in cache:
        calls, names = load(pk)
        rev = collections.defaultdict(set)
        for f, cs in calls.items():
            for c in cs: rev[c].add(f)
        cache[pk] = (calls, names, rev)
    calls, names, rev = cache[pk]
    here = set()
    # the enclosing function by the source, as the scan's name can be a type's
    src = open(f'{root}/{m[3]}').read().split('\n')
    fnname = next((re.search(r'\bfn\s+([\w.]+)', l)[1].split('.')[-1] for l in reversed(src[:int(m[4])]) if re.search(r'^\s*(?:pub |priv )*fn\s+[\w.]+', l)), m[5])
    here = names.get(fnname, set())
    how = ''
    if not here:
        # inlined before the IR, or not in the library: climb the callers in the package's source
        if pk not in src_calls: src_calls[pk] = source(os.path.dirname(f'{root}/{m[3]}').split('/blood/')[0] + '/blood/' + '/'.join(parts[1:3] if parts[1] == 'helpers' else parts[1:2]))
        front, done = {fnname}, {fnname}
        while front and not here:
            up = {c for f in front for c, body in src_calls[pk].items() if re.search(r'(?<!\w)' + re.escape(f) + r'\s*[(<]', body)} - done
            for c in up: here |= names.get(c, set())
            done |= up; front = up
        how = ' (inlined)' if here else ''
        if not here:
            out['not in the library'] += 1; print('not in lib  ', where, fnname, '; its callers in the source:', ', '.join(sorted(done - {fnname})[:4]) or 'none but tests'); continue
    if not here: out['not by name'] += 1; print('not by name ', where, fnname); continue
    seen, todo = set(here), list(here)
    while todo:
        for g in rev.get(todo.pop(), ()):
            if g not in seen: seen.add(g); todo.append(g)
    ex = sorted(f for f in seen if not f.startswith(('blood$', '__', '.')) )
    hit = [e for e in ex if e in words or (e.startswith(f'vb_{pk}_') and f'"{e[len(pk) + 4:]}"' in harness)]
    k = 'harness' if hit else ('main only' if ex == ['main'] else 'NO HARNESS')
    out[k] += 1; print(f'{k:12}', where, fnname + how, '<-', ', '.join((hit or ex)[:3]))
print(dict(out))
