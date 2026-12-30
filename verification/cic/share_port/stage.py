"""Check the source declarations and project each Lagrange loop's operands."""
from pathlib import Path
import hashlib
import os
import re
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

PIN = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
for harness in ("shares", "unlock"):
    if f'rev = "{PIN}"' not in (root / f"harness/{harness}/Cargo.toml").read_text():
        raise ValueError(f"Unexpected {harness} reference")
rust = {}
for module, digest in {
    "group": "860f1be9d22074127746ba1fd09029c445f1ff02b3196ab51232ab60e5139a4b",
    "sharing": "a4aa0fd0c69bbbc482138bbad2b3c54aebeba933fcaba5976d0b5d5401337197",
    "unlock": "e0f62d5e86c0e03a0ef4db3298b2a4297940bf91571f9ab6497cbe8e6dfa54f4",
}.items():
    path = f"crates/vulti-core/src/{module}.rs"
    text = subprocess.check_output(["git", "-C", repo, "show", f"{PIN}:{path}"])
    if hashlib.sha256(text).hexdigest() != digest:
        raise ValueError(path)
    print(PIN, path, digest)
    rust[module] = text.decode()
    (out / f"{module}.rs").write_bytes(text)

port = {}
audit = []
for module, (signature, count, digest) in {
    "lagrange": ("pub fn id_scalar(", 27, "08a66012a1810f65c081f319ce9e27a3f2db0a4142ad629743f85f45aef80967"),
    "sharing": ("pub fn PublicShares.verification_share_at(", 27, "402535d21df989af963eb77429b2428293ae052b115ec47da65c00cafc59140f"),
    "unlock": ("pub fn combine(", 5, "969c64ffe4f905b528c3b77840d9bd11c3e1079013ef80121fb8aed2213230ab"),
}.items():
    matched = []
    for path in sorted((root / "blood").glob(f"*/*{module}_*.blood")):
        src = path.read_text()
        if signature not in src:
            continue
        declaration = src[src.index(signature):]
        if module != "lagrange":
            declaration = declaration[:declaration.index("\n}") + 2]
        audit.append(f"{hashlib.sha256(declaration.encode()).hexdigest()}  {path.relative_to(root)}")
        declaration = re.sub(r"(?:\w+\.)*shares\.(?:c384|c256|ced|p256|p384|s384|s256|sed)\.", "curve.", declaration)
        declaration = re.sub(r"(?:\w+\.)*shares\.", "shares.", declaration)
        declaration = re.sub(r"(?:\w+\.)*unlock\.", "unlock.", declaration)
        if hashlib.sha256(declaration.encode()).hexdigest() != digest:
            raise ValueError(path)
        matched.append(str(path.relative_to(root)))
        port[module] = declaration
    if len(matched) != count:
        raise ValueError(f"Unexpected {module} files {matched}")
    print(module, count, digest)


if sorted(audit) != (here / "declarations.sha256").read_text().splitlines():
    raise ValueError("Review modified Blood declarations or namespaces")


def operands(name):
    orig = rust["group"].split(f"fn {name}<", 1)[1].split("\n}", 1)[0]
    body = port["lagrange"].split(f"fn {name}(", 1)[1].split("\n}", 1)[0]
    if "filter(|&&j| j != id)" not in orig or "if ids[i] != id" not in body:
        raise ValueError("Unexpected participant filter")
    r = re.findall(r"(num|den) \*= ([^;]+);", orig)
    b = re.findall(r"(num|den) = \1\.mul\((.*)\)", body)
    return dict(r), {k: re.sub(r"(\w+)\.sub\((\w+)\)", r"\1 - \2", v) for k, v in b}


def bias(expr):
    args = expr.split(" - ")
    return "256u16 + " + " - ".join(f"{x}.to_u16()" for x in args)


pairs = {key: operands(name) for key, name in [("zero", "lagrange_at_zero"), ("at", "lagrange_at")]}
body = ["namespace vproof", "@derive(Copy)", "struct Factors { num: u16, den: u16 }"]
specs = ["namespace vproof"]
for key, (orig, actual) in pairs.items():
    args = "xi: u8, xj: u8" + (", x: u8" if key == "at" else "")
    body.append(f"""fn {key}_factors({args}) -> Factors {{
    if xj != xi {{
        return Factors {{ num: {bias(actual['num'])}, den: {bias(actual['den'])} }}
    }}
    Factors {{ num: 257, den: 257 }}
}}""")
    specs.append(f"""priv fn {key}_rust({args}, ret: Factors) -> bool {{
    if xj == xi {{ ret.num == 257 && ret.den == 257 }}
    else {{ ret.num == {bias(orig['num'])} && ret.den == {bias(orig['den'])} }}
}}
@derive(Copy)
@verify.Contract(target: {key}_factors, post: {key}_rust, total: true)
priv struct {key.title()}Spec {{}}""")
(package / "body.blood").write_text("\n".join(body) + "\n")
(package / "specs/share_spec.blood").write_text("\n".join(specs) + "\n")

# Generate universal fold statements over arbitrary shared implementations of
# scalar and point operations. Natural numbers stand for opaque value labels.
unary = "(forall u : Nat, Nat)"
binary = "(forall u : Nat, forall v : Nat, Nat)"
params = f"""forall one : Nat, forall lift : {unary},
        forall mul : {binary}, forall sub : {binary},
        forall inverse : {unary}, forall ids : {unary}"""
proof = []


