//! What the compiled code does with secrets, looked at while it runs: the
//! seal harness's check (harness-seal/src/bin/secrets.rs) on this module.
//!
//!   secrets taint <blood|rust> <operation> 0   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them. The digits of a share in its JSON are marked
//!       too: reading a text looks at every character, so the reader's own
//!       places are expected, on both sides.
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there: what the wipes left.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use std::hint::black_box;
use vun_unlock::*;

const OPS: [&str; 3] = ["partial_unlock-384", "partial_unlock-256", "partial_unlock-25519"];

struct One { c: i64, random: Vec<u8>, nonce: Vec<u8>, share: Vec<u8>, ephemeral: Vec<u8> }
struct Case(Vec<One>);
fn one<'a>(k: &'a Case, op: &str) -> &'a One { let c: i64 = op.split_once('-').unwrap().1.parse().unwrap(); k.0.iter().find(|x| x.c == c).unwrap() }

fn case() -> Case {
    Case([384, 256, 25519].iter().map(|&c| {
        let mut r = Rng::new(0x5345_4352 + c as u64);
        let mut random = draw(&mut r, c);
        if c == 25519 { random.extend(r.bytes(32)) }
        // The nonce as either side draws it: the proof's A1 is not needed.
        let nonce = if c == 25519 { curve25519_dalek::Scalar::from_bytes_mod_order_wide(&random.clone().try_into().unwrap()).to_bytes().to_vec() } else { random.clone() };
        let ephemeral = rust::group(c, 8, &rust::group(c, 6, &draw(&mut r, c), &[]).unwrap(), &[]).unwrap();
        One { c, random, nonce, share: shares(&mut r, c).remove(0), ephemeral }
    }).collect())
}

fn bytes(v: &serde_json::Value) -> Vec<u8> { serde_json::to_vec(v).unwrap() }
fn value(b: &[u8]) -> serde_json::Value { serde_json::from_slice(b).unwrap() }

/// A scalar in range, below 2^(8 n - 1).
fn draw(r: &mut Rng, c: i64) -> Vec<u8> {
    let mut v = r.bytes(if c == 384 { 48 } else { 32 });
    if c == 25519 { v[31] &= 0x0f } else { v[0] &= 0x7f }
    v
}

/// The three devices' shares of a 2-of-3 key.
fn shares(r: &mut Rng, c: i64) -> Vec<Vec<u8>> {
    let one = if c == 384 { 49 } else { 33 };
    let d: Vec<Vec<u8>> = (1..=3).map(|m| rust::dkg_deal(c, m, 2, b"x", &r.bytes(512), &[1, 2, 3]).0.unwrap()).collect();
    let j = [&b"["[..], &d.iter().map(|d| d[3 * one..].to_vec()).collect::<Vec<_>>().join(&b','), b"]"].concat();
    (0..3).map(|k| {
        let mine: Vec<u8> = d.iter().zip(1u8..).flat_map(|(d, i)| [&[i][..], &d[k * one + 1..(k + 1) * one]].concat()).collect();
        rust::dkg_finalize(c, k as u8 + 1, 2, None, &[1, 2, 3], b"x", &j, &mine).unwrap()
    }).collect()
}
fn scalar_of(c: i64, share: &[u8], field: &str) -> Vec<u8> { rust::group(c, 11, &bytes(&value(share)[field]), &[]).unwrap() }

/// Marks the digits of `field` in a JSON text.
fn secret_digits(text: &[u8], field: &str) {
    let name = format!("\"{field}\":");
    let from = text.windows(name.len()).position(|w| w == name.as_bytes()).unwrap() + name.len() + 1;
    let to = from + text[from..].iter().position(|c| *c == b'"' || *c == b']').unwrap();
    secret(&text[from..to]);
}

fn call(side: &str, op: &str, k: &Case) -> i64 {
    let k = one(k, op);
    let r = if side == "blood" { blood::partial(k.c, &k.share, &k.ephemeral, &k.random) } else { rust::partial(k.c, &k.share, &k.ephemeral, &k.random) };
    match r.0 { Ok(v) => black_box(v).len() as i64, Err(e) => e }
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

/// Marks the random bytes and the share, and only those.
fn taint(side: &str, op: &str) {
    let mut k = case();
    secret(&one(&k, op).random);
    secret_digits(&one(&k, op).share, "secret");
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

/// x R mod n in the core's own arithmetic, as the limbs lie in memory: the
/// Montgomery form Blood's scalars have. (Ed25519's are held as they are, but
/// multiplied in that form.)
fn mont(c: i64, b: &[u8]) -> Vec<u8> {
    use p256::elliptic_curve::ff::PrimeField;
    fn of<S: PrimeField>(b: &[u8], bits: usize) -> Vec<u8> {
        let mut r = S::Repr::default();
        r.as_mut().copy_from_slice(b);
        let mut x = S::from_repr(r).unwrap();
        for _ in 0..bits { x = x.double() }
        x.to_repr().as_ref().to_vec()
    }
    match c {
        256 => { let mut v = of::<p256::Scalar>(b, 256); v.reverse(); v }
        384 => { let mut v = of::<p384::Scalar>(b, 384); v.reverse(); v }
        _ => of::<curve25519_dalek::Scalar>(b, 256),
    }
}

fn forms(v: &mut Vec<(String, Vec<u8>)>, c: i64, name: &str, b: &[u8]) {
    v.push((format!("{name}, bytes"), b.to_vec()));
    if c != 25519 { v.push((format!("{name}, limbs"), b.iter().rev().copied().collect())) }
    v.push((format!("{name}, Montgomery"), mont(c, b)));
}

fn secrets_of(op: &str, k: &Case) -> Vec<(String, Vec<u8>)> {
    let k = one(k, op);
    let mut v = vec![];
    forms(&mut v, k.c, "the key share", &scalar_of(k.c, &k.share, "secret"));
    forms(&mut v, k.c, "the proof's nonce", &k.nonce);
    v
}

fn residue() {
    let mut copy = vec![0u8; AREA];
    let k = case();
    // Controls: a secret left there is found, one wiped is not.
    let c = in_range_bytes();
    for wiped in [false, true] {
        let mut leave = || {
            let mut a: [u8; 48] = c.clone().try_into().unwrap();
            black_box(&mut a);
            if wiped { a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &c).0);
        assert_eq!(find(&copy, &c).0 == 0, wiped);
    }
    println!("\n| operation | secret | Blood: whole copies / words | Rust: whole copies / words |\n|---|---|---|---|");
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
fn in_range_bytes() -> Vec<u8> { Rng::new(77).bytes(48) }

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, _] => taint(side, op),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}> 0 | secrets residue", OPS.join("|")),
    }
}
