"""Execute the real Rust group module and Blood group entry points on public IDs."""
from pathlib import Path
import hashlib
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
root = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else here.parents[2]
cargo = shutil.which("cargo") or str(Path.home() / ".cargo/bin/cargo")

def literal(data):
    return 'b"' + ''.join(f"\\x{x:02x}" for x in data) + '"'


cases = []
for ids in ([1], [255, 1], [2, 128, 254], [63, 64, 127, 128, 191, 192, 255], list(range(1, 256))):
    for device in sorted(set([ids[0], ids[len(ids)//2], ids[-1]])):
        for args in ([device], [device, device], [device, ids[0]], [device, 13], [device, 255]):
            cases.append((ids, args))
cases += [([], [1]), ([1, 2], [3]), ([1, 2], [2, 0]), ([1, 2, 1], [1]),
          ([0, 7], [7, 9]), ([1, 64, 255, 64], [1, 2]), ([7], [0])]
cases = sorted(set((tuple(ids), tuple(args)) for ids, args in cases))
with tempfile.TemporaryDirectory() as folder:
    work = Path(folder)
    subprocess.run([sys.executable, here / "stage.py", root, work], check=True)
    harness = root / "harness/shares"
    deps = (harness / "Cargo.toml").read_text()
    deps = deps[deps.index("p256 = "):deps.index("rand_core = ")]
    (work / "Cargo.toml").write_text("""[package]
name = "verifyshares"
version = "0.0.0"
edition = "2021"
[workspace]
[dependencies]
""" + deps)
    shutil.copyfile(harness / "Cargo.lock", work / "Cargo.lock")
    (work / "src").mkdir()
    shutil.copyfile(work / "group.rs", work / "src/group.rs")
    with (work / "src/main.rs").open("w") as dst:
        dst.write("""
#![allow(dead_code)]
mod error {
    #[derive(Debug)] pub enum Error { BadPoint, BadDeviceId }
    pub type Result<T> = std::result::Result<T, Error>;
    impl std::fmt::Display for Error {
        fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result { write!(f, "{:?}", self) }
    }
}
mod group;
use p256::elliptic_curve::ff::PrimeField;
use std::io::Write;
fn row<C: group::VaultCurve>(ids: &[u8], a: &[u8]) {
    let result = if a.len()==1 { group::lagrange_at_zero::<C>(a[0], ids) }
        else { group::lagrange_at::<C>(a[0], ids, a[1]) };
    let bytes = match result {
        Ok(s) => s.to_repr().as_ref().to_vec(),
        Err(error::Error::BadDeviceId) => Vec::new(),
        Err(e) => panic!("{:?}", e),
    };
    std::io::stdout().write_all(&[bytes.len() as u8]).unwrap();
    std::io::stdout().write_all(&bytes).unwrap();
}
fn main() {
""")
        for _, curve in [(256, "p256::NistP256"), (384, "p384::NistP384"), (25519, "group::Ed25519")]:
            for ids, args in cases:
                dst.write(f"row::<{curve}>(&{list(ids)}, &{list(args)});\n")
        dst.write("}\n")
    result = subprocess.check_output([cargo, "run", "--offline", "--release", "--quiet"], cwd=work)
    print(f"Rust outputs sha256={hashlib.sha256(result).hexdigest()}", flush=True)
    pkg = work / "shares"
    pkg.mkdir()
    for src in (root / "blood/shares").glob("*.blood"):
        shutil.copyfile(src, pkg / src.name)
    (pkg / "workspace.blood").write_text('Workspace { members: ["."] }\n')
    at = rejected = 0
    with (pkg / "reference_tests.blood").open("w") as dst:
        dst.write("""namespace shares.tests
fn compare_coeff(curve: i64, ids: [u8], args: [u8], reference: [u8]) {
    let out: [u8; 300] = [0; 300]
    let op: i64 = if args.len() == 1 { 3 } else { 4 }
    let n = if curve == 256 { shares.seam256.group(op, args, ids, mut out) }
        else if curve == 384 { shares.seam384.group(op, args, ids, mut out) }
        else { shares.seamed.group(op, args, ids, mut out) }
    if reference.len() == 0 { assert n == -1000000 }
    else {
        assert n == reference.len().to_i64()
        assert std.bytes.eq(out[..reference.len()], reference)
    }
}
test "compiled Rust share coefficient comparison" {
""")
        for curve in [256, 384, 25519]:
            for ids, args in cases:
                n = result[at]
                if n == 0:
                    rejected += 1
                elif n != (48 if curve == 384 else 32):
                    raise ValueError("Unexpected scalar size")
                b = result[at+1:at+1+n]
                dst.write(f"    compare_coeff({curve}, {literal(ids)}, {literal(args)}, {literal(b)})\n")
                at += 1+n
        dst.write("}\n")
    if at != len(result) or rejected != 21:
        raise ValueError("Unexpected output")
    subprocess.run(["blood", "--version"], check=True)
    result = subprocess.run(
        ["blood", "test", "-k", "compiled Rust share coefficient comparison",
         "--release", "--engine", "native", "--timeout", "180"],
        cwd=pkg, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    print(result.stdout, end="")
    result.check_returncode()
    if "executed=1 passed=1 failed=0" not in result.stdout:
        raise ValueError("Expected exactly one passing test")
    print(f"Matched {3*len(cases)} original Rust results including {rejected} rejections")
