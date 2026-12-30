"""Derive Blood postconditions from the actual harness pin. No network or checkout writes."""
import sys
import hashlib, json, os, re, shutil, subprocess, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("VULTI_ROOT", HERE.parents[1])).resolve()
RUST = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
PIN = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"


def require(ok, why):
    if not ok:
        raise ValueError(why)


def one(pattern, src):
    value, = re.findall(pattern, src, re.M)
    return value


def read(module):
    return subprocess.check_output(["git", "-C", RUST, "show",
        f"{PIN}:crates/vulti-core/src/{module}.rs"]).decode()


def block(src, prefix):
    require(src.count(prefix) == 1, prefix)
    start = src.index(prefix)
    return src[start:src.index("\n}", start)+2]


def interval(values):
    low, high = min(values), max(values)
    require(values == list(range(low, high+1)), "Non-contiguous reference values")
    return low, high


def derive():
    for module in "cosign emergency pairing passkey quick vault shares actlog totp sshroot".split():
        cargo = (ROOT / f"harness-{module}/Cargo.toml").read_text()
        require(one(r'^vulti-core = .*rev = "([0-9a-f]+)"',cargo) == PIN, module)
    sources = {m:read(m) for m in "cosign emergency group pairing passkey quick totp vault ssh backup".split()}
    group, pair = sources["group"], sources["pairing"]
    require("pub type DeviceId = u8;" in group, "DeviceId changed")
    require("#[repr(u8)]\npub enum Purpose {" in pair, "Purpose representation")
    enum = block(pair,"pub enum Purpose {")
    names = re.findall(r'^    (\w+) = \d+,',enum,re.M)
    require(names and len(names)==len(set(names)), "enumerators")
    enc = "\n".join(f'println!("E {name} {{}}", Purpose::{name} as u8);' for name in names)
    dec = ", ".join(f'Purpose::{name} => "{name}"' for name in names)
    rust = ["pub type DeviceId = u8;", "enum Error { Malformed }",
            "type Result<T> = std::result::Result<T, Error>;",
            "#[repr(u8)]", enum, block(pair, "impl Purpose {")]
    for module, consts, fn in [("cosign",["FIRST","LAST"],"is_cosigner"),
                               ("emergency",["EMERGENCY_ID","SPARE_ID","KEY_IDS"],"is_key_id")]:
        src=sources[module]
        rust.extend(one(r'^pub const '+key+r': .*;$',src) for key in consts)
        rust.append(block(src,"pub fn "+fn+"("))
    require("pub piece: u8," in sources["totp"] and "pub alone: bool," in sources["totp"], "Totp fields")
    for module in ("ssh", "vault"):
        require(".filter(|c| !c.is_control())" in sources[module], module+" control filter changed")
    alphabet=one(r'^const LETTERS: &\[u8; 32\] = b"([A-Z2-7]+)";',sources["totp"])
    require(alphabet=="ABCDEFGHIJKLMNOPQRSTUVWXYZ234567" and
            "out.push(LETTERS[(bits >> held) as usize & 31] as char);" in sources["totp"], "TOTP alphabet")
    backup=sources["backup"]
    maximum_public=int(one(r"^const MAX_PUBLIC: usize = (\d+);",backup))
    factors=one(r"^const MAX_HEADER: usize = ([0-9 *]+);",backup)
    import math
    maximum_header=math.prod(map(int,factors.split('*')))
    require(maximum_public+4+maximum_header < 2**32, "backup size can wrap")
    lengths=block(backup,"fn lengths(")
    require(lengths=="""fn lengths(public: usize, sealed: usize) -> Result<(u32, u32)> {
    if public > MAX_PUBLIC || !(64..=MAX_HEADER).contains(&sealed) {
        return Err(Error::Malformed);
    }
    Ok((public as u32, (4 + public + sealed) as u32))
}""","backup length semantics changed")
    rust.extend(["#[derive(Clone)] struct Totp { piece:u8, alone:bool }",
                 block(sources["quick"], "pub(crate) fn quick_code("), f'''
fn main() {{
    for c in char::MIN..=char::MAX {{
        let n=c as u32;
        assert_eq!(c.is_control(),n<=31 || (127..=159).contains(&n));
    }}
    {enc}
    assert!(quick_code(None).is_none());
    for n in 0..=u8::MAX {{
        let name = match Purpose::from_u8(n) {{
            Ok(p) => match p {{ {dec} }},
            Err(Error::Malformed) => "Malformed",
        }};
        let q = |alone| quick_code(Some(&Totp {{piece:n, alone}})).is_some() as u8;
        println!("D {{n}} {{name}} {{}} {{}} {{}} {{}}",is_cosigner(n) as u8,is_key_id(n) as u8,q(false),q(true));
    }}
}}'''])
    with tempfile.TemporaryDirectory() as d:
        src=Path(d)/"original.rs"
        src.write_text("\n".join(rust))
        exe=Path(d)/"original"
        subprocess.run([shutil.which("rustc") or Path.home()/".cargo/bin/rustc","--edition=2021",src,"-o",exe],check=True)
        output=subprocess.check_output([exe])
    rows=[line.split() for line in output.decode().splitlines()]
    encode={k:int(v) for tag,k,v in rows[:len(names)] if tag=="E"}
    data=rows[len(names):]
    require(list(encode)==names and [int(row[1]) for row in data]==list(range(256)), "Missing inputs")
    decode={row[2]:int(row[1]) for row in data if row[2]!="Malformed"}
    require(decode == encode and sum(row[2]!="Malformed" for row in data)==len(names), "Purpose codec disagrees")
    cases=", ".join(f".{k} => ret == {v}" for k,v in encode.items())
    bad=" && ".join(f"v != {v}" for v in decode.values())
    c,d = interval([int(r[1]) for r in data if r[3]=="1"])
    a,b = interval([int(r[1]) for r in data if r[4]=="1"])
    require(0<c<=d<255 and b<255, "Unsupported endpoint")
    require(all(r[5:]==[str(int(int(r[1])!=0)),"1"] for r in data), "quick_code presence")
    pk=sources["passkey"]
    length=one(r'fn check_hash\(h: &\[u8\]\) -> Result<\(\)> \{\s*if h\.len\(\) == (\d+) \{\s*Ok\(\(\)\)\s*\} else \{\s*Err\(Error::BadPasskey\)\s*\}\s*\}',pk)
    maximum=one(r'^const MAX_CREDENTIAL_ID: usize = (\d+);',pk)
    require(re.search(r'let id_len = self\.credential_id\.len\(\);\s*if !\(1\.\.=MAX_CREDENTIAL_ID\)\.contains\(&id_len\) \{\s*return Err\(Error::BadPasskey\);\s*\}',pk), "credential guard changed")
    vault=sources["vault"]
    require("pub deleted: bool," in vault and "pub retired_at: u64," in vault, "Entry fields")
    limit=one(r'pub fn is_live\(&self\) -> bool \{\s*!self\.deleted && self\.retired_at == (\d+)\s*\}', vault)
    require(limit=="0", "Entry sentinel changed")
    return {"revision":PIN,"source_sha256":{m:hashlib.sha256(t.encode()).hexdigest() for m,t in sources.items()},
            "oracle_stdout_sha256":hashlib.sha256(output).hexdigest(), "post":{
        "lengths":f"""let ok = public < {maximum_public+1} && sealed > 63 && sealed < {maximum_header+1}
    match ret {{
        .Ok(p) => ok && p.0.to_u64() == public && p.1.to_u64() == public + sealed + 4
        .Err(e) => !ok && (e is .Malformed)
    }}""",
        "bits_of":f"if l > {ord(alphabet[0])-1} && l < {ord(alphabet[25])+1} {{ ret == l - {ord(alphabet[0])} }} else if l > {ord(alphabet[26])-1} && l < {ord(alphabet[-1])+1} {{ ret == l - {ord(alphabet[26])} + 26 }} else {{ ret == 255 }}",
        "ssh_control":"ret == (c <= 31 || (c > 126 && c <= 159))",
        "vault_control":"ret == !(c >= 160 || (c > 31 && c <= 126))",
        "is_cosigner":f"ret == (id > {c-1} && id < {d+1})",
        "is_key_id":f"ret == (id >= {a} && id < {b+1})",
        "encode":"match p { "+cases+" }",
        "decode":"match ret { .Ok(p) => match p { "+cases.replace("ret ==","v ==")+" }, .Err(e) => match e { .Malformed => "+bad+", _ => false } }",
        "may_hold":"match t { .None => ret == false, .Some(x) => if ret { x.piece > 0 || x.alone == true } else { x.piece == 0 && x.alone == false } }",
        "check_hash":"match ret { .Ok(_) => h.len() == "+length+", .Err(e) => match e { .BadPasskey => h.len() != "+length+", _ => false } }",
        "check_id":"match ret { .Ok(_) => p.credential_id.len() > 0 && p.credential_id.len() <= "+maximum+", .Err(e) => match e { .BadPasskey => p.credential_id.len() == 0 || p.credential_id.len() > "+maximum+", _ => false } }",
        "is_live":"if ret { e.deleted == false && e.retired_at == 0 } else { e.deleted == true || e.retired_at > 0 }"}}


if __name__=="__main__":
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record",action="store_true")
    args=parser.parse_args()
    path=HERE/"vulti.json"
    result=derive()
    if args.record:
        path.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    require(result==json.loads(path.read_text()),"Reference changed. Review before recording.")
    print("Vulti",PIN,"matched twelve contracts. Checked all Unicode scalars, all 256 bytes, six variants and 513 code-presence inputs.")
