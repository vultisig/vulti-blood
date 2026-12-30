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
ALLOWED = '''    // Before anything asks which of the two was opened.
    if app.device.Disk.read(app.places.UNOPENED).is_some() { app.device.Disk.remove(app.places.UNOPENED) }
'''
ops = [
    ('stored', 'Stored.set_main', 'return'),
    ('stored', 'Stored.is_main', 'return false'),
    ('beside', 'is_main', 'return false'),
    ('refresh', 'after_unlock', 'return false'),
    ('keychange', 'Stored.new_keys', 'app.call.end(share); return'),
    ('keychange', 'Stored.repin_decoy', 'return'),
    ('session', 'Open.mirrored', 'return .None'),
]
lines = ['namespace vproof', 'fn protected_step(decoy: bool, op: u8, slot: u64, prior: u64, proposed: u64) -> u64 {']
guards = []
for i, (module, name, stop) in enumerate(ops):
    src = (root / 'blood/ui_app/core' / (module+'.blood')).read_text()
    # One statement may stand before the guard, word for word, in Stored.set_main alone (ruled
    # 30 December, since 484cc674): it removes the home's marker `unopened`. It reads nothing of
    # `s`, so it does the same whichever vault was opened; left to a real session only, the file
    # still being there would say that the decoy was opened. Anything else before a guard is refused.
    if name == 'Stored.set_main':
        start = src.index('pub fn Stored.set_main(')
        head = src[start:src.index('\n}', start)].split('\n', 1)[1]
        if not head.startswith(ALLOWED) or src.count(ALLOWED) != 1:
            sys.exit("Stored.set_main: the removal of `unopened` must stand first, before the decoy guard, word for word")
        src = src.replace(ALLOWED, '', 1)
    guard, = re.findall(r'^(?:pub )?fn '+re.escape(name)+r'\([^\n]+ \{\n    if (.+?) \{ '+re.escape(stop)+r' \}$', src, re.M)
    guard = re.sub(r'\b(?:o\.stored|s|v)\.decoy_slot\b','slot',guard)
    guard = re.sub(r'\b(?:o\.stored|s|v)\.decoy\b','decoy',guard)
    guards.append(guard)
# Group identical guards only after validating every entry point.
if len(set(guards[:5])) != 1 or len(set(guards[5:])) != 1:
    raise ValueError('guard groups diverged')
lines.append(f'    if op < 5 {{ if {guards[0]} {{ return prior }}; return proposed }}')
lines.append(f'    if op < 7 {{ if {guards[5]} {{ return prior }}; return proposed }}')
lines += ['    prior', '}']
(dst / 'body.blood').write_text('\n'.join(lines)+'\n')
