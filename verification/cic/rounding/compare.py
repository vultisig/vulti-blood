"""Pin and call the four original private Rust operations, then compare both limbs."""
import hashlib, os, shutil, subprocess, tempfile, tomllib
from pathlib import Path

root=Path(os.environ.get('VULTI_ROOT',Path(__file__).resolve().parents[3]))
cargo=Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))
lib='libcrux-ml-dsa'
harness=root/'harness-mldsa'
dep,=[p for p in tomllib.loads((harness/'Cargo.lock').read_text())['package'] if p['name']==lib]
if dep['version']!='0.0.12' or tomllib.loads((harness/'Cargo.toml').read_text())['dependencies'][lib]['version']!='=0.0.12':
    raise ValueError('Wrong ML-DSA reference')
archive=next(p for p in (cargo/'registry/cache').glob('*/libcrux-ml-dsa-0.0.12.crate')
             if hashlib.sha256(p.read_bytes()).hexdigest()==dep['checksum'])
with tempfile.TemporaryDirectory() as tmp:
    w=Path(tmp)
    subprocess.run(['tar','-xf',archive,'-C',w],check=True)
    crate=w/'libcrux-ml-dsa-0.0.12'
    src=crate/'src/simd/portable/arithmetic.rs'
    print('arithmetic.rs',hashlib.sha256(src.read_bytes()).hexdigest(),flush=True)
    with src.open('a') as f:
        f.write("""
pub fn hint(low:i32, high:i32) -> u8 {
    compute_one_hint(low,high,GAMMA2_V261_888) as u8
}
/// Test bridge with returned limbs reordered to the Blood convention.
pub fn original(a:i32) -> [i32;6] {
    let (l1,h1) = power2round_element(a);
    let (l2,h2) = decompose_element(GAMMA2_V261_888,a);
    [h1,l1,h2,l2,use_one_hint(GAMMA2_V261_888,a,0),use_one_hint(GAMMA2_V261_888,a,1)]
}
""")
    for mod,path in [('simd/portable.rs','arithmetic'),('lib.rs','simd::portable')]:
        with (crate/'src'/mod).open('a') as f:
            f.write('\n#[doc(hidden)] pub use '+path+'::{original,hint};\n')
    shutil.copyfile(harness/'Cargo.lock',w/'Cargo.lock')
    (w/'Cargo.toml').write_text((harness/'Cargo.toml').read_text()+
        '\n[patch.crates-io]\n'+lib+' = { path = "'+crate.name+'" }\n')
    (w/'src').mkdir()
    (w/'src/main.rs').write_text("""
use std::io::{BufWriter,Write,stdout};
fn main() {
    let mut out=BufWriter::new(stdout().lock());
    for a in 0..8380417 {
        for x in libcrux_ml_dsa::original(a) {out.write_all(&x.to_le_bytes()).unwrap();}
    }
    for low in (-523776..=523776).chain([-2147221759,2147221759]) {
        for high in 0..16 { out.write_all(&[libcrux_ml_dsa::hint(low,high)]).unwrap(); }
    }
}
""")
    package=w/'mldsa'
    shutil.copytree(root/'blood/mldsa',package)
    out=package/'limbs.bin'
    with out.open('wb') as f:
        subprocess.run([shutil.which('cargo') or cargo/'bin/cargo','run','--offline','--quiet','--release'],cwd=w,stdout=f,check=True)
    if out.stat().st_size!=24*8380417+16*1047555: raise ValueError('Missing limbs')
    print('Rust limbs',hashlib.sha256(out.read_bytes()).hexdigest(),flush=True)
    (package/'workspace.blood').write_text('Workspace { members: ["."] }\n')
    (package/'oracle_tests.blood').write_text(f'''namespace mldsa
test "portable libcrux rounding" {{
    provide {{ std.sys.Host }} {{
        let raw = std.sys.Fs.read("{out}")?
        let bad: u64 = 0
        for a in 0..8380417i32 {{
            let i = a.to_u64() * 24
            let (h,l) = power2round(a)
            let (hi,lo) = decompose(a)
            if h != std.bytes.load_u32_le(raw, i).to_i32() || l != std.bytes.load_u32_le(raw, i+4).to_i32() ||
               hi != std.bytes.load_u32_le(raw, i+8).to_i32() || lo != std.bytes.load_u32_le(raw, i+12).to_i32() ||
               use_hint(a,0) != std.bytes.load_u32_le(raw, i+16).to_i32() ||
               use_hint(a,1) != std.bytes.load_u32_le(raw, i+20).to_i32() {{ bad += 1 }}
        }}
        let index: u64 = 24 * 8380417
        for j in 0..1047555i32 {{
            let low = if j == 1047553 {{ -2147221759i32 }} else if j == 1047554 {{ 2147221759i32 }} else {{ j - 523776 }}
            for high in 0..16i32 {{
                if make_hint(low,high) != raw[index].to_i32() {{ bad += 1 }}
                index += 1
            }}
        }}
        assert index == raw.len()
        assert bad == 0
    }}
}}
''')
    proc=subprocess.run(['blood','test','-k','portable libcrux rounding','--release','--engine','native'],
        cwd=package,env=dict(os.environ,BLOOD_NO_VERDICT_CACHE='1'),text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    print(proc.stdout[:1500])
    proc.check_returncode()
    if 'executed=1 passed=1 failed=0' not in proc.stdout: raise ValueError('Test not run')
    print('Both output limbs agree for power2round and decompose on 8380417 residues each')
    print('UseHint agrees on 16760834 input and hint pairs')
    print('MakeHint agrees on 16760880 low and high pairs')
