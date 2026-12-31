"""Extract the first branch of each guarded operation, before any other statement."""
from pathlib import Path
import re, shutil, sys
root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
dst = out / 'apps/vproof'
(dst / 'specs').mkdir(parents=True)
(dst / 'proofs').mkdir()
for name in ['specs/isolation_spec.blood','proofs/isolation.proof']:
    shutil.copyfile(here / Path(name).name, dst / name)
shutil.copyfile(here.parent / 'time/package.blood', dst / 'package.blood')
ALLOWED = "    if app.device.Disk.read(app.places.UNOPENED).is_some() { app.device.Disk.remove(app.places.UNOPENED) }\n"
ops = [
    ('stored', 'Stored.set_main', 'return'),
    ('stored', 'Stored.is_main', 'return false'),
    ('beside', 'is_main', 'return false'),
    ('refresh', 'after_unlock', 'return false'),
    ('keychange', 'Stored.new_keys_boxed', 'app.call.end(share); return'),
    ('keychange', 'Stored.repin_decoy', 'return'),
    ('session', 'Open.mirrored', 'return .None'),
    ('alone_key', 'Stored.share_box', 'return'),
    ('alone_key', 'Stored.decoy_made_own', 'return false'),
]
FIRST = 5   # the first five return for a decoy; the rest for a decoy or a vault that has none
lines = ['namespace vproof', 'fn protected_step(decoy: bool, op: u8, slot: u64, prior: u64, proposed: u64) -> u64 {']
guards = []
# Stored.new_keys is one call of Stored.new_keys_boxed and nothing else: the guard is there.
keychange = (root / 'blood/ui_app/core/keychange.blood').read_text()
if not re.search(r'^pub fn Stored\.new_keys\([^\n]+ \{\n    s\.new_keys_boxed\(share, roster, pending, unchecked, \[\], 0\)\?\n\}$', keychange, re.M):
    sys.exit('Stored.new_keys must be the one call of Stored.new_keys_boxed, which has the guard')
for i, (module, name, stop) in enumerate(ops):
    src = (root / 'blood/ui_app/core' / (module+'.blood')).read_text()
    # One statement may stand before the guard, word for word, in Stored.set_main alone (ruled
    # 30 December, since 484cc674): it removes the home's marker `unopened`. It reads nothing of
    # `s`, so it does the same whichever vault was opened; left to a real session only, the file
    # still being there would say that the decoy was opened. Anything else before a guard is refused.
    if name == 'Stored.set_main':
        start = src.index('pub fn Stored.set_main(')
        header, rest = src[start:].split('\n', 1)
        # Comment lines may stand above it; the first statement must be this one.
        while rest.lstrip().startswith('//'): rest = rest.split('\n', 1)[1]
        if not rest.startswith(ALLOWED) or src.count(ALLOWED) != 1:
            sys.exit("Stored.set_main: the removal of `unopened` must stand first, before the decoy guard, word for word")
        src = src[:start] + header + '\n' + rest[len(ALLOWED):]
    guard, = re.findall(r'^(?:pub )?fn '+re.escape(name)+r'\([^\n]+ \{\n    if (.+?) \{ '+re.escape(stop)+r' \}$', src, re.M)
    guard = re.sub(r'\b(?:o\.stored|s|v)\.decoy_slot\b','slot',guard)
    guard = re.sub(r'\b(?:o\.stored|s|v)\.decoy\b','decoy',guard)
    guards.append(guard)
# Group identical guards only after validating every entry point.
if len(set(guards[:FIRST])) != 1 or len(set(guards[FIRST:])) != 1:
    raise ValueError('guard groups diverged')
lines.append(f'    if op < {FIRST} {{ if {guards[0]} {{ return prior }}; return proposed }}')
lines.append(f'    if op < {len(ops)} {{ if {guards[FIRST]} {{ return prior }}; return proposed }}')
lines += ['    prior', '}']
(dst / 'body.blood').write_text('\n'.join(lines)+'\n')
