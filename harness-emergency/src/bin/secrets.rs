//! What the compiled code does with secrets, looked at while it runs: the
//! shares harness's check (harness-shares/src/bin/secrets.rs) on emergency.rs.
//!
//!   secrets taint <blood|rust> <operation> <n>   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them. (n is not read.)
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there: what the wipes left.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use std::hint::black_box;
use vem_emergency::gen::*;
use vem_emergency::*;

const OPS: [&str; 7] = ["hidden_random", "hidden_seal", "hidden_open", "hidden_share_for", "restore_pair", "open", "decoy_key"];
const PASS: &[u8] = b"correct horse battery staple";

struct Case {
    hidden: Vec<u8>,
    pass: Vec<u8>,
    random: Vec<u8>,
    five: Vec<u8>,
    own: Vec<u8>,
    own_sealed: Vec<u8>,
    sealed4: Vec<u8>,
    sealed5: Vec<u8>,
    text: Vec<u8>,
    group: Vec<u8>,
    body5: Vec<u8>,
    salt: [u8; 28],
}

fn case() -> Case {
    let mut r = Rng::for_case(0x5345_4352, 1);
    // A one-device vault with a signing root.
    let f = loop {
        let f = Family::new(&mut r);
        let shown = f.member(1).json["public"]["verification_shares"].as_object().unwrap().len();
        if shown == 3 && f.member(1).json["public"]["verification_shares"].get("5").is_some() && f.member(1).root.is_some() {
            break f;
        }
    };
    let hidden = r.bytes(16);
    let (body4, body5) = (f.member(4).body(f.epoch), f.member(5).body(f.epoch));
    let sealed4 = craft::sealed(&hidden, 4, 4, &body4, &r.array());
    let sealed5 = craft::sealed(&hidden, 4, 5, &body5, &r.array());
    let mut own = f.member(1).json.clone();
    own["sealed_key"] = sealed5.clone().into();
    let salt = r.array();
    let text = format!("VULTIK1:{}", hex::encode_upper(craft::text(5, 10, &body5, "correct horse battery staple", &salt))).into_bytes();
    let mut random = r.bytes(172);
    (random[0], random[48]) = (1, 1);
    Case {
        hidden, pass: PASS.to_vec(), random, five: f.member(5).text(), own: f.member(1).text(), own_sealed: serde_json::to_vec(&own).unwrap(),
        sealed4, sealed5, text, group: f.group.clone(), body5, salt,
    }
}

fn call(side: &str, op: &str, k: &Case) -> i64 {
    let x = Args::default();
    let (op, x) = match op {
        "hidden_random" => (HIDDEN_RANDOM, Args { random: &k.random[..16], ..x }),
        "hidden_seal" => (HIDDEN_SEAL, Args { a: &k.hidden, b: &k.five, random: &k.random[..12], ..x }),
        "hidden_open" => (HIDDEN_OPEN, Args { a: &k.hidden, b: &k.sealed5, c: &k.own, ..x }),
        "hidden_share_for" => (HIDDEN_SHARE_FOR, Args { a: &k.hidden, b: &k.own_sealed, ..x }),
        "restore_pair" => (RESTORE_PAIR, Args { a: &k.hidden, b: &k.sealed4, c: &k.sealed5, d: &k.group, ..x }),
        "open" => (OPEN, Args { a: &k.text, b: &k.pass, c: &k.own, ..x }),
        "decoy_key" => (DECOY_KEY, Args { n: 7, b: &k.pass, random: &k.random, ..x }),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    };
    let r = if side == "blood" { blood::call(op, x) } else { rust::call(op, x) };
    match r.0 { Ok(v) => black_box(v).1.len() as i64, Err(e) => e }
}

// ----------------------------------------------------------------- taint

/// A memcheck client request (valgrind.h, amd64); nothing when not under it.
#[cfg(target_arch = "x86_64")]
fn request(what: u64, p: *const u8, n: usize) {
    let args: [u64; 6] = [what, p as u64, n as u64, 0, 0, 0];
    let mut _r: u64 = 0;
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") _r, inout("rdi") 0u64 => _,
        );
    }
}
#[cfg(not(target_arch = "x86_64"))]
fn request(_: u64, _: *const u8, _: usize) {
    panic!("only written for x86-64");
}

/// VG_USERREQ__MAKE_MEM_UNDEFINED
fn secret(b: &[u8]) {
    request(0x4d43_0001, b.as_ptr(), b.len());
}

/// Marks the hidden key, the passphrase and the random scalars: every body and
/// share an operation opens is computed from them. (Not a key share's JSON:
/// reading a text looks at every character of it, in Rust too.)
fn taint(side: &str, op: &str) {
    let mut k = case();
    secret(&k.hidden);
    secret(&k.pass);
    secret(&k.random);
    let k = black_box(&mut k);
    let r = call(side, op, k);
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {op}: {}", if black_box(r) >= 0 { "ran" } else { "REFUSED" });
}

// --------------------------------------------------------------- residue

const AREA: usize = 256 * 1024;
const PAD: usize = 8192;
const PATTERN: u8 = 0xa5;

/// Fills AREA bytes of stack below the caller with the pattern.
#[inline(never)]
fn paint() {
    let mut a = [0u8; AREA + PAD];
    for b in a.iter_mut() {
        unsafe { std::ptr::write_volatile(b, PATTERN) };
    }
    black_box(&mut a);
}

/// Calls `f` PAD bytes further down, out of the way of what looks later.
#[inline(never)]
fn deeper(f: &mut dyn FnMut()) {
    let mut pad = [0u8; PAD];
    black_box(&mut pad);
    f();
    black_box(&mut pad);
}

