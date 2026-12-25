//! What the compiled code does with secrets, looked at while it runs: the
//! seal harness's check (harness-seal/src/bin/secrets.rs) on these modules.
//!
//!   secrets taint <blood|rust> <operation>-<curve> <n>   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them. (n is not read.)
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there: what the wipes left.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use std::hint::black_box;
use vsh_shares::*;

const M: [u8; 3] = [1, 2, 3];
const X: &[u8] = b"context";
const OPS: [&str; 6] = ["random_scalar", "dkg_deal", "dkg_finalize", "reshare_deal", "reshare_finalize", "key_share_json"];

/// A 2-of-3 key generation and a reshare by 1 and 2, and what device 1 has.
struct Case {
    c: i64,
    random: Vec<u8>,
    /// Device 1's draws: the constant, the coefficient, the nonce.
    draws: [Vec<u8>; 3],
    dealings: Vec<u8>,
    mine: Vec<u8>,
    share: Vec<u8>,
    public: Vec<u8>,
    dealings2: Vec<u8>,
    mine2: Vec<u8>,
}

fn case(c: i64) -> Case {
    let mut r = Rng::new(0x5345_4352 + c as u64);
    let n = if c == 384 { 48 } else { 32 };
    let one = n + 1;
    let step = if c == 25519 { 64 } else { n };
    let draw = |r: &mut Rng| { let mut v = r.bytes(step); v[0] &= 0x7f; v };
    let join = |d: &[Vec<u8>], ids: usize| [&b"["[..], &d.iter().map(|d| d[ids * one..].to_vec()).collect::<Vec<_>>().join(&b','), b"]"].concat();
    let take = |d: &[Vec<u8>]| -> Vec<u8> { d.iter().zip(M).flat_map(|(d, i)| [&[i][..], &d[1..one]].concat()).collect() };
    let mut random = vec![];
    let mut dealt = vec![];
    for i in M {
        let s = [draw(&mut r), draw(&mut r), draw(&mut r)].concat();
        dealt.push(rust::dkg_deal(c, i, 2, X, &s, &M).0.unwrap());
        if i == 1 { random = s }
    }
    let draws = [0, 1, 2].map(|k| rust::random_scalar(c, &random[k * step..(k + 1) * step]).0.unwrap());
    let (dealings, mine) = (join(&dealt, 3), take(&dealt));
    let share = rust::dkg_finalize(c, 1, 2, None, &M, X, &dealings, &mine).unwrap();
    let other: Vec<u8> = dealt.iter().zip(M).flat_map(|(d, i)| [&[i][..], &d[one + 1..2 * one]].concat()).collect();
    let share2 = rust::dkg_finalize(c, 2, 2, None, &M, X, &dealings, &other).unwrap();
    let again: Vec<_> = [&share, &share2].iter().map(|k| rust::reshare_deal(c, k, &[1, 2], 2, &random, &M).0.unwrap()).collect();
    let v: serde_json::Value = serde_json::from_slice(&share).unwrap();
    Case { c, random, draws, public: serde_json::to_vec(&v["public"]).unwrap(), dealings2: join(&again, 3), mine2: take(&again), dealings, mine, share }
}

fn call(side: &str, op: &str, k: &Case) -> i64 {
    macro_rules! both { ($f:ident ( $($a:expr),* )) => { if side == "blood" { blood::$f($($a),*) } else { rust::$f($($a),*) } }; }
    let r: Out = match op {
        "random_scalar" => both!(random_scalar(k.c, &k.random)).0,
        "dkg_deal" => both!(dkg_deal(k.c, 1, 2, X, &k.random, &M)).0,
        "dkg_finalize" => both!(dkg_finalize(k.c, 1, 2, None, &M, X, &k.dealings, &k.mine)),
        "reshare_deal" => both!(reshare_deal(k.c, &k.share, &[1, 2], 2, &k.random, &M)).0,
        "reshare_finalize" => both!(reshare_finalize(k.c, 1, &k.public, &[1, 2], 2, &M, &k.dealings2, &k.mine2)),
        "key_share_json" => both!(json(k.c, 3, &k.share)),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    };
    match r { Ok(v) => black_box(v).len() as i64, Err(e) => e }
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

/// Marks the secrets of `op`, and only those: the random bytes, the shares
/// dealt to the device. (Not a key share's JSON: reading a text looks at
/// every character of it, in Rust too.)
fn taint(side: &str, name: &str) {
    let (op, c) = name.split_once('-').unwrap();
    let mut k = case(c.parse().unwrap());
    let one = k.mine.len() / 3;
    match op {
        "random_scalar" | "dkg_deal" | "reshare_deal" => secret(&k.random),
        "dkg_finalize" => k.mine.chunks(one).for_each(|s| secret(&s[1..])),
        "reshare_finalize" => k.mine2.chunks(one).for_each(|s| secret(&s[1..])),
        _ => {}
    }
    let k = black_box(&mut k);
    let r = call(side, op, k);
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {name}: {}", if black_box(r) >= 0 { "ran" } else { "REFUSED" });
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
    let c = k.c;
    let secret = |share: &[u8]| { let v: serde_json::Value = serde_json::from_slice(share).unwrap(); rust::group(c, 11, &serde_json::to_vec(&v["secret"]).unwrap(), &[]).unwrap() };
    let one = k.mine.len() / 3;
    let mut v = vec![];
    match op {
        "random_scalar" => forms(&mut v, c, "drawn scalar", &k.draws[0]),
        "dkg_deal" => {
            forms(&mut v, c, "constant", &k.draws[0]);
            forms(&mut v, c, "coefficient", &k.draws[1]);
            forms(&mut v, c, "nonce", &k.draws[2]);
        }
        "dkg_finalize" => {
            forms(&mut v, c, "a dealt share", &k.mine[1..one]);
            forms(&mut v, c, "the key share", &secret(&k.share));
        }
        "reshare_deal" => {
            forms(&mut v, c, "the key share", &secret(&k.share));
            forms(&mut v, c, "coefficient", &k.draws[0]);
        }
        "reshare_finalize" => {
            forms(&mut v, c, "a dealt share", &k.mine2[1..one]);
            let new = rust::reshare_finalize(c, 1, &k.public, &[1, 2], 2, &M, &k.dealings2, &k.mine2).unwrap();
            forms(&mut v, c, "the new key share", &secret(&new));
        }
        _ => forms(&mut v, c, "the key share", &secret(&k.share)),
    }
    v
}

fn residue() {
    let mut copy = vec![0u8; AREA];
    let k = case(384);
    // Controls: a secret left there is found, one wiped is not.
    for wiped in [false, true] {
        let mut leave = || {
            let mut a: [u8; 48] = k.draws[0].clone().try_into().unwrap();
            black_box(&mut a);
            if wiped { a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &k.draws[0]).0);
        assert_eq!(find(&copy, &k.draws[0]).0 == 0, wiped);
    }
    println!("\n| operation | secret | Blood: whole copies / words | Rust: whole copies / words |\n|---|---|---|---|");
    for c in [384, 256, 25519] {
        let k = case(c);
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
                if b.1 + r.1 > 0 { println!("| {op} {c} | {name} | {} / {} | {} / {} |", b.0, b.1, r.0, r.1) }
            }
            if got.iter().flatten().all(|x| x.1 == 0) { println!("| {op} {c} | (none found) | 0 | 0 |") }
        }
    }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, _] => taint(side, op),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}>-<curve> 0 | secrets residue", OPS.join("|")),
    }
}