def fold(initial, step, n="n"):
    return f"(Nat.rec.{{1}} (fun index : Nat => Nat) {initial} {step} {n})"


def factor(expr, who, i):
    labels = {"x": "(lift at)", "xi": f"(lift {who})", "xj": f"(lift (ids {i}))"}
    terms = [labels[token] for token in expr.split(" - ")]
    if len(terms) == 1:
        return terms[0]
    return f"(sub {terms[0]} {terms[1]})"


def update(key, side, part, who, i="j", prev="p"):
    operand = factor(pairs[key][side][part], who, i)
    take = f"(mul {prev} {operand})"
    test = f"(Nat.beq (ids {i}) {who})"
    if side == 0:  # Rust's filter drops matches.
        return f"(Bool.rec.{{1}} (fun flag : Bool => Nat) {take} {prev} {test})"
    keep = f"(Bool.rec.{{1}} (fun z : Bool => Bool) Bool.true Bool.false {test})"
    return f"(Bool.rec.{{1}} (fun flag : Bool => Nat) {prev} {take} {keep})"


def product(key, side, part, who):
    step = f"(fun j : Nat => fun p : Nat => {update(key, side, part, who)})"
    return step, fold("one", step)


def coeff(key, side, who):
    num, den = (product(key, side, part, who)[1] for part in ("num", "den"))
    return f"(mul {num} (inverse {den}))"


for key in pairs:
    extra = ", forall at : Nat" if key == "at" else ""
    names = " at" if key == "at" else ""
    for part in ("num", "den"):
        left, a = product(key, 1, part, "id")
        right, b = product(key, 0, part, "id")
        proof.append(f"""theorem vproof.{key}_{part} :
    ({params}, forall id : Nat{extra}, forall n : Nat,
        ({a} = {b})) := {{
    intro one lift mul sub inverse ids id{names} n;
    have same : (forall i : Nat, forall acc : Nat,
        ({update(key,1,part,"id","i","acc")} =
         {update(key,0,part,"id","i","acc")})) := {{
        intro i acc;
        cases eq : (Nat.beq (ids i) id) {{
            true => {{ rw [eq]; rfl }},
            false => {{ rw [eq]; rfl }}
        }}
    }};
    exact (Proofs.vproof.fold one {left} {right} same n)
}}""")
    proof.append(f"""theorem vproof.{key}_coefficient :
    ({params}, forall id : Nat{extra}, forall n : Nat,
        ({coeff(key,1,"id")} = {coeff(key,0,"id")})) := {{
    intro one lift mul sub inverse ids id{names} n;
    rw [(Proofs.vproof.{key}_num one lift mul sub inverse ids id{names} n),
        (Proofs.vproof.{key}_den one lift mul sub inverse ids id{names} n)];
    rfl
}}""")

# For admitted prefixes, the two callers have the same weighted accumulation.
# "point i" denotes the corresponding public point in the common order.
for key, name, module, rust_step, port_step in [
    ("zero", "combine", "unlock",
     "acc += C::point(&p.point) * lagrange_at_zero::<C>(p.id, &ids)?;",
     "acc = curve.add(acc, curve.times_public(point, curve.lagrange_at_zero(p.id, ids)?))"),
    ("at", "verification_share_at", "sharing",
     "acc += C::point(&self.verification_shares[&i]) * lagrange_at::<C>(i, &ids, at)?;",
     "let l = curve.lagrange_at(ids[i], ids, at)?\n        acc = curve.add(acc, curve.times_public(curve.point(p.verification_shares.at[i]), l))"),
]:
    if rust_step not in rust[module] or port_step not in port[module]:
        raise ValueError(f"Review the {name} weighted sum")
    extra = ", forall at : Nat" if key == "at" else ""
    names = " at" if key == "at" else ""
    def weighted(side, index, prev):
        factor = coeff(key, side, f"(ids {index})")
        return f"(add {prev} (times (point {index}) {factor}))"
    original = f"(fun i : Nat => fun acc : Nat => {weighted(0, 'i', 'acc')})"
    projected = f"(fun i : Nat => fun acc : Nat => {weighted(1, 'i', 'acc')})"
    proof.append(f"""theorem vproof.{name} :
    ({params}{extra}, forall n : Nat,
     forall point : {unary}, forall identity : Nat,
     forall add : {binary}, forall times : {binary}, forall public : {unary},
     ((public {fold("identity", projected)}) = (public {fold("identity", original)}))) := {{
    intro one lift mul sub inverse ids{names} n point identity add times public;
    have same : (forall i : Nat, forall acc : Nat,
      ({weighted(1, "i", "acc")} = {weighted(0, "i", "acc")})) := {{
        intro i acc;
        rw [(Proofs.vproof.{key}_coefficient one lift mul sub inverse ids (ids i){names} n)];
        rfl
    }};
    rw [(Proofs.vproof.fold identity {projected} {original} same n)];
    rfl
}}""")

(package / "proofs/interpolation.proof").write_text("\n\n".join(proof) + "\n")

for generated, snapshot in [
    ("body.blood", "projections.blood"),
    ("specs/share_spec.blood", "specs/share_spec.blood"),
]:
    if (package / generated).read_bytes() != (here / snapshot).read_bytes():
        raise ValueError(f"Review generated {generated}")
digest = hashlib.sha256((package / "proofs/interpolation.proof").read_bytes()).hexdigest()
if digest != (here / "interpolation.sha256").read_text().strip():
    raise ValueError("Review the generated coefficient and point-fold statements")
