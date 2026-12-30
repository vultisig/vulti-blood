"""Check full formatted outputs using the compiled upstream function."""
from pathlib import Path
import hashlib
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
    for n in 20..=64 {
        for offset in 0..16 {
            for kind in 0..4 {
                let mut mac = [0u8; 64];
                for (i, byte) in mac.iter_mut().enumerate() {
                    *byte = match kind {
                        0 => 0,
                        1 => 255,
                        2 => i as u8,
                        _ => ((71*i + 129) % 256) as u8,
                    };
                }
                mac[n-1] = (kind << 6) | offset;
                for digits in 6..=8 {
                    print!("{}", truncate(&mac[..n], digits));
                }
            }
        }
    }
}
""")
    subprocess.run([rustc, "--version"], check=True)
    subprocess.run([rustc, "original.rs", "-O", "-o", "reference"], cwd=work, check=True)
    outputs = subprocess.check_output([work / "reference"])
    if len(outputs) != 45 * 16 * 4 * (6 + 7 + 8) or not outputs.isdigit():
        raise ValueError("Malformed Rust output")
    print(f"Reference outputs sha256={hashlib.sha256(outputs).hexdigest()}", flush=True)
    package = work / "totp"
    package.mkdir()
    for src in (root / "blood/totp").glob("*.blood"):
        shutil.copyfile(src, package / src.name)
    (package / "workspace.blood").write_text('Workspace { members: ["."] }\n')
    with (package / "reference_tests.blood").open("w") as dst:
        dst.write("""namespace totp

fn compare_mac(n: u64, expected: [u8]) {
    let at: u64 = 0
    for offset in 0..16u64 {
        for kind in 0..4u64 {
            let mac: [u8; 64] = [0; 64]
            for i in 0..64u64 {
                mac[i] = if kind == 0 { 0 } else if kind == 1 { 255 }
                         else if kind == 2 { i.to_u8() } else { ((71 * i + 129) % 256).to_u8() }
            }
            mac[n - 1] = ((kind << 6) | offset).to_u8()
            for digits in 6..9u64 {
                let code = truncate(mac[..n], digits)
                let bytes: [u8] = code
                assert bytes.len() == digits
                assert std.bytes.eq(bytes, expected[at..at + digits])
                at += digits
            }
        }
    }
    assert at == expected.len()
}

test "compiled Rust TOTP truncation" {
""")
        block = 16 * 4 * (6 + 7 + 8)
        for i in range(45):
            digits = outputs[i * block:(i + 1) * block].decode("ascii")
            dst.write(f'    compare_mac({i+20}, b"{digits}")\n')
        dst.write("}\n")
    subprocess.run(["blood", "--version"], check=True)
    check = subprocess.run(
        ["blood", "test", "-k", "compiled Rust TOTP truncation",
         "--release", "--engine", "native", "--timeout", "180"],
        cwd=package, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    print(check.stdout, end="")
    check.check_returncode()
    if "executed=1 passed=1 failed=0" not in check.stdout:
        raise ValueError("Expected exactly one passing differential test")
    print("Matched 8640 formatted Rust codes across all 16 offsets and widths 6, 7, 8")
