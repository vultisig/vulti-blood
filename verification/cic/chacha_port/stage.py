"""Extract HChaCha20 from Vulti Blood and pinned RustCrypto sources."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile

root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
package = out / "apps/vproof"
package.mkdir(parents=True, exist_ok=True)
shutil.copyfile(here / "package.blood", package / "package.blood")
for name in ("proofs", "specs"):
    shutil.copytree(here / name, package / name, dirs_exist_ok=True)

CHECKSUM = "c3613f74bd2eac03dad61bd53dbe620703d4371614fe0bc3b9f04dd36fe4e818"
PIN = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"
AEAD_SHA = "10cd79432192d1c0f4e1a0fef9527696cc039165d729fb41b3f4f4f354c2dc35"
upstream = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
reference_lock = subprocess.check_output(
    ["git", "-C", upstream, "show", f"{PIN}:Cargo.lock"], text=True)
for lockfile in (reference_lock, (root / "harness-xchacha/Cargo.lock").read_text()):
    entry = lockfile.split('name = "chacha20"\nversion = "0.9.1"')[1].split("[[package]]")[0]
    aead = lockfile.split('name = "chacha20poly1305"\nversion = "0.10.1"')[1].split("[[package]]")[0]
    if CHECKSUM not in entry or AEAD_SHA not in aead:
        raise ValueError("RustCrypto reference checksums differ")
if '"chacha20 0.9.1"' not in reference_lock.split('name = "chacha20poly1305"')[1].split("[[package]]")[0]:
    raise ValueError("Unexpected RustCrypto dependency")
crate = "chacha20-0.9.1"
home = Path(os.getenv("CARGO_HOME", Path.home() / ".cargo"))
archives = home.glob(f"registry/cache/*/{crate}.crate")
archive = next((p for p in archives if hashlib.sha256(p.read_bytes()).hexdigest() == CHECKSUM), None)
if archive is None:
    raise ValueError("Expected pinned chacha20 0.9.1 archive under CARGO_HOME/registry/cache")
lock = (root / "Cargo.lock").read_text().split('name = "chacha20"\nversion = "0.9.1"')[1].split("[[package]]")[0]
if f'checksum = "{CHECKSUM}"' not in lock:
    raise ValueError("Cargo.lock no longer pins this archive")
if 'chacha20 = "=0.9.1"' not in (root / "harness-xchacha/Cargo.toml").read_text():
    raise ValueError("Harness reference version changed")
with tarfile.open(archive, "r:gz") as src:
    rust = src.extractfile(f"{crate}/src/xchacha.rs").read().decode()
    lib = src.extractfile(f"{crate}/src/lib.rs").read().decode()


def core(path):
    text = (root / "blood" / path).read_text()
    start = text.index("@inline(always)\n@overflow(wrap)\nfn quarters(")
    end = text.index("\n}", text.index("fn split(", start)) + 2
    part = text[start:end]
    if path == "keys/xchacha.blood":
        if part.count("key: [u8],") != 2 or part.count("key.len == 32 {") != 2:
            raise ValueError("Review variable key slices in keys/xchacha.blood")
        part = part.replace("key: [u8],", "key: [u8; 32],").replace(" requires key.len == 32", "")
        part = part.replace("nonce.len == 24 && key.len == 32", "nonce.len == 24")
    return part


port = core("xchacha/xchacha.blood")
for path in ("vault/xchacha.blood", "vault3/xchacha.blood", "keys/xchacha.blood",
             "quick/xchacha.blood", "sync/v_xchacha.blood", "cosign/seal_xchacha.blood",
             "seal/xchacha.blood", "seal3/xchacha.blood"):
    if core(path) != port:
        raise ValueError(f"HChaCha20 mismatch in {path}")

# The pCIC producer lacks simd<u32,4>. Project a single arbitrary lane.
quarter = port.split("\n}", 1)[0]
quarter = quarter.replace("simd<u32, 4>", "u32")
quarter = quarter.replace("-> (u32, u32, u32, u32)", "-> Words")
quarter = quarter.replace("(a, b, c, d)", "Words { a, b, c, d }")


def rotate(match):
    value, count = match.groups()
    return f"(({value}) << {count}) | (({value}) >> {32 - int(count)})"


quarter, changes = re.subn(r"std.simd.u32x4.rotate_left\(([^,]+), (\d+)\)", rotate, quarter)
if changes != 4:
    raise ValueError("Quarter round must have four rotations")
body = """namespace vproof
@derive(Copy)
struct Words { a: u32, b: u32, c: u32, d: u32 }
""" + quarter + "\n}\n"
(package / "body.blood").write_text(body)

# Translate Rust's indexed assignments to SSA over distinct words.
lines = rust.split("fn quarter_round(", 1)[1].split("\n}", 1)[0].splitlines()[1:]
current = {name: name for name in "abcd"}
args = ", ".join(f"{x}: u32" for x in "abcd")
ops = []
for raw in filter(None, lines):
    statement = raw.strip()
    add = re.fullmatch(r"state\[(.)\] = state\[\1\].wrapping_add\(state\[(.)\]\);", statement)
    xor = re.fullmatch(r"state\[(.)\] \^= state\[(.)\];", statement)
    rol = re.fullmatch(r"state\[(.)\] = state\[\1\].rotate_left\((\d+)\);", statement)
    if add:
        target, operand = add.groups()
        rhs = f"{current[target]}.wrapping_add({current[operand]})"
    elif xor:
        target, operand = xor.groups()
        rhs = f"{current[target]} ^ {current[operand]}"
    elif rol:
        target, count = rol.groups()
        value = current[target]
        rhs = f"({value}.to_u64() << {count}).to_u32() | ({value} >> {32 - int(count)})"
    else:
        raise ValueError(statement)
    current[target] = f"t{len(ops)}"
    ops.append(f"    let {current[target]} = {rhs}")
spec = ["namespace vproof"]
for name in "abcd":
    spec += [f"priv fn rust_{name}({args}) -> u32 {{", *ops, f"    {current[name]}", "}"]
# Generate the port-side mathematical functions separately from the SIMD code.
lanes = []
values = {x + "0": x for x in "abcd"}
for line in port.split("-> (simd", 1)[1].split("{", 1)[1].split("(a, b, c, d)", 1)[0].splitlines():
    if not line.strip():
        continue
    dst, rhs = line.strip().removeprefix("let ").split(" = ")
    shift = re.fullmatch(r"std.simd.u32x4.rotate_left\((\w+) \^ (\w+), (\d+)\)", rhs)
    if shift:
        left, right, n = shift.groups()
        value = f"({values[left]} ^ {values[right]})"
        expr = f"({value}.to_u64() << {n}).to_u32() | ({value} >> {32-int(n)})"
    else:
        left, right = rhs.split(" + ")
        expr = f"{values[left]}.wrapping_add({values[right]})"
    values[dst] = f"z{len(lanes)}"
    lanes.append(f"    let {values[dst]} = {expr}")
for name in "abcd":
    spec += [f"priv fn port_{name}({args}) -> u32 {{", *lanes, f"    {values[name]}", "}"]
spec += [f"priv fn agrees({args}, ret: Words) -> bool {{",
         "    " + " &&\n    ".join(
             "(" + " && ".join(f"ret.{x} == {src}_{x}(a, b, c, d)" for x in "abcd") + ")"
             for src in ("rust", "port")),
         "}", "@derive(Copy)", "@verify.Contract(target: quarters, post: agrees, total: true)",
         "priv struct QuarterSpec {}"]
if (package / "specs/chacha_spec.blood").read_text() != "\n".join(spec) + "\n":
    raise ValueError("Checked quarter-round spec differs from generated word expressions")

# Parse the two schedules independently. Rows are flattened a,b,c,d in order.
# All changes outside the captured fields require a review before the proof runs.
def compact(text):
    return " ".join(re.sub(r"//[^\n]*", "", text).split())


def parse_port(text):
    turn = text[text.index("fn turned("):text.index("pub fn hchacha20(")]
    if compact(turn) != compact("""
      fn turned(v: simd<u32, 4>, n: u64) -> simd<u32, 4> {
        let x = std.simd.u32x4.to_array(v)
        std.simd.u32x4.from_array([x[n & 3], x[(n + 1) & 3], x[(n + 2) & 3], x[(n + 3) & 3]])
      }"""):
        raise ValueError("Review turned before using (lane + turn) mod 4")
    h = compact(text[text.index("pub fn hchacha20("):])
    template = compact("""
      pub fn hchacha20(key: [u8; 32], nonce: [u8; 16], mut out: [u8; 32]) {
        let a = std.simd.u32x4.from_array([CONSTANTS])
        let b = std.simd.u32x4.load(key, 0)
        let c = std.simd.u32x4.load(key, 16)
        let d = std.simd.u32x4.load(nonce, 0)
        for _ in 0..COUNT {
            let (a1, b1, c1, d1) = quarters(a, b, c, d)
            let (a2, b2, c2, d2) = quarters(a1, turned(b1, B1), turned(c1, C1), turned(d1, D1))
            a = a2
            b = turned(b2, B2)
            c = turned(c2, C2)
            d = turned(d2, D2)
        }
        std.simd.u32x4.store(FIRST, mut out, 0)
        std.simd.u32x4.store(LAST, mut out, 16)
      }""")
    pat = re.escape(template).replace("CONSTANTS", r"([x0-9a-f, ]+)")
    for tok in ("COUNT", "B1", "C1", "D1", "B2", "C2", "D2"):
        pat = pat.replace(tok, r"(\d+)")
    m = re.fullmatch(pat.replace("FIRST", "([abcd])").replace("LAST", "([abcd])"), h)
    if not m:
        raise ValueError("Unexpected HChaCha20 schedule")
    constants = [int(x, 16) for x in m[1].split(",")]
    count = int(m[2])
    before = [0] + list(map(int, m.groups()[2:5]))
    after = [0] + list(map(int, m.groups()[5:8]))
    if len(constants) != 4 or max(before + after) > 3:
        raise ValueError("Expected four constants and valid row turns")
    selected = [4 * "abcd".index(row) + k for row in m.groups()[-2:] for k in range(4)]
    return constants, count, before, after, selected


def parse_rust(text):
    h = text.split("pub fn hchacha<", 1)[1].split("\n}", 1)[0]
    constants = re.search(r"const CONSTANTS: \[u32; 4\] = \[([^\]]+)\];", lib)[1]
    count = int(re.search(r"pub type XChaCha20 = StreamCipherCoreWrapper<XChaChaCore<U(\d+)>>", text)[1])
    calls = [tuple(map(int, args)) for args in re.findall(
        r"quarter_round\((\d+), (\d+), (\d+), (\d+), &mut state\);", h)]
    if len(calls) != 8 or "for _ in 0..R::USIZE" not in h:
        raise ValueError("Unexpected RustCrypto round")
    for part in ("state[..4].copy_from_slice(&CONSTANTS)", "state[4..12].iter_mut().zip(key_chunks)",
                 "state[12..16].iter_mut().zip(input_chunks)", "output[..16].chunks_exact_mut(4).zip(&state[..4])",
                 "output[16..].chunks_exact_mut(4).zip(&state[12..])"):
        if part not in h:
            raise ValueError(part)
    return [int(x, 16) for x in constants.split(",")], count, calls, [0, 1, 2, 3, 12, 13, 14, 15]


# In pCIC encode a state as its action on a selector for sixteen words.
# The selector can return any one word, or an arbitrary combination.
def fun_type(n):
    return "(" + "".join(f"forall t{i} : Nat, " for i in range(n)) + "Nat)"


selector = fun_type(16)
state = f"(forall choose : {selector}, Nat)"
words = [f"w{i}" for i in range(16)]
bind = "".join(f"fun {w} : Nat => " for w in words)


def transform(outputs):
    return f"(fun s : {state} => fun choose : {selector} => (s ({bind}(choose {' '.join(outputs)}))))"


def phase(groups, source="rust"):
    if sorted(i for indices in groups for i in indices) != list(range(16)):
        raise ValueError("Each phase must update the 16 distinct positions once")
    updated = list(words)
    for indices in groups:
        args = " ".join(words[i] for i in indices)
        for name, dst in zip("abcd", indices):
            updated[dst] = f"(Specs.vproof.{source}_{name} {args})"
    return transform(updated)


def turn(amounts):
    return transform([words[4*r + ((j + n) & 3)] for r, n in enumerate(amounts) for j in range(4)])


def compose(*steps):
    value = "initial"
    for step in steps:
        value = f"({step} {value})"
    return f"(fun initial : {state} => {value})"


bc, bn, forward, back, bout = parse_port(port.split("fn split(", 1)[0])
rc, rn, calls, rout = parse_rust(rust)
columns = phase([(i, i+4, i+8, i+12) for i in range(4)], "port")
blood_step = compose(columns, turn(forward), columns, turn(back))
rust_step = compose(phase(calls[:4]), phase(calls[4:]))
proof = f"""theorem vproof.double_round :
    ({blood_step} = {rust_step}) := {{ rfl }}
