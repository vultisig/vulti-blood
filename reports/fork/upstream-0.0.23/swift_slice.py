"""swift_slice.py <blood_swift> <schema.toml>...: each function of our schemas, translated to upstream's .binding
as directly as it goes, given to `blood_swift validate` alone with the types it uses. Prints what the tool says.
Our `list<T>` has no spelling there, so it is written as `list T` to see the refusal. The header given is empty: a schema that passes stops there."""
import collections, os, re, subprocess, sys, tempfile, tomllib
tool, T, F = sys.argv[1], {}, []
for p in sys.argv[2:]:
    d = tomllib.load(open(p, 'rb')); T |= d.get('types', {}); F += d.get('functions', [])
def ty(t, used):
    m = re.fullmatch(r'(list|optional|optional_fixed|rest)<(.*)>', t)
    if m: k = {'list': 'list ', 'rest': ''}.get(m[1], 'option '); return k + ty(m[2], used)
    if t in T and t not in used:
        used[t] = 1
        for f in T[t].get('fields', []): ty(f['type'], used)
        for c in T[t].get('cases', []):
            for f in c.get('fields', []): ty(f['type'], used)
    return t
def decl(n, u):
    t = T[n]; k = t['kind']; o = []
    if k == 'record': o = [f'record {n}' + (' flat' if n == 'PasswordStyle' else '')] + [f"  {f['name']} {ty(f['type'], u)}" for f in t['fields']]
    if k == 'enum': o = [f'enum {n} u32'] + [f"  {v['name']} {v['code']}" for v in t['values']]
    if k == 'variant': o = [f'tagged {n} u32'] + ['  ' + ' '.join([c['name']] + [f"{f['name']} {ty(f['type'], u)}" for f in c.get('fields', [])]) for c in t['cases']]
    if k == 'error': o = [f'error {n}'] + [f"  {c['tag']} {c['name']}" for c in t['cases']]
    return o
tally = collections.Counter(); w = tempfile.mkdtemp(); open(w + '/h.h', 'w').write('')
for f in F:
    u = {}; ps = ', '.join(f"{p['name']} {ty(p['type'], u)}" for p in f.get('params', []))
    r = ty(f['result'], u); r = 'option ' + r if f.get('none') == 'nil' else r
    err = f.get('throws') or 'MacError'; ty(err, u)
    lines = ['module Mac', 'header h.h', 'symbols vb_mac_', 'types vb_']
    done = set()
    while set(u) - done:
        for n in list(u):
            if n not in done: done.add(n); decl(n, u)
    for n in reversed(list(u)): lines += decl(n, u)
    # upstream: a text or bytes result is always fallible, a flat record's never
    fall = '' if f['result'] == 'PasswordStyle' else f' throws {err}'
    lines.append(f"fn {f['name']}({ps}) -> {r}{fall} as vb_mac_{f['name']}")
    open(w + '/s.binding', 'w').write('\n'.join(lines) + '\n')
    o = subprocess.run([tool, 'validate', '--schema', w + '/s.binding', '--header', w + '/h.h'], capture_output=True, text=True)
    m = (o.stdout + o.stderr).strip().split('\n')[0]; n = re.search(r'line (\d+)', m)
    at = lines[int(n[1]) - 1].strip() if n and 0 < int(n[1]) <= len(lines) else ''
    print(f"{f['name']}: {m[:120]}" + (f"  <- {at[:70]}" if at else ''))
    tally[re.sub(r'line \d+: ', '', m)[:90]] += 1
print(); [print(v, k) for k, v in tally.most_common()]
