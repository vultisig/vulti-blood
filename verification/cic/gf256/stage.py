"""Stage both production Blood and the two restricted Rust source translations."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys

PIN = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"
PATH = "crates/vulti-core/src/totp.rs"
DIGEST = "f6dc8461f14cf4b3f7a19bf1d08bf66627345a89419a2a7670928bbac8ed99c0"


def extract(text, name):
    start = text.index("\nfn " + name + "(") + 1
    return text[start:text.index("\n}", start) + 2]


def translate(source):
    """Only for the exact source below. Every change is local and visible."""
    replacements = [
        ("fn gf_mul(mut a: u8, mut b: u8) -> u8 {",
         "fn rust_mul(a0: u8, b0: u8) -> u8 {\n    let a = a0\n    let b = b0"),
        ("fn gf_inv(", "fn rust_inv("),
        ("let mut p = 0u8;", "let p: u8 = 0"),
        ("let mut r = 1u8;", "let r: u8 = 1"),
        ("let mut base = a;", "let base = a"),
        ("let mut e = 254u8;", "let e: u8 = 254"),
        ("p ^= a & 0u8.wrapping_sub(b & 1);", "p = p ^ (a & 0u8.wrapping_sub(b & 1))"),
        ("b >>= 1;", "b = b >> 1"),
        ("e >>= 1;", "e = e >> 1"),
        ("gf_mul(", "rust_mul("),
        (";\n", "\n"),
    ]
    for old, new in replacements:
        if old not in source:
            raise ValueError(f"Missing Rust form {old!r}")
        source = source.replace(old, new)
    return source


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
print(f"Reference {PIN}:{PATH} sha256={DIGEST}")

names = ("gf_mul", "gf_inv")
original = "\n".join(extract(source.decode(), name) for name in names)
(out / "original.rs").write_text(original + "\n")
model = translate(original)
(out / "translated.blood").write_text(model + "\n")
body = ["namespace vproof", model]
for name in names:
    impl = extract((root / "blood/totp/totp.blood").read_text(), name)
    for path in ("vault/totp_totp.blood", "sync/v_totp_totp.blood"):
        if extract((root / "blood" / path).read_text(), name) != impl:
            raise ValueError(f"{name} differs in {path}")
    body.append(impl)
(package / "body.blood").write_text("\n".join(body) + "\n")

# Reuse the same proof text for the two loops in the translated source.
# Both targets get their own VCs and checked proofs. Keep the shared lemma once.
for name in ("gf", "inv"):
    proof = (here / "proofs" / f"{name}.proof").read_text()
    proof = proof[proof.index("loop vproof."):]
    model_proof = proof.replace("vproof.gf_", "vproof.rust_")
    (package / "proofs" / f"rust_{name}.proof").write_text(model_proof)
