//! What the compiled code does with secrets, looked at while it runs: the
//! seal harness's check (harness-seal/src/bin/secrets.rs) on seal3.
//!
//!   secrets taint <blood|rust> <operation> <plaintext bytes>   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them, in every library on the way.
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use libcrux_ml_kem::mlkem768;
use p384::elliptic_curve::ff::PrimeField;
use p384::elliptic_curve::sec1::ToSec1Point;
use p384::{PublicKey, Scalar};
use sha2::{Digest, Sha256};
use std::hint::black_box;
use vs3_seal3::*;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

const AAD: &[u8] = b"known aad";
const OPS: [&str; 5] = ["random", "public", "seal", "seal_rejected", "open"];

/// Everything the operations take, and the secrets they are made of.
struct Case {
    /// The recipient's scalar and ML-KEM seed.
    parts: Vec<u8>,
    pk: Vec<u8>,
    /// What `HybridSecret::random` is given to make `parts`.
    made_of: Vec<u8>,
    /// The seal's scalar, and m.
    r: Vec<u8>,
    m: Vec<u8>,
    random: Vec<u8>,
    rejected: Vec<u8>,
    plain: Vec<u8>,
    sealed: Vec<u8>,
}

fn case(seed: u64, len: usize) -> Case {
    let mut rng = Rng::new(seed);
    let mut scalar = || {
        let mut s = rng.bytes(48);
        s[0] &= 0x7f;
        s
    };
    let (ec, r) = (scalar(), scalar());
    let kem = rng.bytes(64);
    let m = rng.bytes(32);
    let parts = [&ec[..], &kem].concat();
    let made_of = [&kem[..], &ec].concat();
    let pk = rust::public(&parts, false).unwrap();
    let random = [&r[..], &m].concat();
    let rejected = [&[0xff; 48][..], &r, &m].concat();
    let plain = rng.bytes(len);
    let sealed = rust::seal(&pk, AAD, &plain, &random).0.unwrap();
    Case { parts, pk, made_of, r, m, random, rejected, plain, sealed }
}

