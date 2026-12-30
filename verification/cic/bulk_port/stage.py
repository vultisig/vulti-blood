"""Extract the inner packed loop and check pinned correspondence inputs."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys

root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
package = out / "apps/vproof"
package.mkdir(parents=True, exist_ok=True)
shutil.copyfile(here / "package.blood", package / "package.blood")
for name in ("proofs", "specs"):
    shutil.copytree(here / name, package / name, dirs_exist_ok=True)


def block(path):
    text = (root / "blood" / path).read_text()
    start = text.index("const LOW7: u64")
    return text[start:text.index("\n}", text.index("fn gf_mul_all(", start)) + 2]


source = block("totp/totp.blood")
for path in ("vault/totp_totp.blood", "sync/v_totp_totp.blood"):
    if block(path) != source:
        raise ValueError(f"Mismatch in {path}")
constants = source.split("\n\n")[0]
loop = source[source.index("        let p:"):source.index("\n        if n == 8", source.index("for bit in"))]
body = f"""namespace vproof
{constants}

@overflow(wrap)
fn packed(word: u64, x: u8) -> u64 {{
        let a = word
{loop}
        p
}}
"""
(package / "body.blood").write_text(body)

# Bind both model inputs to the reviewed sources and executable bit-vector file.
pin = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"
rust = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
if f'rev = "{pin}"' not in (root / "harness/totp/Cargo.toml").read_text():
    raise ValueError("Unexpected TOTP reference revision")
text = subprocess.check_output(
    ["git", "-C", rust, "show", f"{pin}:crates/vulti-core/src/totp.rs"], text=True)
start = text.index("fn gf_mul(")
scalar = text[start:text.index("\n}", start) + 2]
for name, data, digest in (
    ("Rust gf_mul", scalar, "1824c6927f89454f4d49b964f3183d029f39985619a10913d5a5f6ccf2d251a4"),
    ("Blood gf_mul_all", source, "3818fdcc70a61fd20708d68560029ac7e3a896cfbc5fa55697431474e22006b0"),
    ("Bulk.lean", (here / "Bulk.lean").read_text(), "158d9652a4a3bf06e585e9019a1b78ceec23d47d35cb618296281e871ecca221"),
    ("packed contract", (here / "specs/bulk_spec.blood").read_text(), "743c72af95e633f973686982310fca43c57314b1bd9d2894dc35b1fab75d6b05"),
):
    if hashlib.sha256(data.encode()).hexdigest() != digest:
        raise ValueError(f"Review changed {name} before reusing the correspondence proof")
    print(name, digest)
