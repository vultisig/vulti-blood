"""Record the present SHA-256 of every file inputs.json names, and of any new file given by its
path from the repository's root. Says which changed. Run it after a deliberate change to a script,
a README or a source that is pinned; the proofs are then checked again by cic/run.sh, not by this."""
from pathlib import Path
import hashlib, json, os, sys
here = Path(__file__).resolve().parent
top = here.parent
root = Path(os.environ.get('VULTI_ROOT', top)) / 'blood'
path = here / 'inputs.json'
manifest = json.loads(path.read_text())

# --since <commit>: a source that changed since that commit and is pinned whole by a bundle
# (cic/*/sources.sha256 and the like) gets its new hash there too. The bundle's stager still
# decides: it stops if a line it reads is gone, and then the proof is to be looked at.
if sys.argv[1:2] == ['--since']:
    import subprocess
    rev = sys.argv[2]; del sys.argv[1:3]
    names = subprocess.check_output(['git', '-C', str(top), 'diff', '--name-only', rev, '--', 'blood', 'mac', 'android', 'apple', 'ios'], text=True).split()
    pins = [f for pat in ('*.sha256', '*.json') for d in ('cic', 'reference') for f in (here/d).rglob(pat)]
    for name in names:
        new_file = top/name
        old = subprocess.run(['git', '-C', str(top), 'show', f'{rev}:{name}'], capture_output=True)
        if old.returncode or not new_file.is_file(): continue
        a, b = hashlib.sha256(old.stdout).hexdigest(), hashlib.sha256(new_file.read_bytes()).hexdigest()
        for f in pins:
            text = f.read_text()
            if a in text:
                f.write_text(text.replace(a, b)); print('bundle pin', f.relative_to(top), '<-', name)
for new in sys.argv[1:]:
    if new.startswith('-') or not (top/new).is_file():
        sys.exit(f'{new}: not a file from the repository\'s root. Usage: pin-inputs.py [--since <commit>] [new file ...]')
    manifest.setdefault(new if new.startswith('verification/') else 'checkout/' + new, '')
def file_of(p):
    if p.startswith('verification/'): return top / p
    if p.startswith('checkout/'): return root.parent / p[len('checkout/'):]
    return root / p
changed = 0
for p in sorted(manifest):
    if p.endswith('.bproof') and not file_of(p).is_file():
        sys.exit('The certificates are not here: run verification/evidence.py fetch first')
    if not file_of(p).is_file():
        print('gone', p)   # a file that was removed on purpose leaves the manifest
        del manifest[p]
        changed += 1
for p in sorted(manifest):
    h = hashlib.sha256(file_of(p).read_bytes()).hexdigest()
    if manifest[p] != h:
        print('changed' if manifest[p] else 'new', p)
        manifest[p] = h
        changed += 1
path.write_text(json.dumps(dict(sorted(manifest.items())), indent=2) + '\n')
print(changed, 'of', len(manifest), 'entries rewritten')