fn call(side: &str, op: &str, c: &Case) -> i64 {
    let blood = side == "blood";
    let r: Out = match op {
        "random" if blood => blood::random(&c.made_of).0,
        "random" => rust::random_public(&c.made_of).0,
        "public" if blood => blood::public(&c.parts, false),
        "public" => rust::public(&c.parts, false),
        "seal" if blood => blood::seal(&c.pk, AAD, &c.plain, &c.random).0,
        "seal" => rust::seal(&c.pk, AAD, &c.plain, &c.random).0,
        "seal_rejected" if blood => blood::seal(&c.pk, AAD, &c.plain, &c.rejected).0,
        "seal_rejected" => rust::seal(&c.pk, AAD, &c.plain, &c.rejected).0,
        "open" if blood => blood::open(&c.parts, AAD, &c.sealed),
        "open" => rust::open(&c.parts, AAD, &c.sealed),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    };
    match r {
        Ok(v) => black_box(v).len() as i64,
        Err(e) => e,
    }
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

/// Marks the secrets of `op`, and only those.
fn taint(side: &str, op: &str, len: usize) {
    let mut c = case(0x5345_4352, len);
    match op {
        "random" => secret(&c.made_of),
        "public" | "open" => secret(&c.parts),
        "seal" => {
            secret(&c.random);
            secret(&c.plain);
        }
        "seal_rejected" => secret(&c.rejected),
        _ => {}
    }
    let c = black_box(&mut c);
    // Whether it went well is not a secret (and is looked at by the caller).
    let r = call(side, op, c);
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {op} {len}: {}", if black_box(r) >= 0 { "ran" } else { "REFUSED" });
}

// --------------------------------------------------------------- residue

const AREA: usize = 768 * 1024;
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

fn hmac(key: &[u8], msg: &[u8]) -> Vec<u8> {
    let mut k = [0u8; 64];
    k[..key.len()].copy_from_slice(key);
    let inner = Sha256::new().chain_update(k.map(|b| b ^ 0x36)).chain_update(msg).finalize();
    Sha256::new().chain_update(k.map(|b| b ^ 0x5c)).chain_update(inner).finalize().to_vec()
}

type Limbs = [u64; 6];

fn limbs(b: &[u8]) -> Limbs {
    std::array::from_fn(|i| u64::from_be_bytes(b[40 - 8 * i..48 - 8 * i].try_into().unwrap()))
}

fn le(l: Limbs) -> Vec<u8> {
    l.iter().flat_map(|w| w.to_le_bytes()).collect()
}

/// x 2^384 mod m: Montgomery form.
fn mont(x: Limbs, m: Limbs) -> Limbs {
    let mut a = x;
    for _ in 0..384 {
        let top = a[5] >> 63;
        let d: Limbs = std::array::from_fn(|i| (a[i] << 1) | if i > 0 { a[i - 1] >> 63 } else { 0 });
        let (mut s, mut bw) = ([0u64; 6], false);
        for i in 0..6 {
            let (t, b1) = d[i].overflowing_sub(m[i]);
            let (t, b2) = t.overflowing_sub(bw as u64);
            s[i] = t;
            bw = b1 | b2;
        }
        a = if top == 1 || !bw { s } else { d };
    }
    a
}

/// p, the prime of P-384's field.
fn field() -> Limbs {
    [0x0000_0000_ffff_ffff, 0xffff_ffff_0000_0000, 0xffff_ffff_ffff_fffe, u64::MAX, u64::MAX, u64::MAX]
}

/// A number in the three forms the two sides hold it in.
fn forms(v: &mut Vec<(String, Vec<u8>)>, name: &str, be: &[u8], m: Limbs) {
    v.push((format!("{name}, bytes"), be.to_vec()));
    v.push((format!("{name}, limbs"), le(limbs(be))));
    v.push((format!("{name}, Montgomery"), le(mont(limbs(be), m))));
}

fn secrets_of(op: &str, c: &Case) -> Vec<(String, Vec<u8>)> {
    let n = limbs(&ORDER);
    let mut v = vec![];
    let own = |v: &mut Vec<(String, Vec<u8>)>| {
        forms(v, "recipient's scalar", &c.parts[..48], n);
        v.push(("ML-KEM seed d".into(), c.parts[48..80].to_vec()));
        v.push(("ML-KEM seed z".into(), c.parts[80..].to_vec()));
        let pair = mlkem768::generate_key_pair(c.parts[48..].try_into().unwrap());
        // As the core's stack_wipe.rs: pieces of the private key's secret part.
        for at in [0, 600, 1120] {
            v.push((format!("ML-KEM private key, 32 bytes at {at}"), pair.sk()[at..at + 32].to_vec()));
        }
    };
    if op == "open" || op == "public" || op == "random" {
        own(&mut v);
    }
    if op.starts_with("seal") {
        forms(&mut v, "ephemeral scalar", &c.r, n);
        v.push(("ML-KEM m".into(), c.m.clone()));
    }
    if op.starts_with("seal") || op == "open" {
        let k = Scalar::from_repr(<[u8; 48]>::try_from(&c.r[..]).unwrap().into()).unwrap();
        let to = PublicKey::from_sec1_bytes(&c.pk[..EC]).unwrap();
        let z = PublicKey::from_affine((to.to_projective() * k).to_affine()).unwrap();
        let long = z.to_sec1_point(false);
        forms(&mut v, "shared x", &long.as_bytes()[1..49], field());
        forms(&mut v, "shared y", &long.as_bytes()[49..97], field());
        let kem: [u8; EK] = c.pk[EC..].try_into().unwrap();
        let (ct, ss) = mlkem768::encapsulate(&mlkem768::MlKem768PublicKey::from(kem), c.m[..].try_into().unwrap());
        assert!(ct.as_slice()[..] == c.sealed[1 + EC..1 + EC + CT]);
        let prk = hmac(&[0; 32], &[z.to_sec1_point(true).as_bytes(), &ss].concat());
        let info = [b"vulti/seal/v3", &c.sealed[1..1 + EC + CT], &c.pk[..EC], &Sha256::digest(kem)[..], &[1]].concat();
        v.push(("ML-KEM shared secret".into(), ss.to_vec()));
        v.push(("cipher key".into(), hmac(&prk, &info)));
        v.push(("HKDF prk".into(), prk));
    }
    v
}

/// Whole copies; 8-byte words of it anywhere (a limb spilled alone); the
/// longest run of its bytes in one place (0 if under 8); and how many different bytes of it
/// can be put together from every run of 8 or more.
fn find(hay: &[u8], needle: &[u8]) -> (usize, usize, usize, usize) {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let words = hay.windows(8).filter(|w| needle.chunks(8).any(|c| c == *w)).count();
    let (n, mut longest, mut covered) = (needle.len(), 0, vec![false; needle.len()]);
    let mut run = vec![0usize; n + 1];
    for &h in hay {
        // run[j + 1]: how many bytes up to needle[j] match up to this byte.
        for j in (0..n).rev() {
            run[j + 1] = if needle[j] == h { run[j] + 1 } else { 0 };
            if run[j + 1] >= 8 {
                longest = longest.max(run[j + 1]);
                covered[j + 1 - run[j + 1]..=j].iter_mut().for_each(|c| *c = true);
            }
        }
    }
    (whole, words, longest, covered.iter().filter(|c| **c).count())
}

fn residue() {
    let c = case(0x5245_5349, 200);
    let mut copy = vec![0u8; AREA];
    // Controls: a secret left there is found, one wiped is not.
    for wiped in [false, true] {
        let mut leave = || {
            let mut a: [u8; 48] = c.r.clone().try_into().unwrap();
            black_box(&mut a);
            if wiped {
                a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) });
            }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &c.r).0);
        assert_eq!(find(&copy, &c.r).0 == 0, wiped);
    }
    println!("\n| operation | secret | Blood: whole copies / words; longest run, different bytes (runs of 8 or more) | Rust: the same |\n|---|---|---|---|");
    let (mut deep, mut depths) = (vec![], vec![]);
    heap::start();
    for op in OPS {
        let secrets = secrets_of(op, &c);
        let got: Vec<Vec<(usize, usize, usize, usize)>> = ["blood", "rust"]
            .iter()
            .map(|side| {
                let mut r = 0;
                // Twice: the first call of a thread sets things up.
                call(side, op, &c);
                left_by(&mut || r = call(side, op, &c), &mut copy);
                assert!(r > 0, "{side} {op}: {r}");
                let low = copy.iter().position(|b| *b != PATTERN).unwrap();
                // How far down each whole copy lies (its lowest byte), from
                // about where the call was made.
                for (name, s) in &secrets {
                    for (at, w) in copy.windows(s.len()).enumerate() {
                        if w == &s[..] { depths.push(format!("{side} {op}: {name}, {:.1} KiB", (AREA - at) as f64 / 1024.0)) }
                    }
                }
                assert!(low > 0, "{side} {op} used more stack than is looked at");
                deep.push(format!("{side} {op}: {} KiB", (AREA - low) / 1024));
                secrets.iter().map(|(_, s)| find(&copy, s)).collect()
            })
            .collect();
        for (i, (name, _)) in secrets.iter().enumerate() {
            let (b, r) = (got[0][i], got[1][i]);
            if b.1 + r.1 > 0 {
                println!("| {op} | {name} | {} / {}; {}, {} | {} / {}; {}, {} |", b.0, b.1, b.2, b.3, r.0, r.1, r.2, r.3);
            }
        }
        println!("| {op} | {} secrets looked for; found, Blood and Rust | {} | {} |", secrets.len(),
            got[0].iter().filter(|x| x.1 > 0).count(), got[1].iter().filter(|x| x.1 > 0).count());
    }
    println!("\nStack touched: {}", deep.join(", "));
    println!("Whole copies lie at: {}", if depths.is_empty() { "nowhere".into() } else { depths.join("; ") });
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, len] => taint(side, op, len.parse().unwrap()),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}> <bytes> | secrets residue", OPS.join("|")),
    }
}