/// What `f` left on the stack.
#[inline(never)]
fn left_by(f: &mut dyn FnMut(), copy: &mut [u8]) {
    let here = 0u8;
    let top = black_box(&here as *const u8 as usize) - PAD;
    paint();
    deeper(f);
    // Dead stack of this thread, painted above; nothing between runs there.
    unsafe { std::ptr::copy_nonoverlapping((top - AREA + PAD) as *const u8, copy.as_mut_ptr(), copy.len()) };
}

/// Whole copies, and 8-byte words of it anywhere (a limb spilled alone).
fn find(hay: &[u8], needle: &[u8]) -> (usize, usize) {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let words = hay.windows(8).filter(|w| needle.chunks(8).any(|c| c == *w)).count();
    (whole, words)
}

/// x R mod n, as the limbs lie in memory: the Montgomery form Blood's NIST
/// scalars have.
fn mont<S: p384::elliptic_curve::PrimeField>(b: &[u8], bits: usize) -> Vec<u8> {
    let mut r = S::Repr::default();
    r.as_mut().copy_from_slice(b);
    let mut x = S::from_repr(r).unwrap();
    for _ in 0..bits {
        x = x.double()
    }
    x.to_repr().as_ref().iter().rev().copied().collect()
}

/// The hash state after a block of the key padded with `pad`, as its words
/// lie in memory: with both, anyone can make the HMAC.
fn state(key: &[u8], pad: u8) -> Vec<u8> {
    let mut block = [pad; 64];
    block.iter_mut().zip(key).for_each(|(b, k)| *b ^= k);
    let mut s: [u32; 8] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    sha2::block_api::compress256(&mut s, &[block]);
    s.iter().flat_map(|w| w.to_le_bytes()).collect()
}

fn secrets_of(op: &str, k: &Case) -> Vec<(String, Vec<u8>)> {
    let mut v: Vec<(String, Vec<u8>)> = vec![];
    let rev = |b: &[u8]| -> Vec<u8> { b.iter().rev().copied().collect() };
    let body = |v: &mut Vec<(String, Vec<u8>)>, b: &[u8]| {
        let (x, q, s) = (&b[4..52], &b[52..84], &b[84..116]);
        v.push(("x, bytes".into(), x.to_vec()));
        v.push(("x, limbs".into(), rev(x)));
        v.push(("x, Montgomery".into(), mont::<p384::Scalar>(x, 384)));
        v.push(("k, bytes".into(), q.to_vec()));
        v.push(("k, limbs".into(), rev(q)));
        v.push(("k, Montgomery".into(), mont::<p256::Scalar>(q, 256)));
        v.push(("root, bytes".into(), s.to_vec()));
    };
    if op.starts_with("hidden") || op == "restore_pair" {
        v.push(("the hidden key".into(), if op == "hidden_random" { k.random[..16].to_vec() } else { k.hidden.clone() }));
        let mut key = [0; 32];
        hkdf::Hkdf::<sha2::Sha256>::new(None, &k.hidden).expand(b"vulti/emergency/key/v2", &mut key).unwrap();
        v.push(("its cipher key".into(), key.to_vec()));
    } else {
        let (salt, log2) = if op == "open" { (&k.salt[..16], 10) } else { (&k.random[144..160], 20) };
        v.push(("the passphrase".into(), PASS.to_vec()));
        v.push(("the stretched key".into(), craft::pbkdf2(PASS, salt, 1 << log2).to_vec()));
        v.push(("the inner state".into(), state(PASS, 0x36)));
        v.push(("the outer state".into(), state(PASS, 0x5c)));
    }
    if op == "decoy_key" {
        v.push(("x, drawn".into(), k.random[..48].to_vec()));
        v.push(("k, drawn".into(), k.random[48..80].to_vec()));
    } else if op != "hidden_random" {
        body(&mut v, &k.body5);
    }
    v
}

fn residue() {
    let mut copy = vec![0u8; AREA];
    let k = case();
    // Controls: a secret left there is found, one wiped is not.
    for wiped in [false, true] {
        let mut leave = || {
            // Byte by byte, so that no register with all of it is spilled.
            let mut a = [0u8; 16];
            for (i, b) in a.iter_mut().enumerate() {
                unsafe { std::ptr::write_volatile(b, std::ptr::read_volatile(&k.hidden[i])) }
            }
            black_box(&mut a);
            if wiped { a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &k.hidden).0);
        assert_eq!(find(&copy, &k.hidden).0 == 0, wiped);
    }
    println!("\n| Operation | Secret | Blood: whole copies / words | Rust: whole copies / words |\n|---|---|---|---|");
    for op in OPS {
        let secrets = secrets_of(op, &k);
        let got: Vec<Vec<(usize, usize)>> = ["blood", "rust"].iter().map(|side| {
            let mut r = 0;
            // Twice: the first call of a thread sets things up.
            call(side, op, &k);
            left_by(&mut || r = call(side, op, &k), &mut copy);
            assert!(r > 0, "{side} {op}: {r}");
            secrets.iter().map(|(_, s)| find(&copy, s)).collect()
        }).collect();
        for (i, (name, _)) in secrets.iter().enumerate() {
            let (b, r) = (got[0][i], got[1][i]);
            if b.1 + r.1 > 0 { println!("| {op} | {name} | {} / {} | {} / {} |", b.0, b.1, r.0, r.1) }
        }
        if got.iter().flatten().all(|x| x.1 == 0) { println!("| {op} | (none found) | 0 | 0 |") }
    }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, _] => taint(side, op),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}> 0 | secrets residue", OPS.join("|")),
    }
}
