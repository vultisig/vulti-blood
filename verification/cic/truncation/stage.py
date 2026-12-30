"""Project the numeric TOTP truncation result before decimal formatting."""
from pathlib import Path
import shutil
import sys
import subprocess
import hashlib
import os

PIN = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"
PATH = "crates/vulti-core/src/totp.rs"
DIGEST = "f6dc8461f14cf4b3f7a19bf1d08bf66627345a89419a2a7670928bbac8ed99c0"

def extract(source):
    start = source.index("\nfn truncate(") + 1
    return source[start:source.index("\n}", start) + 2]

root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
package = out / "apps/vproof"
package.mkdir(parents=True, exist_ok=True)
shutil.copyfile(here / "package.blood", package / "package.blood")
for name in ("proofs", "specs"):
    shutil.copytree(here / name, package / name, dirs_exist_ok=True)

if f'rev = "{PIN}"' not in (root / "harness/totp/Cargo.toml").read_text():
    raise ValueError("TOTP harness pin changed")
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
source = subprocess.check_output(["git", "-C", repo, "show", f"{PIN}:{PATH}"])
if hashlib.sha256(source).hexdigest() != DIGEST:
    raise ValueError(f"Unexpected upstream file {PATH}")
original = extract(source.decode())
(out / "original.rs").write_text(original + "\n")
port = extract((root / "blood/totp/totp.blood").read_text())
for path in ("vault/totp_totp.blood", "sync/v_totp_totp.blood"):
    if extract((root / "blood" / path).read_text()) != port:
        raise ValueError(path)
prefix, expression = port.split('    let code = ""\n    code.push_u64_pad_start((')
number, suffix = expression.split(').to_u64(), digits, std.text.Char(\'0\'))')
if suffix != "\n    code\n}":
    raise ValueError("Unexpected formatting")
body = prefix.replace("-> str", "-> u32") + '    ' + number + '\n}'
(package / "body.blood").write_text("namespace vproof\n" + body + "\n")

# Make the checked postcondition reproducible from the pinned Rust, independently
# of the port. Widen before shifting and narrow afterward to preserve u32 shifts.
def reference_post(text):
    substitutions = [
        ("fn truncate(mac: &[u8], digits: u32) -> String {",
         "priv fn numeric(mac: [u8], digits: u64, ret: u32) -> bool {"),
        ("(mac[mac.len() - 1] & 0x0f) as usize;", "(mac[mac.len() - 1] & 15).to_u64()"),
        ("(u32::from(mac[offset] & 0x7f) << 24)", "(((mac[offset] & 127).to_u64() << 24).to_u32()"),
        ("(u32::from(mac[offset + 1]) << 16)", "(mac[offset + 1].to_u64() << 16).to_u32()"),
        ("(u32::from(mac[offset + 2]) << 8)", "(mac[offset + 2].to_u64() << 8).to_u32()"),
        ("u32::from(mac[offset + 3]);", "mac[offset + 3].to_u32())"),
        ('let modulo = 10u32.pow(digits);\n    format!("{:0width$}", bin % modulo, width = digits as usize)',
         " || ".join(f"(digits == {d} && ret == bin % {10**d})" for d in (6, 7, 8))),
    ]
    for before, after in substitutions:
        if text.count(before) != 1:
            raise ValueError(f"Unexpected Rust source at {before!r}")
        text = text.replace(before, after)
    return text


spec = (package / "specs/trunc_spec.blood").read_text()
start = spec.index("priv fn numeric(")
if spec[start:spec.index("\n}", start) + 2] != reference_post(original):
    raise ValueError("Truncation spec diverged from Rust translation")
print(f"Reference {PIN}:{PATH} sha256={DIGEST}")
