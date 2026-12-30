"""Compare actual portable libcrux ML-KEM lanes, Blood functions and specification."""
import hashlib, os, shutil, subprocess, tempfile, tomllib
from pathlib import Path

root=Path(os.environ.get("VULTI_ROOT",Path(__file__).resolve().parents[2]))
cargo=Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))
lib='libcrux-ml-kem'
harness=root/'harness/mlkem'
lock=tomllib.loads((harness/'Cargo.lock').read_text())
dep,=[p for p in lock['package'] if p['name']==lib]
version=dep['version']
if version!='0.0.12' or tomllib.loads((harness/'Cargo.toml').read_text())['dependencies'][lib]['version']!='='+version:
    raise ValueError('Changed libcrux pin')
archive=next(p for p in (cargo/'registry/cache').glob(f'*/{lib}-{version}.crate')
             if hashlib.sha256(p.read_bytes()).hexdigest()==dep['checksum'])
widths=[1,4,5,10,11]
with tempfile.TemporaryDirectory() as tmp:
    w=Path(tmp)
    subprocess.run(['tar','-xf',archive,'-C',w],check=True)
    crate=w/f'{lib}-{version}'
    # Only append a public test bridge. Cargo builds the original private operations.
    with (crate/'src/lib.rs').open('a') as f:
        f.write("""
/// Check sixteen independent scalar lanes through the portable operations.
pub fn check_coefficients<const W:i32>(a:&[i16;16], inverse:bool) -> [i16;16] {
    use vector::{portable::PortableVector as V, Operations};
    let x = V::from_i16_array(a);
    V::to_i16_array(match (inverse,W) {
        (false,1) => V::compress_1(x),
        (false,_) => V::compress::<W>(x),
        (true,1) => V::decompress_1(x),
        (true,_) => V::decompress_ciphertext_coefficient::<W>(x),
    })
}
""")
    shutil.copyfile(harness/'Cargo.lock',w/'Cargo.lock')
    (w/'Cargo.toml').write_text((harness/'Cargo.toml').read_text()+
        '\n[patch.crates-io]\n'+lib+' = { path = "'+crate.name+'" }\n')
    (w/'src').mkdir()
    (w/'src/main.rs').write_text("""
use std::io::{Write, stdout};
fn emit<const W:i32>() {
    let mut out=stdout().lock();
    for inverse in [false,true] {
        let count:usize=if inverse {1<<W} else {3329};
        for base in (0..count).step_by(16) {
            let a=std::array::from_fn(|i| ((base+i)%count) as i16);
            let b=libcrux_ml_kem::check_coefficients::<W>(&a,inverse);
            for x in &b[..(count-base).min(16)] {out.write_all(&x.to_le_bytes()).unwrap();}
        }
    }
}
fn main() {
""" + ''.join(f'emit::<{width}>();' for width in widths)+'}\n')
    binary=shutil.which('cargo') or cargo/'bin/cargo'
    raw=subprocess.check_output([binary,'run','--offline','--quiet'],cwd=w)
    print(lib,version,'portable outputs sha256='+hashlib.sha256(raw).hexdigest(),flush=True)
    package=w/'mlkem'
    shutil.copytree(root/'blood/mlkem',package)
    (package/'workspace.blood').write_text('Workspace { members: ["."] }\n')
    n=0
    with (package/'reference_tests.blood').open('w') as f:
        f.write('namespace mlkem\ntest "pinned portable libcrux coefficients" {\n')
        for width in widths:
            for fn,count in [('compress',3329),('decompress',1<<width)]:
                data=raw[2*n:2*(n+count)]
                if len(data)!=count*2: raise ValueError('Short output')
                n+=count
                for i in range(count):
                    want=(((i<<width)+1664)//3329)%(1<<width) if fn=='compress' else (3329*i+(1<<(width-1)))>>width
                    if want!=int.from_bytes(data[2*i:2*i+2],'little'):
                        raise ValueError((fn,width,i,want,'libcrux mismatch'))
                literal=''.join(f'\\x{b:02x}' for b in data)
                name=fn+str(width)
                f.write(f'    let {name}: [u8] = b"{literal}"\n')
                f.write(f'    for i in 0..{count}u64 {{ assert {fn}(i, {width}) == {name}[2*i].to_u64() + 256 * {name}[2*i+1].to_u64() }}\n')
        f.write('}\n')
    if len(raw)!=2*n: raise ValueError('Trailing output')
    run=subprocess.run(['blood','test','-k','pinned portable libcrux coefficients','--release','--engine','native'],
        cwd=package,env=dict(os.environ,BLOOD_NO_VERDICT_CACHE='1'),text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    print(run.stdout[:1200])
    run.check_returncode()
    if 'executed=1 passed=1 failed=0' not in run.stdout: raise ValueError('Test not run')
    print('Agreement on',n,'scalar inputs across widths',widths)
