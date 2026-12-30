"""The stored certificates (.bproof) live outside the main tree, as one archive.

Each is about 1.4 MB and carries the same prelude, so 96 of them are 125 MB in the tree and
6 MB together under xz. The archive is the one file `verification-evidence.tar.xz` on the branch
`vulti-evidence`, which shares no history with main. Its SHA-256 is in evidence.sha256 here, and
the SHA-256 of every certificate inside it is in inputs.json, as before.

    python3 -B verification/evidence.py fetch    put the certificates where the scripts read them
    python3 -B verification/evidence.py verify   fail unless every certificate is here and is the named one
    python3 -B verification/evidence.py pack     make the archive anew, after a regeneration

fetch takes the archive from EVIDENCE_ARCHIVE (a file) or from the branch of the remote
EVIDENCE_REMOTE (default origin). It refuses an archive with another SHA-256 than evidence.sha256,
and any member that inputs.json does not name with that very content. The certificates are written
beside their logs under verification/cic, where Git ignores them.

pack writes target/verification-evidence.tar.xz from the certificates in the tree and records its
SHA-256 in evidence.sha256. The tar inside is the same on every machine; the xz bytes can differ
with the version of liblzma, which does not matter: what counts is the one archive that is published. Putting the file on the branch is a
step for a person or the gate: the text it prints says how. No history is rewritten.
"""
from pathlib import Path
import hashlib, io, json, lzma, os, subprocess, sys, tarfile

here = Path(__file__).resolve().parent
top = here.parent
NAME = 'verification-evidence.tar.xz'
BRANCH = 'vulti-evidence'
pin = here / 'evidence.sha256'


def named():
    manifest = json.loads((here / 'inputs.json').read_text())
    return {p: h for p, h in manifest.items() if p.endswith('.bproof')}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def pack():
    want = named()
    buffer = io.BytesIO()
    with tarfile.open(fileobj=buffer, mode='w', format=tarfile.PAX_FORMAT) as tar:
        for path in sorted(want):
            data = (top / path).read_bytes()
            if sha(data) != want[path]:
                sys.exit(f'{path} is not the certificate inputs.json names: run pin-inputs.py after a regeneration')
            info = tarfile.TarInfo(path)
            info.size, info.mode, info.mtime = len(data), 0o644, 0
            tar.addfile(info, io.BytesIO(data))
    packed = lzma.compress(buffer.getvalue(), format=lzma.FORMAT_XZ, preset=9 | lzma.PRESET_EXTREME)
    out = top / 'target' / NAME
    out.parent.mkdir(exist_ok=True)
    out.write_bytes(packed)
    pin.write_text(f'{sha(packed)}  {NAME}\n')
    print(f'{len(want)} certificates, {len(buffer.getvalue()):,} bytes, packed to {len(packed):,}: {out}')
    print(f'SHA-256 {sha(packed)} written to {pin.relative_to(top)}')
    print(f'To publish: commit that file alone on the branch {BRANCH} (one commit for each archive), push it,')
    print('then commit evidence.sha256 and inputs.json on main through the gate.')


def fetch():
    want_archive = pin.read_text().split()[0]
    given = os.environ.get('EVIDENCE_ARCHIVE')
    if given:
        packed = Path(given).read_bytes()
    else:
        remote = os.environ.get('EVIDENCE_REMOTE', 'origin')
        subprocess.run(['git', '-C', str(top), 'fetch', '--quiet', remote, BRANCH], check=True)
        packed = subprocess.run(['git', '-C', str(top), 'show', f'FETCH_HEAD:{NAME}'], check=True, capture_output=True).stdout
    if sha(packed) != want_archive:
        sys.exit(f'The archive has SHA-256 {sha(packed)}; evidence.sha256 names {want_archive}. Nothing was written.')
    want = named()
    files = {}
    with tarfile.open(fileobj=io.BytesIO(lzma.decompress(packed))) as tar:
        for member in tar:
            if not member.isfile() or member.name not in want:
                sys.exit(f'The archive holds {member.name}, which inputs.json does not name. Nothing was written.')
            data = tar.extractfile(member).read()
            if sha(data) != want[member.name]:
                sys.exit(f'{member.name} in the archive is not the certificate inputs.json names. Nothing was written.')
            files[member.name] = data
    if set(files) != set(want):
        sys.exit(f'The archive lacks {sorted(set(want) - set(files))[:3]}. Nothing was written.')
    for path, data in files.items():
        (top / path).write_bytes(data)
    print(f'{len(files)} certificates written under verification/cic, each as inputs.json names it.')


def verify():
    """Every certificate inputs.json names is in the tree, and is that certificate."""
    for path, digest in sorted(named().items()):
        file = top / path
        if not file.is_file():
            sys.exit(f'{path} is not here. Run: python3 -B verification/evidence.py fetch')
        if sha(file.read_bytes()) != digest:
            sys.exit(f'{path} is not the certificate inputs.json names')
    print(f'{len(named())} certificates present, each as inputs.json names it.')


if __name__ == '__main__':
    if sys.argv[1:] == ['verify']:
        verify()
    elif sys.argv[1:] == ['pack']:
        pack()
    elif sys.argv[1:] == ['fetch']:
        fetch()
    else:
        sys.exit('Usage: evidence.py fetch | verify | pack')
