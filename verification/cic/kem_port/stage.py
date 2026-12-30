"""Stage scalar wire operations from Blood and the pinned portable Rust implementation."""
from pathlib import Path
from hashlib import sha256
import os, re, shutil, sys, tarfile, tomllib

root,out = map(Path,sys.argv[1:])
here = Path(__file__).resolve().parent
lib = 'libcrux-ml-kem'
harness = root/'harness/mlkem'
dep, = (d for d in tomllib.loads((harness/'Cargo.lock').read_text())['package'] if d['name']==lib)
version = dep['version']
manifest = tomllib.loads((harness/'Cargo.toml').read_text())['dependencies'][lib]
if version!='0.0.12' or manifest['version']!='='+version or manifest['features']!=['mlkem768']:
    raise ValueError('review ML-KEM pin')
cargo = Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))
archive = next(p for p in (cargo/'registry/cache').glob(f'*/{lib}-{version}.crate')
               if sha256(p.read_bytes()).hexdigest()==dep['checksum'])
with tarfile.open(archive) as f:
    def read(name,digest):
        data = f.extractfile(f'{lib}-{version}/src/{name}.rs').read()
        if sha256(data).hexdigest()!=digest: raise ValueError(name)
        return data.decode()
    arithmetic = read('vector/portable/arithmetic','84fc7d81bc57de0ff8279c46689e91bad15b904ac02f887ff0a079c10125dd3d')
    wire = read('vector/portable/serialize','18a9ace96f9beb5aa3418c47a996459c5992c935284a369dce59ac1452d195a2')
    traits = read('vector/traits','68a817358e8db13b51bbac038a2b05ce27c430b7534952016c616da1ee7d4264')
    read('ind_cca','08c9bf9cc703e03a42959a31677e368a48a304c8aaf86ce734c379c562d5096e')
q = int(re.search(r'pub const FIELD_MODULUS: i16 = (\d+);',traits)[1])

def function(text,name):
    start = text.index('fn '+name+'(')
    return text[start:text.index('\n}',start)+2]

pins = {
    'canon': '79df7caf2ad7d761b4b426ae781e0fd54debabee3a68a404b1c98c46d72b49bf',
    'check_ek': 'e9b8ab52230cd544ff84e8b6d0bccaa87f38d24cc9fbdcd406f85c4e57c696b2',
    'encode_poly': '9016b952466b7a466af6331a3331f0d0b52ec0ed6764c0e2bc5b69eb2052fb17',
    'decode_poly': '5daff18913d55e7dbab1c68daebaf28e55b29cdf3d1316d0a8319cbe2602cce2',
}
for prefix in ['vault/mlkem_', 'vault3/mlkem_', 'sync/v_mlkem_', 'pairing/mlkem_', 'seal3/mlkem_', 'mlkem/']:
    for name,digest in pins.items():
        file = 'field.blood' if name=='canon' else 'mlkem.blood' if name=='check_ek' else 'poly.blood'
        src = (root/'blood'/(prefix+file)).read_text()
        if sha256(function(src,name).encode()).hexdigest()!=digest:
            raise ValueError('review '+prefix+name)
    params = (root/'blood'/(prefix+'params.blood')).read_text()
    for decl in ('DV: u64 = 4', 'K: u64 = 3', f'Q: i32 = {q}'):
        if 'pub const '+decl+'\n' not in params: raise ValueError(prefix+decl)

# Read the literal operations from the two sources. Each projection takes
# one block, replacing only loads and stores with parameters and results.
text = (root/'blood/mlkem/mlkem.blood').read_text()
poly = (root/'blood/mlkem/poly.blood').read_text()
fragment = text[text.index('        let b0:'):text.index('        if c0 >=')]
for i,x in enumerate(['i','i + 1','i + 2']):
    fragment = fragment.replace('ek['+x+']','x'+str(i))
guard = next(l.strip() for l in text.splitlines() if 'if c0 >=' in l)
pack = re.search(r'dst\[i\] = (\(v\[2 \* i\].*?to_u8\(\))',poly)[1]
pack = pack.replace('v[2 * i]', 'lo').replace('v[2 * i + 1]', 'hi')
lo,hi = re.findall(r'decompress\(\((src\[i\] [^)]*)\).to_u64\(\), 4\)',poly)
lo,hi = lo.replace('src[i]','x'),hi.replace('src[i]','x')

