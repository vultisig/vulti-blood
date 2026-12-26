#!/usr/bin/env python3
"""Lists nested loops in Blood sources whose inner start or bound depends on the outer index.

  python3 -I scan_src.py ROOT        ROOT: the repository

Text only: comments and strings are cut, blocks followed by braces, one function at a time.
A loop is `while X < B`, `while X <= B`, `while X > B`, ... or `for X in A..B`. Classes:
  PAIR      j starts at i + k and both loops have the same bound: the shape the pass looks for
  TRI       any other dependence of the inner start or bound on the outer index
  DERIVED   the dependence goes through locals set in the outer loop's body (`let start = ...`)
CARRIED is added when the outer index is not set in the block right round the outer loop
(so the outer loop could go on where it stopped), which is what makes the rewritten bound wrong.
"""
import re, sys, os, glob, hashlib
root = sys.argv[1]
def clean(t):
    t = re.sub(r'"(?:\\.|[^"\\\n])*"', lambda m: '"' + ' ' * (len(m[0]) - 2) + '"', t)
    return re.sub(r'//[^\n]*', lambda m: ' ' * len(m[0]), t)
word = lambda v, s: re.search(r'(?<![\w.])' + re.escape(v) + r'(?!\w)', s) is not None
norm = lambda s: re.sub(r'\s+|u64|\(|\)', '', s)
seen, loops_total, sites = {}, 0, []
for path in sorted(glob.glob(root + '/blood/**/*.blood', recursive=True)):
    if '/.blood/' in path or path.endswith('package.blood'): continue
    raw = open(path).read(); rel = os.path.relpath(path, root)
    h = hashlib.sha256(raw.encode()).hexdigest()
    if h in seen: seen[h].append(rel); continue
    seen[h] = [rel]
    t = clean(raw); stack = []; stmt = 0; fn = '?'
    for i, ch in enumerate(t):
        if ch == '{':
            head = t[stmt:i].strip().split('\n')[-1].strip()
            line = t.count('\n', 0, i) + 1
            m = re.search(r'\bfn\s+(\w+)', t[max(0, t.rfind('\n\n', 0, i)):i])
            if m and re.search(r'\bfn\s', t[stmt:i]): fn = m[1]
            lp = None
            m = re.search(r'\bwhile\s+(.+)$', head)
            if m:
                c = re.match(r'(\w+)(?:\.to_u\d+\(\))?\s*(<=|<|>=|>|!=)\s*(.+)$', m[1])
                lp = dict(kind='while', var=c[1] if c else None, bound=c[3] if c else m[1], op=c[2] if c else '', start=None, line=line, fn=fn)
                if c:
                    # the last assignment to the index before the loop, inside the enclosing block
                    beg = stack[-1]['pos'] if stack else 0
                    a = [x for x in re.finditer(r'(?:let\s+)?(?<![\w.\[])' + c[1] + r'\s*(?::\s*\w+\s*)?=(?!=)\s*([^\n;]+)', t[beg:i])]
                    lp['start'] = a[-1][1].strip() if a else None
            m = re.search(r'\bfor\s+(?:mut\s+)?(\w+)\s*(?::\s*\w+)?\s+in\s+(.+)$', head)
            if m:
                r = m[2]; ab = r.split('..', 1)
                lp = dict(kind='for', var=m[1], op='<', line=line, fn=fn,
                          start=ab[0].strip() if len(ab) == 2 else '0', bound=ab[1].strip() if len(ab) == 2 else r)
            if lp:
                loops_total += 1
                for o in [s['lp'] for s in stack if s.get('lp')][::-1]:
                    v = o['var']
                    if not v: continue
                    ds = lp['start'] is not None and word(v, lp['start'])
                    db = word(v, lp['bound'])
                    if ds or db:
                        pair = ds and not db and re.fullmatch(r'\(?' + v + r'\s*\+\s*\w+\)?', lp['start']) and norm(lp['bound']) == norm(o['bound'])
                        sites.append((rel, lp['fn'], o, lp, 'PAIR' if pair else 'TRI', o['start'] is None))
                        break
                    # through locals: names given a value that uses the outer index, or such a name
                    pos = next(s['pos'] for s in stack if s.get('lp') is o)
                    via = {v}
                    for _ in range(3):
                        for a in re.finditer(r'(?:let\s+)?(?<![\w.\[])(\w+)\s*(?::\s*\w+\s*)?=(?!=)\s*([^\n;]+)', t[pos:i]):
                            if any(word(x, a[2]) for x in via): via.add(a[1])
                    if any(word(x, (lp['start'] or '') + ' ' + lp['bound']) for x in via - {v, lp['var']}):
                        sites.append((rel, lp['fn'], o, lp, 'DERIVED', o['start'] is None))
                        break
            stack.append(dict(pos=i, lp=lp)); stmt = i + 1
        elif ch == '}':
            if stack: stack.pop()
            stmt = i + 1
        elif ch == '\n' or ch == ';': 
            if ch == ';': stmt = i + 1
copies = {v[0]: v[1:] for v in seen.values()}
for rel, fn, o, l, c, carried in sites:
    n = len(copies[rel])
    print(f"{c}{' CARRIED' if carried else ''}  {rel}:{l['line']}  {fn}  outer:{o['line']} {o['var']}={o['start']} {o['op']} {o['bound']}  inner {l['var']}={l['start']} {l['op']} {l['bound']}" + (f"  (+{n} identical files)" if n else ''))
print(f"{len(seen)} distinct files, {loops_total} loops, {len(sites)} sites")
