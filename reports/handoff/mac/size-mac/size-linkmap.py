#!/usr/bin/env python3
"""Where a Blood program's bytes lie, from ld's link map: size-linkmap.py MAP WORKSPACE/app PROGRAM [top]
Blood writes one object for many packages, so parts go by a symbol's own name (package, namespace, function), not by its object file. Unwind entries
(FDE) and trap records (__blood_blame) carry their function's name or hash; "file:line" texts name their file. A constant belongs to the part whose code points at it
(ADRP and ADD in the program itself), or to "several parts". What nothing names is a row of its own."""
import re, sys, collections, struct, bisect
from pathlib import Path
C = collections.Counter
L = open(sys.argv[1], encoding='latin-1').read().split('\n')
app = Path(sys.argv[2]) if sys.argv[2] != '-' else None
io, ise, isy = (next(k for k, l in enumerate(L) if l.startswith(h)) for h in ('# Object', '# Sections', '# Symbols'))
end = next((k for k, l in enumerate(L) if l.startswith('# Dead')), len(L))
objs = {int(m[1]): m[2] for l in L[io+1:ise] if (m := re.match(r'\[\s*(\d+)\] (.*)', l))}
secs = [(int(a, 16), int(s, 16), g.strip(), n.strip()) for a, s, g, n in (l.split('\t') for l in L[ise+2:isy])]
ZERO = ('__bss', '__common', '__thread_bss')
syms = []
for l in L[isy+2:end]:
    m = re.match(r'0x([0-9A-F]+)\t0x([0-9A-F]+)\t\[\s*(\d+)\] ?(.*)', l)
    if m: syms.append((int(m[1], 16), int(m[2], 16), int(m[3]), m[4]))
# app's own functions: the folder of the file that has them
home = {}
if app:
    for f in app.rglob('*.blood'):
        r = f.relative_to(app).parts
        t = f.read_text(errors='replace'); ns = (re.search(r'(?m)^namespace (\S+)', t) or [0, ''])[1]
        if r[0] == 'tests' or ns.split('.')[0] != 'app': continue
        g = 'app: walk driver (test scripts)' if f.name == 'walk.blood' else 'app: screens' if r[0] == 'screens' else 'app: state and work'
        for n in re.findall(r'(?m)^\s*(?:pub |priv )*fn ([\w.]+)', t): home.setdefault('.'.join(ns.split('.')[1:] + [n]), g)
NET = 'tls secure relaymap tcaddr nacl disco derp wireguard tcp6 tailcat libtailcat'.split()
NEAR = 'bonjour nearby nearby_apple here road'.split()
def base(n): return re.sub(r'_[0-9a-f]{4,}$', '', n[7:].split('$')[0])
def part(n):
    b = base(n); p, _, r = b.partition('.')
    if p == 'std': return 'std.rt (the runtime\'s Blood half)' if r.startswith('rt.') else 'std: crypto' if r.startswith('crypto') else 'std: the rest'
    if p.startswith('vulti_app_'):
        m = p[10:]
        if m == 'app':
            if 'walk.' in r[:5]: return 'app: walk driver (test scripts)'
            for k in (r, r.rsplit('.', 1)[-1]):
                if k in home: return home[k]
            return 'app: not placed by name'
        if m == 'mac': return 'core: its calls for the app (mac/blood-ffi)'
        if m == 'agent': return 'core: agent'
        return 'core: ' + m
    q = p.split('_')[0]
    if p.startswith('ui_shell') : return 'ui_shell (Mac services)'
    if p.startswith('ui_keys'): return 'ui_keys with CryptoKit glue'
    if p.startswith('nearby_apple'): q = 'nearby_apple'
    if q in NET: return 'net: ' + q
    if q in NEAR: return 'net, near: ' + q
    if q == 'ui' or p.startswith(('ui.', 'ui_')): return 'pkg/ui (Blood)'
    if q in ('image', 'cbor', 'mlkem', 'xchacha', 'relay', 'mcp', 'native', 'objc'): return {'mlkem': 'core: mlkem', 'xchacha': 'core: xchacha', 'image': 'pkg/image', 'cbor': 'pkg/cbor'}.get(q, q)
    if p == 'priv': return "Blood's runtime and type glue"
    return 'other: ' + p
def cpart(o, n):
    p = objs[o]
    if 'libvulti_keys' in p: return 'ui_keys with CryptoKit glue'
    if o == 0: return 'linker (stubs, unwind index, selectors)'
    if re.match(r'^_+blood_(rt|drop|retain|buf|rehome|blk|unwind|dead)|^l_*blood|^___blood', n): return "Blood's runtime and type glue"
    return None