def rust(name,var):
    fn = function(wire,name)
    expr = re.search(r'let '+var+' = (.*);',fn)[1]
    # Results always fit i16. For Rust's nibble pack the caller provides
    # inputs <= 15 so both as_u8 casts are identity.
    return (expr.replace('.as_i16()','').replace('.as_u8()','')
            .replace('0x0F','15').replace('0xFF','255'))
r0 = rust('deserialize_12_int','r0')
r1 = rust('deserialize_12_int','r1')
four = rust('serialize_4_int','result0').replace('v[0]','lo').replace('v[1]','hi')
low = rust('deserialize_4_int','v0').replace('bytes[0]','x')
high = rust('deserialize_4_int','v1').replace('bytes[0]','x')
args = 'x0: u8, x1: u8, x2: u8'
refs = f'''let byte0 = x0.to_u64()
    let byte1 = x1.to_u64()
    let byte2 = x2.to_u64()
    let r0 = {r0}
    let r1 = {r1}'''
dst = out/'apps/vproof'
(dst/'specs').mkdir(parents=True)
(dst/'proofs').mkdir()
shutil.copyfile(here/'package.blood',dst/'package.blood')
shutil.copyfile(here/'unpack.proof',dst/'proofs/unpack.proof')
(dst/'body.blood').write_text(f'''namespace vproof
fn unpack({args}) -> (u64,u64) {{
{fragment}
    (c0,c1)
}}
fn valid({args}) -> bool {{
    let (c0,c1) = unpack(x0,x1,x2)
    let ok = true
    {guard}
    ok
}}
fn pack4(lo: u16, hi: u16) -> u8 {{ {pack} }}
fn unpack4(x: u8) -> (u8,u8) {{ ({lo}, {hi}) }}
''')
(dst/'specs/kem_spec.blood').write_text(f'''namespace vproof
priv fn same({args}, ret: (u64,u64)) -> bool {{
    {refs}
    ret.0 == r0 && ret.1 == r1
}}
@derive(Copy)
@verify.Contract(target: unpack, post: same, total: true)
priv struct MatchSpec {{}}
priv fn accepted({args}, ret: bool) -> bool {{
    {refs}
    ret == (r0 < {q} && r1 < {q})
}}
@derive(Copy)
@verify.Contract(target: valid, post: accepted, total: true)
priv struct ValidSpec {{}}
priv fn nibbles(lo: u16, hi: u16) -> bool {{ lo < 16 && hi < 16 }}
priv fn packed(lo: u16, hi: u16, ret: u8) -> bool {{ ret.to_u16() == ({four}) }}
@derive(Copy)
@verify.Contract(target: pack4, pre: nibbles, post: packed, total: true)
priv struct PackSpec {{}}
priv fn decoded(x: u8, ret: (u8,u8)) -> bool {{ ret.0 == {low} && ret.1 == {high} }}
@derive(Copy)
@verify.Contract(target: unpack4, post: decoded, total: true)
priv struct DecodeSpec {{}}
''')

# Compare the signed representative just before Blood's final u64 conversion.
field = (root/'blood/mlkem/field.blood').read_text()
signed = function(field,'canon')
widen,add = signed.splitlines()[1:3]
port = add.strip().removesuffix('.to_u64()').replace('Q',str(q))
rust = function(arithmetic,'to_unsigned_representative')
shift = int(re.search(r'let t = shift_right::<(\d+)>\(a\);',rust)[1])
if 'let fm = bitwise_and_with_constant(t, FIELD_MODULUS);' not in rust or 'add(a, &fm)' not in rust:
    raise ValueError('review portable representative')
with (dst/'body.blood').open('a') as stream:
    stream.write(f"""
@overflow(wrap)
fn representative_delta(a: i16) -> i32 {{
{widen}
    let port = {port}
    let rust: i16 = a + ((a >> {shift}) & {q})
    port - rust.to_i32()
}}
""")
with (dst/'specs/kem_spec.blood').open('a') as stream:
    stream.write("""
priv fn either_sign(a: i16) -> bool { a >= 0 || a < 0 }
priv fn equal(a: i16, ret: i32) -> bool { ret == 0 }
@derive(Copy)
@verify.Contract(target: representative_delta, pre: either_sign, post: equal, total: true)
priv struct CanonSpec {}
""")
