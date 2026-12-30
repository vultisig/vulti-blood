"""Offline RustCrypto vs native SIMD HChaCha20 and AEAD interoperability."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
root = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else here.parents[2]
cargo = shutil.which("cargo") or str(Path.home() / ".cargo/bin/cargo")
with tempfile.TemporaryDirectory() as folder:
    work = Path(folder)
    subprocess.run([sys.executable, here / "stage.py", root, work], check=True)
    harness = root / "harness-xchacha"
    for name in ("Cargo.toml", "Cargo.lock"):
        shutil.copyfile(harness / name, work / name)
    src = (harness / "src/lib.rs").read_text().split("pub mod rust {", 1)[1]
    src = src[src.index("    pub fn hchacha20("):src.index("    /// The plaintext")]
    (work / "src").mkdir()
    (work / "src/main.rs").write_text("""
use chacha20poly1305::aead::{AeadInPlace, KeyInit};
use chacha20poly1305::{XChaCha20Poly1305, XNonce};
use std::io::Write;
""" + src + """
fn main() {
    let lengths = [0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 255, 256];
    let mut out = Vec::new();
    for i in 0..256usize {
        let data: [u8; 568] = std::array::from_fn(|j|
            ((i * 73 + j * 131 + i * j * 7 + j * j / 11 + i / 3) % 256) as u8);
        let key = data[..32].try_into().unwrap();
        let nonce = data[32..56].try_into().unwrap();
        let aad = &data[56..56 + lengths[i/16]];
        let plain = &data[312..312 + lengths[i%16]];
        let mut subkey = [0u8; 32];
        hchacha20(key, data[32..48].try_into().unwrap(), &mut subkey);
        let mut sealed = [0u8; 296];
        let n = seal(key, nonce, aad, plain, &mut sealed);
        out.extend_from_slice(&subkey);
        out.extend_from_slice(&sealed[..n]);
    }
    std::io::stdout().write_all(&out).unwrap();
}
""")
    outputs = subprocess.check_output(
        [cargo, "run", "--locked", "--offline", "--release", "--quiet"], cwd=work)
    print(f"RustCrypto outputs sha256={hashlib.sha256(outputs).hexdigest()}", flush=True)
    package = work / "xchacha"
    package.mkdir()
    for src in (root / "blood/xchacha").glob("*.blood"):
        shutil.copyfile(src, package / src.name)
    (package / "workspace.blood").write_text('Workspace { members: ["."] }\n')
    with (package / "reference_tests.blood").open("w") as dst:
        dst.write("""namespace xchacha
fn compare_case(i: u64, alen: u64, plen: u64, expected: [u8]) fails { Error } {
    let data: [u8; 568] = [0; 568]
    for j in 0..568u64 {
        data[j] = ((i * 73 + j * 131 + i * j * 7 + j * j / 11 + i / 3) % 256).to_u8()
    }
    let key: [u8; 32] = [0; 32]
    let nonce: [u8; 24] = [0; 24]
    let _ = std.slice.copy_bytes(mut key, data[..32])
    let _ = std.slice.copy_bytes(mut nonce, data[32..56])
    let subkey: [u8; 32] = [0; 32]
    let nonce12: [u8; 12] = [255; 12]
    split(key, nonce, mut subkey, mut nonce12)
    assert std.bytes.eq(subkey, expected[..32])
    for j in 0..4u64 { assert nonce12[j] == 0 }
    assert std.bytes.eq(nonce12[4..12], nonce[16..24])
    let sealed: [u8; 296] = [0; 296]
    let n = seal(key, nonce, data[56..56 + alen], data[312..312 + plen], mut sealed)?
    assert n == plen + 40
    assert std.bytes.eq(sealed[..n], expected[32..expected.len()])
    let plain: [u8; 256] = [0; 256]
    let size = open(key, data[56..56 + alen], expected[32..expected.len()], mut plain)?
    assert size == plen
    assert std.bytes.eq(plain[..size], data[312..312 + plen])
}
test "RustCrypto native port comparison" {
""")
        lengths = [0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 255, 256]
        at = 0
        for i in range(256):
            stop = at + 72 + lengths[i % 16]
            expected = "".join(f"\\x{b:02x}" for b in outputs[at:stop])
            dst.write(f'    compare_case({i}, {lengths[i//16]}, {lengths[i%16]}, b"{expected}")?\n')
            at = stop
        if at != len(outputs):
            raise ValueError("Unexpected output size")
        dst.write("}\n")
    subprocess.run(["blood", "--version"], check=True)
    result = subprocess.run(
        ["blood", "test", "-k", "RustCrypto native port comparison",
         "--release", "--engine", "native", "--timeout", "180"],
        cwd=package, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    print(result.stdout, end="")
    result.check_returncode()
    if "executed=1 passed=1 failed=0" not in result.stdout:
        raise ValueError("Expected exactly one passing test")
    print("Matched 256 native HChaCha20 subkeys, nonce splits, seals and opens")
