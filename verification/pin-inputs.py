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
for new in sys.argv[1:]:
    manifest.setdefault(new if new.startswith('verification/') else 'checkout/' + new, '')
def file_of(p):
    if p.startswith('verification/'): return top / p
    if p.startswith('checkout/'): return root.parent / p[len('checkout/'):]
    return root / p
changed = 0
for p in sorted(manifest):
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
