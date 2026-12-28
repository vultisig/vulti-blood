"""loads.sh: reads llvm-objdump's text."""
import re, sys

text = open(sys.argv[1]).read()
arm = 'aarch64' in text[:4000] or 'arm64' in text[:4000]
bodies = {}
for m in re.finditer(r'^[0-9a-f]+ <([^>\n]+)>:\n(.*?)(?=^\s*$|^[0-9a-f]+ <|\Z)', text, re.M | re.S):
    bodies.setdefault(m[1].lstrip('_') if m[1].startswith('_vb_') else m[1], m[2])
bad = 0


def loads(body):
    """(what is loaded into, base, offset, the line) of each load, in order; an update of a register from another as well."""
    for l in body.split('\n'):
        i = re.sub(r'^\s*[0-9a-f]+:\s*', '', l).split('#')[0].strip() if not arm else re.sub(r'^\s*[0-9a-f]+:\s*', '', l).split('//')[0].strip()
        if arm:
            m = re.match(r'(ld[a-z0-9]*)\s+(.*?),\s*\[([a-z0-9]+)(?:,\s*#?(-?0x[0-9a-f]+|-?\d+))?', i)
            if m: yield re.findall(r'[xwqdsbh]\d+', m[2]), m[3], int(m[4] or '0', 0), i
        else:
            m = re.match(r'(v?mov[a-z0-9]*|v?movups|add[a-z]*|cmp[a-z]*|test[a-z]*|xor[a-z]*|or[a-z]*|and[a-z]*|sub[a-z]*|lea[a-z]*)\s+(.*)$', i)
            if not m or m[1].startswith('lea'): continue
            a = re.match(r'(-?0x[0-9a-f]+)?\(%(r[a-z0-9]+)[^)]*\)\s*,\s*(.*)$', m[2])
            b = re.match(r'.*,\s*(-?0x[0-9a-f]+)?\(%(r[a-z0-9]+)[^)]*\)$', m[2])
            if a: yield re.findall(r'%([a-z0-9]+)', a[3]), a[2], int(a[1] or '0', 0), i
            elif b and not m[1].startswith(('mov', 'vmov')): yield [], b[2], int(b[1] or '0', 0), i


def whole(r):
    """One name for a register's parts."""
    if arm: return re.sub(r'^w', 'x', r)
    r = re.sub(r'd$|w$|b$', '', r) if re.match(r'r\d', r) else r
    return {'e' + s: 'r' + s for s in ('ax', 'bx', 'cx', 'dx', 'si', 'di', 'bp', 'sp')}.get(r, r)


def named(part):
    """The function by that name: as C calls it, and as the app does, which are two."""
    return [(('C: ' if k == part else 'Blood: ') + part, bodies[k]) for k in bodies if k == part or k.startswith('blood$') and re.search(re.escape(part) + r'(_[0-9a-f]+)?\$', k)]


frame = {'x29', 'sp'} if arm else {'rbp', 'rsp'}
for call in ('vb_mac_key_share_device_id', 'vb_mac_key_share_epoch'):
  there = named(call)
  if len(there) != 2: print(f'  {call}: {len(there)} functions, not two: READ IT'); bad = 1
  for call, b in there:
    if 'hot_slot_lease' not in b:
        print(f'  {call}: its lease is elsewhere: READ IT'); bad = 1; continue
    after = b[b.index('hot_slot_lease'):]
    after = after[:after.index('export_leave')] if 'export_leave' in after else after
    share, of_share, others = None, [], []
    for to, base, off, line in loads(after):
        if base in frame: continue
        if share is None and off == 0x20 and to: share = whole(to[0]); print(f'  {call}: the block   {line}'); continue
        if share and whole(base) == share: of_share.append(line)
        else: others.append(line)
    small = len(of_share) == 1 and re.search(r'^ldrb? +w|^ldrb?\s+w|\),\s*%e|movzb', of_share[0])
    for l in of_share: print(f'  {call}: OF THE SHARE {l}')
    for l in others: print(f'  {call}: beside it    {l}')
    if not small: print(f'  {call}: {len(of_share)} loads of the share, or a larger one: READ IT'); bad = 1
fills, seeds = named('key_shares.fill_bytes'), named('vb_mac_new_pq_identity_seed')
if not fills or len(seeds) != 2 or any('fill_bytes' not in b for _, b in seeds): print('  newPqIdentitySeed: not as it was: READ IT'); bad = 1
for _, f in fills:
    calls = set(re.findall(r'(getentropy|memset|bzero|__blood_trap[a-z_]*|blood\$[^\s$]+)', f)) - {'__blood_trap_bounds_check'}
    calls = {c for c in calls if 'fill_bytes' not in c}
    got = [l for _, base, _, l in loads(f) if base not in frame]
    print(f'  newPqIdentitySeed: fill_bytes calls {sorted(calls)}, loads {got}')
    if not calls <= {'getentropy', 'memset', 'bzero', '__blood_trap_bounds', '__blood_trap_overflow'} or len(got) > 2: print('  newPqIdentitySeed: READ IT'); bad = 1
sys.exit(bad)
