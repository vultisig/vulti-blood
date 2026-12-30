"""Stage the word and bit expressions, plus a per-ID membership model."""
from pathlib import Path
import sys, shutil, os, subprocess, re, hashlib
root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
revision = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
manifest = (root/'harness/shares/Cargo.toml').read_text()
if not re.search(r'^vulti-core = .*rev = "'+revision+'"', manifest, re.M):
    raise ValueError('shares reference revision changed')
rust = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
path = 'crates/vulti-core/src/group.rs'
original = subprocess.check_output(['git','-C',rust,'show',revision+':'+path]).decode()
reference = """pub(crate) fn check_ids(ids: &[DeviceId]) -> Result<()> {
    for (i, a) in ids.iter().enumerate() {
        if *a == 0 || ids[i + 1..].contains(a) {
            return Err(Error::BadDeviceId);
        }
    }
    Ok(())
}"""
if original.count(reference)!=1 or 'pub type DeviceId = u8;' not in original:
    raise ValueError('Rust check_ids changed')
print(revision, path, 'check_ids', hashlib.sha256(reference.encode()).hexdigest())
dst = out / 'apps/vproof'
(dst/'specs').mkdir(parents=True)
(dst/'proofs').mkdir()
shutil.copyfile(here.parent/'time/package.blood', dst/'package.blood')
for name in ['specs/ids_spec.blood','proofs/ids.proof']:
    shutil.copyfile(here/Path(name).name, dst/name)
paths = ['shares/error', 'sync/v_shares_error'] + [
    p+'/shares_error' for p in ['cosign','emergency','pairing','seal3','unlock','vault','vault3']]
expected = """pub fn check_ids(ids: [u8]) fails { Error } {
    // A bit for each id seen; zero counts as seen.
    let seen: [u64; 4] = [1, 0, 0, 0]
    for id in ids {
        let at = (id >> 6).to_u64()
        let bit = 1u64 << (id & 63).to_u64()
        if seen[at] & bit != 0 { fail .BadDeviceId }
        seen[at] = seen[at] | bit
    }
}"""
for path in paths:
    src=(root/'blood'/(path+'.blood')).read_text()
    if src.count(expected)!=1: raise ValueError(path+' changed')
word=expected.split('let at = ')[1].splitlines()[0]
bit=expected.split('let bit = ')[1].splitlines()[0]
offset=bit.split(' << ')[1]
(dst/'body.blood').write_text(f'''namespace vproof
fn word(id: u8) -> u64 {{ {word} }}
fn offset(id: u8) -> u64 {{ {offset} }}
fn mask(id: u8) -> u64 {{ {bit} }}
fn present(seen: bool, matches: bool) -> bool {{
    if matches {{ return true }}
    seen
}}
fn admit(seen: bool, matches: bool) -> bool {{
    if matches {{ return !seen }}
    true
}}
''')
