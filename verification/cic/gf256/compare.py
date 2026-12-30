"""Differential check of every scalar input against the compiled Rust source."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
root = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else here.parents[2]
rustc = shutil.which("rustc") or str(Path.home() / ".cargo/bin/rustc")
with tempfile.TemporaryDirectory() as folder:
    work = Path(folder)
    subprocess.run([sys.executable, here / "stage.py", root, work], check=True)
    with (work / "original.rs").open("a") as dst:
        dst.write("""
fn main() {
    use std::io::Write;
    let mut out = Vec::new();
    for b in 0..=255u8 {
        for a in 0..=255u8 {
            out.push(gf_mul(a, b));
        }
    }
    for a in 0..=255u8 { out.push(gf_inv(a)); }
    std::io::stdout().write_all(&out).unwrap();
}
""")
    subprocess.run([rustc, "--version"], check=True)
    subprocess.run([rustc, "original.rs", "-O", "-o", "reference"], cwd=work, check=True)
    outputs = subprocess.check_output([work / "reference"])
    if len(outputs) != 65536 + 256:
        raise ValueError("Missing Rust outputs")
    print(f"Reference outputs sha256={hashlib.sha256(outputs).hexdigest()}", flush=True)
    package = work / "totp"
    package.mkdir()
    for src in (root / "blood/totp").glob("*.blood"):
        shutil.copyfile(src, package / src.name)
    (package / "workspace.blood").write_text('Workspace { members: ["."] }\n')

    def literal(row):
        return 'b"' + ''.join(f'\\x{b:02x}' for b in row) + '"'

    with (package / "reference_tests.blood").open("w") as dst:
        dst.write("namespace totp\n")
        dst.write((work / "translated.blood").read_text())
        dst.write("""
fn compare_row(b: u8, row: [u8]) {
    let block: [u8; 256] = [0; 256]
    for a in 0..256u64 {
        block[a] = a.to_u8()
        assert gf_mul(a.to_u8(), b) == row[a]
        assert rust_mul(a.to_u8(), b) == row[a]
    }
    gf_mul_all(mut block, b)
    for a in 0..256u64 { assert block[a] == row[a] }

    // Every tail length and starting value, both alone and after a full block.
    let part: [u8; 15] = [0; 15]
    for n in 0..16u64 {
        for start in 0..256u64 {
            for j in 0..n { part[j] = ((start + j) % 256).to_u8() }
            gf_mul_all(mut part[..n], b)
            for j in 0..n { assert part[j] == row[(start + j) % 256] }
        }
    }
}
test "compiled Rust TOTP field operations" {
""")
        for b in range(256):
            dst.write(f"    compare_row({b}, {literal(outputs[b*256:b*256+256])})\n")
        dst.write(f"    let inverses: [u8] = {literal(outputs[65536:])}\n")
        dst.write("""    for a in 0..256u64 {
        assert gf_inv(a.to_u8()) == inverses[a]
        assert rust_inv(a.to_u8()) == inverses[a]
    }
}
""")
    subprocess.run(["blood", "--version"], check=True)
    check = subprocess.run(
        ["blood", "test", "-k", "compiled Rust TOTP field operations",
         "--release", "--engine", "native", "--timeout", "180"],
        cwd=package, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    report = check.stdout
    print(report, end="")
    check.check_returncode()
    if "executed=1 passed=1 failed=0" not in report:
        raise ValueError("Expected exactly one passing differential test")
    print("Matched Rust for every input of gf_mul (65536) and gf_inv (256)")
    print("Matched gf_mul_all for 256 full buffers and 1048576 short buffers")
