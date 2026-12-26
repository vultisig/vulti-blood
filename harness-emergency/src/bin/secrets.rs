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

#[path = "../../../harness-ct/heap.rs"]
mod heap;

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

fn case(n: u64) -> Case {
    let mut r = Rng::for_case(0x5345_4352, 1 + n);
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
    let mut k = case(0);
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
    if heap::instead(copy) { return }
    // Dead stack of this thread, painted above; nothing between runs there.
    unsafe { std::ptr::copy_nonoverlapping((top - AREA + PAD) as *const u8, copy.as_mut_ptr(), copy.len()) };
}

/// Whole copies; the longest run of `needle` in one place; how many of its
/// different bytes lie in runs of 8 or more, all places together.
fn find(hay: &[u8], needle: &[u8]) -> [usize; 3] {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let (mut longest, mut seen) = (0, vec![false; needle.len()]);
    for i in 0..hay.len() - 7 {
        for at in 0..needle.len() - 7 {
            if hay[i..i + 8] != needle[at..at + 8] { continue }
            let n = hay[i..].iter().zip(&needle[at..]).take_while(|(x, y)| x == y).count();
            longest = longest.max(n);
            seen[at..at + n].fill(true);
        }
    }
    [whole, longest, seen.iter().filter(|x| **x).count()]
}

/// A little-endian number as five words of 52 bits: how curve25519-dalek
/// holds a scalar while it multiplies.
fn words52(b: &[u8]) -> Vec<u8> {
    let bit = |i: usize| b.get(i / 8).map_or(0, |x| (x >> (i % 8) & 1) as u64);
    (0..5).flat_map(|w| (0..52).fold(0u64, |a, i| a | bit(52 * w + i) << i).to_le_bytes()).collect()
}

/// The signing root's share times 2^`twos`: how curve25519-dalek holds one
/// between two multiplications (2^256 Blood's, 2^-260 the Rust's).
fn root_times(b: &[u8], twos: i32) -> Vec<u8> {
    let mut x = curve25519_dalek::Scalar::from_canonical_bytes(b.try_into().unwrap()).unwrap();
    let half = (curve25519_dalek::Scalar::ONE + curve25519_dalek::Scalar::ONE).invert();
    for _ in 0..twos { x += x }
    for _ in twos..0 { x *= half }
    x.to_bytes().to_vec()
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
        v.push(("root, Montgomery".into(), root_times(s, 256)));
        v.push(("root, 52-bit words".into(), words52(s)));
        v.push(("root / 2^260, 52-bit words".into(), words52(&root_times(s, -260))));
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

const CASES: u64 = 10;

fn residue() {
    let mut copy = vec![0u8; AREA];
    // Controls: a secret left there is found, half of one is found as half,
    // one wiped is not found.
    let c = case(0).body5[4..52].to_vec();
    for (name, keep, want) in [("left", 48, [1, 48, 48]), ("half wiped", 24, [0, 24, 24]), ("wiped", 0, [0, 0, 0])] {
        let mut leave = || {
            // A byte at a time and in place, so that this is the only copy.
            let mut a = [0u8; 48];
            for (a, c) in a.iter_mut().zip(&c) { unsafe { std::ptr::write_volatile(a, std::ptr::read_volatile(c)) } }
            black_box(&mut a);
            a[keep..].iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) });
        };
        left_by(&mut leave, &mut copy);
        let got = find(&copy, &c);
        println!("control, {name}: whole copies, longest run, different bytes: {got:?}");
        assert_eq!(got, want);
    }
    println!("\n{CASES} sets of secrets; a-b: the fewest and the most seen.\n");
    println!("| Operation | Secret | its bytes | Blood: whole copies | longest run | different bytes | Rust: whole copies | longest run | different bytes |\n|---|---|--:|--:|--:|--:|--:|--:|--:|");
    let mut none = vec![];
    heap::start();
    for op in OPS {
        let mut rows: Vec<(String, usize, [[(usize, usize); 3]; 2])> = vec![];
        for n in 0..CASES {
            let k = case(n);
            let secrets = secrets_of(op, &k);
            if n == 0 { rows = secrets.iter().map(|(name, s)| (name.clone(), s.len(), [[(usize::MAX, 0); 3]; 2])).collect() }
            for (side, name) in ["blood", "rust"].iter().enumerate() {
                let mut r = 0;
                // Twice: the first call of a thread sets things up.
                call(name, op, &k);
                left_by(&mut || r = call(name, op, &k), &mut copy);
                assert!(r > 0, "{name} {op}: {r}");
                for (row, (_, s)) in rows.iter_mut().zip(&secrets) {
                    for (m, x) in row.2[side].iter_mut().zip(find(&copy, s)) { *m = (m.0.min(x), m.1.max(x)) }
                }
            }
        }
        for (name, len, sides) in rows {
            if sides.iter().flatten().all(|m| m.1 == 0) { none.push(format!("{op}: {name}")); continue }
            let text = |(a, b): (usize, usize)| if a == b { a.to_string() } else { format!("{a}-{b}") };
            println!("| {op} | {name} | {len} | {} |", sides.iter().flatten().map(|m| text(*m)).collect::<Vec<_>>().join(" | "));
        }
    }
    println!("\nLooked for and not found on either side: {}.", none.join("; "));
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, _] => taint(side, op),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}> 0 | secrets residue", OPS.join("|")),
    }
}
