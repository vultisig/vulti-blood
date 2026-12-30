"""Audit the upstream validation and wire code, then stage the two index contracts."""
from pathlib import Path
from hashlib import sha256
import sys, shutil, os, tarfile, subprocess, tempfile

root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
# The sibling stager validates the ML-KEM harness/lock and archive checksums,
# all six copies of check_ek and the portable vector scalar routines.
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([sys.executable,'-B',here.parent/'kem_port/stage.py',root,tmp],check=True)

cargo=Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))
digest='2ed5284aca0564023fd37205b1becb103bfcd37ef6f6a220192d1b075a8e19b3'
lib='libcrux-ml-kem-0.0.12'
archive=next(p for p in (cargo/'registry/cache').glob(f'*/{lib}.crate') if sha256(p.read_bytes()).hexdigest()==digest)
with tarfile.open(archive) as f:
    def require(module,*pieces):
        text=f.extractfile(f'{lib}/src/{module}.rs').read().decode()
        offset=0
        for part in pieces:
            offset=text.index(part,offset)+len(part)
    require('ind_cca','fn validate_public_key<','deserialize_ring_elements_reduced_out::<K, Vector>',
            'serialize_public_key::<K, PUBLIC_KEY_SIZE, Vector>', '&public_key[ranked_bytes_per_ring_element(K)..]',
            '*public_key == public_key_serialized')
    require('serialize','fn deserialize_to_reduced_ring_element<','serialized.chunks_exact(24)',
            'Vector::deserialize_12(bytes)','Vector::cond_subtract_3329(coefficient)',
            'fn deserialize_ring_elements_reduced_out<','fn deserialize_ring_elements_reduced<',
            '.chunks_exact(BYTES_PER_RING_ELEMENT)','deserialize_to_reduced_ring_element(ring_element)')
    require('vector/portable/arithmetic','fn cond_subtract_3329(', 'if vec.elements[i].declassify() >= 3329 {',
            'vec.elements[i] -= 3329')
    require('ind_cpa','fn serialize_public_key_mut<','serialize_vector::<K, Vector>',
            'serialized[ranked_bytes_per_ring_element(K)..].copy_from_slice(seed_for_a)',
            'serialize_uncompressed_ring_element(&re)')
    require('vector/portable/serialize','fn serialize_12_int(', 'let r0 = (v[0] & 0xFF).as_u8();',
            'let r1 = ((v[0] >> 8) | ((v[1] & 0x0F) << 4)).as_u8();','let r2 = ((v[1] >> 4) & 0xFF).as_u8();',
            'fn deserialize_12_int(', 'let r0 = (byte1 & 0x0F) << 8 | (byte0 & 0xFF);',
            'let r1 = (byte2 << 4) | ((byte1 >> 4) & 0x0F);')

params=['pub const K: u64 = 3','pub const POLY_LEN: u64 = 384','pub const EK_LEN: u64 = K * POLY_LEN + 32']
for prefix in ['vault/mlkem_', 'vault3/mlkem_', 'sync/v_mlkem_', 'pairing/mlkem_', 'seal3/mlkem_', 'mlkem/']:
    lines=(root/'blood'/(prefix+'params.blood')).read_text().splitlines()
    if not all(p in lines for p in params): raise ValueError(prefix)
src=(root/'blood/mlkem/mlkem.blood').read_text()
gate=src[src.index('    if ek.len() != EK_LEN'):src.index('    let ok: bool = true')]
loads=src[src.index('        let b0:'):src.index('        let c0:')]
advance=next(l.strip() for l in src.splitlines() if 'i = i + 3' in l)
dst=out/'apps/vproof'
(dst/'proofs').mkdir(parents=True)
(dst/'specs').mkdir()
shutil.copyfile(here/'package.blood',dst/'package.blood')
(dst/'body.blood').write_text('namespace vproof\n'+'\n'.join(params)+f'''
fn length(ek: [u8]) -> bool {{
{gate}
    true
}}
@derive(Copy) struct Block {{ b0: u64, b1: u64, b2: u64, next: u64 }}
fn position(ek: [u8], k: u64) -> Block {{
    let i: u64 = 3 * k
{loads}
    {advance}
    Block {{ b0,b1,b2,next: i }}
}}
''')
(dst/'specs/key_spec.blood').write_text("""namespace vproof
priv fn admitted(ek: [u8], ret: bool) -> bool { ret == (ek.len() == 1184) }
@derive(Copy)
@verify.Contract(target: length, post: admitted, total: true)
priv struct LengthSpec {}
priv fn in_prefix(ek: [u8], k: u64) -> bool { ek.len() == 1184 && k < 384 }
priv fn step(ek: [u8], k: u64, ret: Block) -> bool {
    ret.b0 == ek[3*k].to_u64() && ret.b1 == ek[3*k+1].to_u64() && ret.b2 == ek[3*k+2].to_u64()
        && ret.next == 3*(k+1) && ret.next <= 1152
}
@derive(Copy)
@verify.Contract(target: position, pre: in_prefix, post: step, total: true)
priv struct PositionSpec {}
""")
shutil.copyfile(here/'key.proof',dst/'proofs/key.proof')
bridge=(here.parent/'kem_port/unpack.proof').read_text()
(dst/'proofs/bridge.proof').write_text(bridge[bridge.index('lemma vproof.swap4'):bridge.index('goal vproof.unpack.returns')])
proof=dst/'proofs/second.proof'
subprocess.run([sys.executable,'-B',here/'generate.py',proof],check=True)
if proof.read_bytes()!=(here/'generated.proof').read_bytes(): raise ValueError('review generated statements')
