"""Compile the pinned passphrase_bytes and check every Unicode scalar."""
from pathlib import Path
import os, re, shutil, subprocess

def check(r, out, export=False):
    compiler=os.environ.get('RUSTC') or shutil.which('rustc') or Path.home()/'.cargo/bin/rustc'
    start=r.index('fn passphrase_bytes(')
    snippet=r[start:r.index('\n}',start)+2]
    min_phrase=re.search(r'pub const MIN_PASSPHRASE: usize = \d+;',r)[0]
    src=out/'oracle.rs'
    src.write_text(min_phrase+"""
enum Error { BadPassphrase }
type Result<T> = std::result::Result<T, Error>;
"""+snippet+"""
fn main() {
    let mut whites = vec![];
    let mut data = Vec::new();
    let mut count = 0;
    for c in (0..=0x10ffff).filter_map(char::from_u32) {
        count += 1;
        let left = format!("{c}1234567");
        let right = format!("1234567{c}");
        let inner = format!("1234{c}567");
        assert!(passphrase_bytes(&inner).ok() == Some(inner.as_bytes()));
        let a = passphrase_bytes(&left).ok();
        let b = passphrase_bytes(&right).ok();
        let mut x=[0u8;4];
        data.push(c.encode_utf8(&mut x).len() as u8);
        data.extend_from_slice(&x);
        data.extend([a.is_some() as u8,b.is_some() as u8,passphrase_bytes(&inner).is_ok() as u8]);
        if c.is_whitespace() {
            assert!(a.is_none() && b.is_none());
            whites.push(c as u32);
        } else {
            assert!(a == Some(left.as_bytes()) && b == Some(right.as_bytes()));
        }
    }
    if let Some(path)=std::env::args().nth(1) { std::fs::write(path,data).unwrap(); }
    assert_eq!(count, 1112064);
    for c in whites { println!("{c}"); }
}
""")
    program=out/'oracle'
    subprocess.run([compiler,'-O',src,'-o',program],check=True)
    actual=list(map(int,subprocess.check_output([program,out/'threshold.bin'] if export else [program]).split()))
    expected=[*range(9,14),32,133,160,5760,*range(8192,8203),8232,8233,8239,8287,12288]
    if actual!=expected: raise ValueError('Unicode whitespace table changed')
    print(subprocess.check_output([compiler,'--version'],text=True).strip())
    print('Rust passphrase_bytes verified for 1112064 scalars in each of three positions')
    print('Whitespace:',*actual)
