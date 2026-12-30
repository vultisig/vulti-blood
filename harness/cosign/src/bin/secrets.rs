//! What the compiled code does with secrets, looked at while it runs: the
//! seal harness's check (harness-seal/src/bin/secrets.rs) on this module.
//!
//!   secrets taint <blood|rust> <operation> 0   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them. The shares cross as JSON and are NOT marked:
//!       reading a text looks at every character, and all after it is then
//!       "undefined" too, on both sides.
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there: what the wipes left. Counted
//!       three ways, over CASES different sets of secrets: whole copies, the
//!       longest run of a secret in one place, and how many different bytes
//!       of it can be put together from every run of 8 bytes or more.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use std::hint::black_box;
use vco_cosign::*;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

const OPS: [&str; 6] = ["enroll_part", "enroll_part, higher id", "enroll_finish", "seal_part", "open_part", "prove_holds"];

struct Case { share: Vec<u8>, other: Vec<u8>, part2: Vec<u8>, seed: [u8; 32], public: Vec<u8>, parts: Vec<u8>, part: Vec<u8>, key: Vec<u8>, ctx: u64, random: Vec<u8>, sealed: Vec<u8> }

fn case(n: u64) -> Case {
    let mut r = Rng::new(0x5345_4352 + n);
    let mut s: Vec<serde_json::Value> = shares(&mut r, 384).iter().map(|s| value(s)).collect();
    for s in &mut s { s["pq"] = value(&rust::group(256, 10, &draw(&mut r, 256), &[]).unwrap()) }
    let seed: [u8; 32] = r.bytes(32).try_into().unwrap();
    let s: Vec<Vec<u8>> = s.iter().map(bytes).collect();
    let parts: Vec<Vec<u8>> = s[..2].iter().map(|s| rust::enroll_part(s, &[1, 2], 6, &seed).unwrap()).collect();
    let device = draw(&mut r, 256);
    let key = rust::group(256, 6, &device, &[]).unwrap();
    let ctx = host::add(host::Key::Software(device.try_into().unwrap()));
    let random = draw(&mut r, 384);
    let sealed = rust::seal_part(&parts[0], &key, &random).0.unwrap();
    Case { public: bytes(&value(&s[0])["public"]), share: s[0].clone(), other: s[1].clone(), part2: parts[1].clone(), seed, part: parts[0].clone(), parts: [&b"["[..], &parts.join(&b','), b"]"].concat(), key, ctx, random, sealed }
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

fn call(side: &str, op: &str, k: &Case) -> i64 {
    macro_rules! both { ($f:ident ( $($a:expr),* )) => { if side == "blood" { blood::$f($($a),*) } else { rust::$f($($a),*) } }; }
    let r: Out = match op {
        "enroll_part" => both!(enroll_part(&k.share, &[1, 2], 6, &k.seed)),
        "enroll_part, higher id" => both!(enroll_part(&k.other, &[1, 2], 6, &k.seed)),
        "enroll_finish" => both!(enroll_finish(6, &k.public, &k.parts)),
        "seal_part" => both!(seal_part(&k.part, &k.key, &k.random)).0,
        "open_part" => both!(open_part(k.ctx, &k.key, &k.sealed)),
        "prove_holds" => both!(prove_holds(&k.share, b"context", &k.random)).0,
        _ => panic!("no operation {op}"),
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

/// Marks the secrets of `op`, and only those. (`enroll_finish` has
/// none that is not JSON; of `open_part` the device's answer is what
/// blood/seal's own check marks.)
fn taint(side: &str, op: &str) {
    let mut k = case(0);
    match op {
        "enroll_part" | "enroll_part, higher id" => secret(&k.seed),
        "seal_part" => secret(&k.random),
        "prove_holds" => secret(&k.random),
        _ => {}
    }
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

/// a - b, and a times or over a power of two, mod n, in the core's own
/// arithmetic; scalars as the curve writes them.
fn sums(c: i64, a: &[u8], minus: Option<&[u8]>, twos: i32) -> Vec<u8> {
    use p256::elliptic_curve::ff::PrimeField;
    fn of<S: PrimeField>(a: &[u8], minus: Option<&[u8]>, twos: i32) -> Vec<u8> {
        let read = |b: &[u8]| {
            let mut r = S::Repr::default();
            r.as_mut().copy_from_slice(b);
            S::from_repr(r).unwrap()
        };
        let mut x = read(a);
        if let Some(b) = minus { x -= read(b) }
        for _ in 0..twos { x = x.double() }
        for _ in twos..0 { x *= S::TWO_INV }
        x.to_repr().as_ref().to_vec()
    }
    match c {
        256 => of::<p256::Scalar>(a, minus, twos),
        384 => of::<p384::Scalar>(a, minus, twos),
        _ => of::<curve25519_dalek::Scalar>(a, minus, twos),
    }
}
fn less(c: i64, a: &[u8], b: &[u8]) -> Vec<u8> { sums(c, a, Some(b), 0) }

/// A little-endian number as five words of 52 bits: how curve25519-dalek
/// holds a scalar while it multiplies.
fn words52(b: &[u8]) -> Vec<u8> {
    let bit = |i: usize| b.get(i / 8).map_or(0, |x| (x >> (i % 8) & 1) as u64);
    (0..5).flat_map(|w| (0..52).fold(0u64, |a, i| a | bit(52 * w + i) << i).to_le_bytes()).collect()
}

/// The forms either side holds a scalar in. "Montgomery" is x R mod n, as
/// the limbs lie in memory: how Blood's and the RustCrypto scalars are held.
/// (Ed25519's are held as they are, but multiplied in that form.)
fn forms(v: &mut Vec<(String, Vec<u8>)>, c: i64, name: &str, b: &[u8]) {
    let back = |b: Vec<u8>| -> Vec<u8> { b.into_iter().rev().collect() };
    v.push((format!("{name}, bytes"), b.to_vec()));
    if c == 25519 {
        v.push((format!("{name}, Montgomery"), sums(c, b, None, 256)));
        v.push((format!("{name}, 52-bit words"), words52(b)));
        v.push((format!("{name} / 2^260, 52-bit words"), words52(&sums(c, b, None, -260))));
    } else {
        v.push((format!("{name}, limbs"), back(b.to_vec())));
        v.push((format!("{name}, Montgomery"), back(sums(c, b, None, c as i32))));
    }
}

/// The x of scalar times point, P-256.
fn agreed(key: &[u8], scalar: &[u8]) -> [u8; 32] {
    use p256::elliptic_curve::{ff::PrimeField, sec1::ToSec1Point};
    let s = p256::Scalar::from_repr(<[u8; 32]>::try_from(scalar).unwrap().into()).unwrap();
    let p = p256::ProjectivePoint::from(*p256::PublicKey::from_sec1_bytes(key).unwrap().as_affine()) * s;
    p.to_affine().to_sec1_point(false).as_bytes()[1..33].try_into().unwrap()
}
/// x 2^256 mod the field's p, big-endian.
fn mont_p256(mut x: [u8; 32]) -> [u8; 32] {
    let p: [u8; 32] = unhex("ffffffff00000001000000000000000000000000ffffffffffffffffffffffff").try_into().unwrap();
    for _ in 0..256 {
        let over = x[0] >> 7;
        let mut d = [0u8; 32];
        for i in 0..32 { d[i] = x[i] << 1 | x.get(i + 1).map_or(0, |b| b >> 7) }
        if over == 1 || d >= p {
            let mut borrow = 0i16;
            for i in (0..32).rev() {
                let t = d[i] as i16 - p[i] as i16 - borrow;
                borrow = (t < 0) as i16;
                d[i] = t as u8;
            }
        }
        x = d;
    }
    x
}

fn secrets_of(op: &str, k: &Case) -> Vec<(String, Vec<u8>)> {
    let mut v = vec![];
    match op {
        "enroll_part" | "enroll_part, higher id" => {
            let low = op == "enroll_part";
            let (share, part) = if low { (&k.share, &k.part) } else { (&k.other, &k.part2) };
            forms(&mut v, 384, "the key share", &scalar_of(384, share, "secret"));
            forms(&mut v, 256, "its share of k", &scalar_of(256, share, "pq"));
            for (c, x, name, times, tag) in [
                (384, "x", "the mask of x", "Lagrange x key share", b"vulti/cosign-mask/x/v1"),
                (256, "k", "the mask of k", "Lagrange x share of k", b"vulti/cosign-mask/k/v1"),
            ] {
                let parts = [&32u32.to_le_bytes()[..], &k.seed, &1u32.to_le_bytes(), &[6]].concat();
                let m = rust::group(c, 5, tag, &parts).unwrap();
                let minus = less(c, &less(c, &m, &m), &m);
                forms(&mut v, c, name, &m);
                forms(&mut v, c, &format!("minus {name}"), &minus);
                // The part is Lagrange x share + mask (- mask for the higher id).
                let p = scalar_of(c, part, x);
                forms(&mut v, c, times, &less(c, &p, if low { &m } else { &minus }));
                forms(&mut v, c, &format!("{x} of the part (the answer)"), &p);
            }
            v.push(("the seed".into(), k.seed.to_vec()));
        }
        "enroll_finish" => {
            let new = rust::enroll_finish(6, &k.public, &k.parts).unwrap();
            forms(&mut v, 384, "the new share", &scalar_of(384, &new, "secret"));
            forms(&mut v, 256, "its share of k", &scalar_of(256, &new, "pq"));
            for (name, p) in [("first", &k.part), ("second", &k.part2)] {
                forms(&mut v, 384, &format!("x of the {name} part"), &scalar_of(384, p, "x"));
                forms(&mut v, 256, &format!("k of the {name} part"), &scalar_of(256, p, "k"));
            }
        }
        "seal_part" | "open_part" => {
            forms(&mut v, 384, "x of the part", &scalar_of(384, &k.part, "x"));
            forms(&mut v, 256, "k of the part", &scalar_of(256, &k.part, "k"));
            v.push(("the part's text".into(), k.part.clone()));
            if op == "seal_part" { forms(&mut v, 256, "ephemeral scalar", &k.random[..32]) }
            // Ephemeral scalar x device key: what the two agree on.
            let x = agreed(&k.key, &k.random[..32]);
            v.push(("the agreed x, bytes".into(), x.to_vec()));
            v.push(("the agreed x, limbs".into(), x.iter().rev().copied().collect()));
            v.push(("the agreed x, Montgomery".into(), mont_p256(x).iter().rev().copied().collect()));
        }
        _ => {
            forms(&mut v, 384, "the key share", &scalar_of(384, &k.share, "secret"));
            forms(&mut v, 384, "the proof's nonce", &k.random);
            // s = nonce + challenge x share, and s is in the answer.
            let proof = rust::prove_holds(&k.share, b"context", &k.random).0.unwrap();
            forms(&mut v, 384, "challenge x share", &less(384, &scalar_of(384, &proof, "s"), &k.random));
        }
    }
    v
}

const CASES: u64 = 10;

fn residue() {
    let mut copy = vec![0u8; AREA];
    // Controls: a secret left there is found, half of one is found as half,
    // one wiped is not found.
    let c = in_range_bytes();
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
    // And the forms: there and back again, and 1 written each way.
    let mut one = [0u8; 32];
    one[0] = 1;
    assert_eq!(sums(25519, &sums(25519, &one, None, -260), None, 260), one);
    assert_eq!(words52(&[0xff; 32])[24..], [&[0xff; 6][..], &[0x0f, 0], &[0xff; 6], &[0, 0]].concat());
    one.reverse();
    assert_eq!(mont_p256(one).to_vec(), unhex("00000000fffffffeffffffffffffffffffffffff000000000000000000000001"));
    println!("\n{CASES} sets of secrets; a-b: the fewest and the most seen.\n");
    println!("| operation | secret | its bytes | Blood: whole copies | longest run | different bytes | Rust: whole copies | longest run | different bytes |\n|---|---|---|---|---|---|---|---|---|");
    heap::start();
    for op in OPS {
        // By secret, then side: the least and the most of each count.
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
        let mut none = true;
        for (name, len, got) in &rows {
            if got.iter().flatten().all(|m| m.1 == 0) { continue }
            none = false;
            let cells: Vec<String> = got.iter().flatten().map(|m| if m.0 == m.1 { m.0.to_string() } else { format!("{}-{}", m.0, m.1) }).collect();
            println!("| {op} | {name} | {len} | {} |", cells.join(" | "));
        }
        if none { println!("| {op} | (none found) | | 0 | 0 | 0 | 0 | 0 | 0 |") }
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