"""

inputs = [f"key{i}" for i in range(8)] + [f"nonce{i}" for i in range(4)]


def hchacha(constants, count, step, selected, split=False):
    values = " ".join([str(c) for c in constants] + inputs)
    output = " ".join(words[i] for i in selected)
    choose = f"out {output} 0 tail0 tail1" if split else f"take {output}"
    return f"""(Nat.rec.{{1}} (fun i : Nat => {state})
        (fun choose : {selector} => (choose {values}))
        (fun i : Nat => {step}) {count} ({bind}({choose})))"""


blood = hchacha(bc, bn, blood_step, bout)
reference = hchacha(rc, rn, rust_step, rout)
params = "".join(f"forall {name} : Nat, " for name in inputs)
proof += f"""
theorem vproof.hchacha_words :
    ({params}forall take : {fun_type(8)},
       ({blood} = {reference})) := {{
    intro {' '.join(inputs)} take;
    rw [Proofs.vproof.double_round]; rfl
}}
"""

# Bind the first 16 nonce bytes to HChaCha and the final 8 to the padded nonce.
split = compact(port[port.index("fn split("):])
layout = compact("""
fn split(key: [u8; 32], nonce: [u8], mut subkey: [u8; 32], mut nonce12: [u8; 12]) requires nonce.len == 24 {
    let head: [u8; 16] = [0; 16]
    let _ = std.slice.copy_bytes(mut head, nonce[0..16])
    hchacha20(key, head, mut subkey)
    for i in 0..4 { nonce12[i] = 0 }
    let _ = std.slice.copy_bytes(mut nonce12[4..12], nonce[16..24])
}""")
if split != layout:
    raise ValueError("Review the XChaCha nonce split")
if compact("""
    let subkey = hchacha::<R>(key, iv[..16].as_ref().into());
    let mut padded_iv = Nonce::default();
    padded_iv[4..].copy_from_slice(&iv[16..]);
    XChaChaCore(ChaChaCore::new(&subkey, &padded_iv))
""") not in compact(rust):
    raise ValueError("Review RustCrypto initialization")
# The nonce tail and zero padding are words in this model.
blood_split = hchacha(bc, bn, blood_step, bout, split=True)
reference_split = hchacha(rc, rn, rust_step, rout, split=True)
select = "".join(f"fun z{i} : Nat => " for i in range(8))
proof += f"""
theorem vproof.split_words :
    ({params}forall tail0 : Nat, forall tail1 : Nat, forall out : {fun_type(11)},
       ({blood_split} = {reference_split})) := {{
    intro {' '.join(inputs)} tail0 tail1 out;
    exact (Proofs.vproof.hchacha_words {' '.join(inputs)}
           ({select}(out z0 z1 z2 z3 z4 z5 z6 z7 0 tail0 tail1)))
}}
"""
(package / "proofs/schedule.proof").write_text(proof)
if hashlib.sha256(proof.encode()).hexdigest() != (here / "schedule.sha256").read_text().strip():
    raise ValueError("Review changed generated schedule theorem statements")
print(f"RustCrypto {crate} sha256={CHECKSUM}, HChaCha20 source checked at 9 Blood paths")