# objects that hold C (no Blood function in them)
blood = {o for a, s, o, n in syms if n.startswith('_blood$')}
def where(a):
    for x in secs:
        if x[0] <= a < x[0] + x[1]: return x
hashes = {n.rsplit('$', 1)[1]: part(n) for a, s, o, n in syms if n.startswith('_blood$')}
# who points at what
syms.sort(); A = [s[0] for s in syms]; prog = open(sys.argv[3], 'rb').read(); refs = collections.defaultdict(set)
tx = next(x for x in secs if x[3] == '__text'); W = struct.unpack(f'<{tx[1]//4}I', prog[tx[0]-0x100000000:tx[0]-0x100000000+tx[1]//4*4]); reg = {}
def whose(pc):
    a, s, o, n = syms[bisect.bisect_right(A, pc) - 1]
    return part(n) if n.startswith('_blood$') else cpart(o, n) or ('pkg/ui, the C of the Mac (window, Metal, text)' if o not in blood else "Blood's runtime and type glue")
for n, w in enumerate(W):
    if w & 0x9F000000 == 0x90000000:
        im = ((w >> 5 & 0x7FFFF) << 2) | (w >> 29 & 3); im -= (1 << 21) if im >> 20 & 1 else 0
        reg[w & 31] = (((tx[0] + 4*n) & ~0xFFF) + (im << 12), n)
    elif w & 0xFFC00000 == 0x91000000 and (w >> 5 & 31) in reg and n - reg[w >> 5 & 31][1] < 60:
        a = reg[w >> 5 & 31][0] + (w >> 10 & 0xFFF); k = bisect.bisect_right(A, a) - 1
        if k >= 0 and syms[k][0] <= a < syms[k][0] + max(syms[k][1], 1) and not tx[0] <= a < tx[0] + tx[1]: refs[syms[k][0]].add(whose(tx[0] + 4*n))
    # a register written again points there no more (a store or a branch writes none)
    if w & 0x9F000000 != 0x90000000 and not (w & 0x0A000000 == 0x08000000 and not w >> 22 & 3) and w >> 26 & 31 != 5: reg.pop(w & 31, None)
def pointed(a, other):
    w = refs.get(a)
    return other if not w else next(iter(w)) if len(w) == 1 else 'texts and constants of several parts'
tables = C(); T = collections.defaultdict(C); tot = C(); big = []; same = collections.defaultdict(list); seg = C(); sect = {}
def filepart(p):
    if p.startswith('std/'): return 'std: crypto' if 'crypto' in p else "std.rt (the runtime's Blood half)" if '/rt' in p else 'std: the rest'
    if p.startswith('pkg/ui'): return 'pkg/ui (Blood)'
    if p.startswith('pkg/'): return 'pkg/' + p.split('/')[1]
    if p.startswith('app/'):
        d = p.split('/')[1]
        return 'app: walk driver (test scripts)' if d == 'walk.blood' else 'app: screens' if d == 'screens' else 'app: state and work' if d == 'core' or d.endswith('.blood') else 'core: its calls for the app (mac/blood-ffi)' if d == 'mac' else 'core: ' + {'picture_key': 'picture', 'share': 'share', 'shares': 'key_shares'}.get(d, d)
    if p.startswith('shell/ui_shell'): return 'ui_shell (Mac services)'
    if p.startswith('shell/ui_keys'): return 'ui_keys with CryptoKit glue'
    if p.startswith('blood/net/'): q = p.split('/')[2]; return ('net: ' if q in NET else 'net, near: ') + q
    if p.startswith('blood/'): return 'core: ' + p.split('/')[1]
    return None
cobj = {}
COBJ = {o for a, s, o, n in syms if n in ('_ui_metallib', '_blood_ui_poll_impl', '_blood_ui_open', '_ui_mac_a11y_update')} | {o for o, p in objs.items() if 'libvulti_keys' in p}
def in_c(o): return o in COBJ
for a, s, o, n in syms:
    if not s: continue
    x = where(a)
    if not x or x[3] in ZERO: continue
    k = {'__text': 'code', '__eh_frame': 'unwind', '__unwind_info': 'unwind', '__gcc_except_tab': 'unwind', '__blood_blame': 'traps'}.get(x[3], 'data')
    sect[x[2:]] = sect.get(x[2:], 0) + s
    if n.startswith('_blood$'):
        p = part(n)
        if k == 'code': same[base(n)].append(s)
    elif n.startswith('FDE for: _blood$'): p = part(n[9:])
    elif n.startswith('FDE for: '): p = cpart(o, n[9:]) or ('pkg/ui, the C of the Mac (window, Metal, text)' if o not in blood else "Blood's runtime and type glue")
    elif (m := re.match(r'_\.fn_([0-9a-f]{32})$', n)): p = hashes.get(m[1], 'trap records of functions with no symbol')
    elif (m := re.match(r'literal string: ((?:std|pkg|app|shell|blood|relay|mcp|native_host)/\S+\.blood):\d+$', n)): p = filepart(m[1]) or 'other texts'; k = 'traps'
    elif n.startswith('l_.lsite'): p = pointed(a, 'trap places (12 bytes each) that nothing names'); k = 'traps'
    elif n.startswith('literal string: \\n0.bg') or n.startswith('_qconst_val_bf947ab3'): p = 'core: psl'
    elif re.match(r'literal string|_qconst|l_\.qstr|_\.u_|\d+-byte-literal|_qfnthunk|anon|CFI', n) and (o in blood or o == 0 or n.startswith(('_qconst', 'l_.qstr', '_.u_')) or not in_c(o)): p = pointed(a, 'texts and constants that nothing names') if not n.startswith(('_qfnthunk', 'CFI')) else "Blood's runtime and type glue"
    else: p = cpart(o, n) or ('pkg/ui, the C of the Mac (window, Metal, text)' if o not in blood else "Blood's runtime and type glue")
    T[p][k] += s; cobj.setdefault(p, C())[o] += s
    big.append((s, n, p, x[3]))
for x in secs:
    if x[3] in ZERO: seg['zero fill'] += x[1]; continue
    seg[x[2]] += x[1]; u = x[1] - sect.get(x[2:], 0)
    if u: T['padding'][{'__text': 'code'}.get(x[3], 'data')] += u
print('segments', dict(seg)); [print('  ', x[2], x[3], x[1]) for x in secs if x[1] > 20000]
al = sum(sum(c.values()) for c in T.values())
print(f"{'part':52}{'code':>10}{'unwind':>9}{'traps':>9}{'data':>9}{'all':>11}{'%':>6}")
for p, c in sorted(T.items(), key=lambda t: -sum(t[1].values())): v = sum(c.values()); print(f"{p:52}{c['code']:>10}{c['unwind']:>9}{c['traps']:>9}{c['data']:>9}{v:>11}{v/al*100:6.1f}")
print('sum', al)
G = C(); 
for p, c in T.items(): G[p.split(':')[0]] += sum(c.values())
print('groups', G.most_common())
top = int(sys.argv[4]) if len(sys.argv) > 4 else 20
kinds = C()
for s, n, p, x in big:
    if s < 1000 or x not in ('__const', '__cstring') : continue
    if 'metallib' in n or 'shaders_msl' in n: kinds['shaders: compiled 110,607 and their source'] += s
    elif p == 'core: psl': kinds['public suffix list'] += s
    elif p in ('core: health', 'core: genpass'): kinds['word lists (health, generator)'] += s
    elif p in ('std: crypto', 'net: tls', 'core: key_shares', 'core: vault') and '_qconst' in n and s != 3744 and s != 1224: kinds['curve and cipher tables'] += s
    elif s in (3744, 3704, 1224, 1208): kinds['letters of text.ends_word, carried in six ports'] += s
    elif p.startswith('std'): kinds['std: numbers, letters of Unicode, deflate'] += s
    elif p == 'pkg/image': kinds['pictures (decoders)'] += s
    else: kinds['others of 1,000 bytes or more: ' + p] += s
print('tables of 1,000 bytes or more', sum(kinds.values())); [print('  ', v, k) for k, v in kinds.most_common()]
print('largest'); [print(s, x, p, n[:110]) for s, n, p, x in sorted(big, reverse=True)[:top]]
R = sorted(((sum(v) - max(v), len(v), sum(v), k) for k, v in same.items() if len(v) > 1), reverse=True)
print('one name, several bodies:', len(R), 'names,', sum(r[1] for r in R), 'bodies,', sum(r[2] for r in R), 'bytes; beyond the largest of each', sum(r[0] for r in R))
[print('  ', *r) for r in R[:25]]
M = collections.defaultdict(list)
for k, v in same.items():
    m = re.match(r'vulti_app_(\w+(?:\.\w+)*?)\.(text|sjson|login_page|sites|frost|p256|p384|u384|c384|rules|tables|base32|cryp)\.(.+)$', k)
    if m: M[m[2] + '.' + m[3]].append((sum(v), m[1]))
D = [(sum(x[0] for x in v) - max(v)[0], len(v), k, [x[1] for x in v]) for k, v in M.items() if len(v) > 1]
print('one source file carried in several ports:', len(D), 'functions, beyond the largest of each', sum(d[0] for d in D)); [print('  ', *d) for d in sorted(D, reverse=True)[:15]]
