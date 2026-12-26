//! What the compiled code does with secrets, looked at while it runs.
//!
//!   secrets taint <blood|rust> <operation> <plaintext bytes>   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them, in every library on the way.
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there: what the wipes left.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use p256::elliptic_curve::ff::PrimeField;
use p256::elliptic_curve::sec1::ToSec1Point;
use p256::{PublicKey, Scalar};
use sha2::{Digest, Sha256};
use std::hint::black_box;
use vs_seal::*;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

const AAD: &[u8] = b"vulti/share/v1";
const OPS: [&str; 12] = [
    "seal", "seal_rejected", "open_secret", "open_x", "open_shared", "open_device", "public_of_secret", "random_scalar", "deal",
    "reshare_part", "sum", "interpolate",
];

/// Everything the operations take, and the secrets they are made of.
struct Case {
    sk: Vec<u8>,
    pk: Vec<u8>,
    k: Vec<u8>,
    random: Vec<u8>,
    rejected: Vec<u8>,
    plain: Vec<u8>,
    sealed: Vec<u8>,
    shared: Vec<u8>,
    x: Vec<u8>,
    shares: Vec<u8>,
    parts: Vec<u8>,
}

fn case(seed: u64, len: usize) -> Case {
    let mut rng = Rng::new(seed);
    let mut scalar = || {
        let mut s = rng.bytes(32);
        s[0] &= 0x7f;
        s
    };
    let (sk, k) = (scalar(), scalar());
    let mut random = k.clone();
    random.extend(scalar());
    let mut rejected = vec![0xffu8; 32];
    rejected.extend_from_slice(&k);
    let plain = rng.bytes(len);
    let pk = rust::public_of_secret(&sk).unwrap();
    let sealed = rust::seal(&pk, AAD, &plain, &random).0.unwrap();
    // k × the recipient: the secret of the seal, on both ends.
    let shared = rust::ecdh_point(&k, &pk).unwrap();
    let x = shared[1..].to_vec();
    let shares = rust::deal(&sk, 2, &[1, 2, 3], &random).0.unwrap();
    let parts = [&shares[1..33], &shares[34..66]].concat();
    Case { sk, pk, k, random, rejected, plain, sealed, shared, x, shares, parts }
}

fn call(side: &str, op: &str, c: &Case, ctx: u64) -> i64 {
    macro_rules! both {
        ($f:ident ( $($a:expr),* )) => { if side == "blood" { blood::$f($($a),*) } else { rust::$f($($a),*) } };
    }
    let r: Out = match op {
        "seal" => both!(seal(&c.pk, AAD, &c.plain, &c.random)).0,
        "seal_rejected" => both!(seal(&c.pk, AAD, &c.plain, &c.rejected)).0,
        "open_secret" => both!(open_secret(&c.sk, AAD, &c.sealed)),
        "open_x" => both!(open_x(&c.x, &c.pk, AAD, &c.sealed)),
        "open_shared" => both!(open_shared(&c.shared, &c.pk, AAD, &c.sealed)),
        "open_device" if side == "blood" => blood::open_device(ctx, &c.pk, AAD, &c.sealed),
        "open_device" => rust::open_device(ctx, &c.pk, 0, &c.sealed),
        "public_of_secret" => both!(public_of_secret(&c.sk)),
        "random_scalar" => both!(random_scalar(&c.random)).0,
        "deal" => both!(deal(&c.sk, 2, &[1, 2, 3], &c.random)).0,
        "reshare_part" => both!(reshare_part(1, &c.sk, &[1, 3], 2, &[1, 2, 4], &c.random)).0,
        "sum" => both!(sum(&c.parts)),
        "interpolate" => both!(interpolate(&c.shares[..66])),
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
    let ctx = host::add(host::Key::Lying(c.x.clone().try_into().unwrap()));
    match op {
        "seal" => {
            secret(&c.random);
            secret(&c.plain);
        }
        "seal_rejected" => secret(&c.rejected),
        "open_x" => secret(&c.x),
        // The parity and the x of the shared point.
        "open_shared" => secret(&c.shared),
        "open_device" => {
            // The device's answer.
            secret(&c.x);
            host::set(ctx, host::Key::Lying(c.x.clone().try_into().unwrap()));
        }
        "random_scalar" => secret(&c.random),
        "deal" | "reshare_part" => {
            secret(&c.random);
            secret(&c.sk);
        }
        "sum" => secret(&c.parts),
        "interpolate" => {
            secret(&c.shares[1..33]);
            secret(&c.shares[34..66]);
        }
        "open_secret" | "public_of_secret" => secret(&c.sk),
        _ => {}
    }
    let c = black_box(&mut c);
    // Whether it went well is not a secret (and is looked at by the caller).
    let r = call(side, op, c, ctx);
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {op} {len}: {}", if black_box(r) >= 0 { "ran" } else { "REFUSED" });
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

const P: [u64; 4] = [0xffff_ffff_ffff_ffff, 0x0000_0000_ffff_ffff, 0, 0xffff_ffff_0000_0001];

fn limbs(b: &[u8]) -> [u64; 4] {
    std::array::from_fn(|i| u64::from_be_bytes(b[24 - 8 * i..32 - 8 * i].try_into().unwrap()))
}

fn le(l: [u64; 4]) -> Vec<u8> {
    l.iter().flat_map(|w| w.to_le_bytes()).collect()
}

/// x 2^256 mod m: Montgomery form.
fn mont(x: [u64; 4], m: [u64; 4]) -> [u64; 4] {
    let mut a = x;
    for _ in 0..256 {
        let top = a[3] >> 63;
        let d: [u64; 4] = std::array::from_fn(|i| (a[i] << 1) | if i > 0 { a[i - 1] >> 63 } else { 0 });
        let (mut s, mut bw) = ([0u64; 4], false);
        for i in 0..4 {
            let (t, b1) = d[i].overflowing_sub(m[i]);
            let (t, b2) = t.overflowing_sub(bw as u64);
            s[i] = t;
            bw = b1 | b2;
        }
        a = if top == 1 || !bw { s } else { d };
    }
    a
}

fn hmac(key: &[u8], msg: &[u8]) -> Vec<u8> {
    let mut k = [0u8; 64];
    k[..key.len()].copy_from_slice(key);
    let inner = Sha256::new().chain_update(k.map(|b| b ^ 0x36)).chain_update(msg).finalize();
    Sha256::new().chain_update(k.map(|b| b ^ 0x5c)).chain_update(inner).finalize().to_vec()
}

/// A number in the three forms the two sides hold it in.
fn forms(v: &mut Vec<(String, Vec<u8>)>, name: &str, be: &[u8], m: [u64; 4]) {
    v.push((format!("{name}, bytes"), be.to_vec()));
    v.push((format!("{name}, limbs"), le(limbs(be))));
    v.push((format!("{name}, Montgomery"), le(mont(limbs(be), m))));
}

fn secrets_of(op: &str, c: &Case) -> Vec<(String, Vec<u8>)> {
    let n = limbs(&ORDER);
    let mut v = Vec::new();
    match op {
        "seal" | "seal_rejected" => forms(&mut v, "ephemeral scalar", &c.k, n),
        "open_secret" | "public_of_secret" => forms(&mut v, "private scalar", &c.sk, n),
        "random_scalar" => forms(&mut v, "drawn scalar", &c.k, n),
        "deal" => {
            forms(&mut v, "k", &c.sk, n);
            forms(&mut v, "coefficient", &c.k, n);
        }
        "reshare_part" => {
            forms(&mut v, "k_me", &c.sk, n);
            forms(&mut v, "coefficient", &c.k, n);
        }
        "sum" => {
            forms(&mut v, "a part", &c.parts[..32], n);
            forms(&mut v, "the sum", &rust::sum(&c.parts).unwrap(), n);
        }
        "interpolate" => {
            forms(&mut v, "a share", &c.shares[1..33], n);
            forms(&mut v, "k", &c.sk, n);
        }
        _ => {}
    }
    if op.starts_with("seal") || op.starts_with("open") {
        let long = PublicKey::from_sec1_bytes(&c.shared).unwrap().to_sec1_point(false);
        forms(&mut v, "shared x", &long.as_bytes()[1..33], P);
        forms(&mut v, "shared y", &long.as_bytes()[33..65], P);
        let ikm = [&c.shared[..], &c.sealed[..33], &c.pk[..]].concat();
        let prk = hmac(&[0; 32], &ikm);
        v.push(("cipher key".into(), hmac(&prk, b"vulti/seal/v1\x01")));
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
    assert_eq!(Option::<Scalar>::from(Scalar::from_repr(c.k.clone().try_into().map(|a: [u8; 32]| a.into()).unwrap())).is_some(), true);
    // Montgomery form checked against what the point arithmetic would hold: 1.
    let one = mont([1, 0, 0, 0], P);
    assert_eq!(one, [1, 0xffff_ffff_0000_0000, 0xffff_ffff_ffff_ffff, 0xffff_fffe]);
    let ctx = host::add(host::Key::Lying(c.x.clone().try_into().unwrap()));
    let mut copy = vec![0u8; AREA];

    // Controls: a secret left there is found, one wiped is not.
    for wiped in [false, true] {
        let mut leave = || {
            let mut a: [u8; 32] = c.k.clone().try_into().unwrap();
            black_box(&mut a);
            if wiped {
                a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) });
            }
        };
        left_by(&mut leave, &mut copy);
        let used = copy.iter().filter(|b| **b != PATTERN).count();
        println!("control, {}: {} whole copies ({used} bytes of stack changed)", if wiped { "wiped" } else { "left" }, find(&copy, &c.k).0);
        assert_eq!(find(&copy, &c.k).0 == 0, wiped);
    }
    println!("\n| operation | secret | Blood: whole copies / words; longest run, different bytes (runs of 8 or more) | Rust: the same |\n|---|---|---|---|");
    heap::start();
    for op in OPS {
        let secrets = secrets_of(op, &c);
        let got: Vec<Vec<(usize, usize, usize, usize)>> = ["blood", "rust"]
            .iter()
            .map(|side| {
                let mut r = 0;
                left_by(&mut || r = call(side, op, &c, ctx), &mut copy);
                assert!(r > 0, "{side} {op}: {r}");
                secrets.iter().map(|(_, s)| find(&copy, s)).collect()
            })
            .collect();
        for (i, (name, _)) in secrets.iter().enumerate() {
            let (b, r) = (got[0][i], got[1][i]);
            if b.1 + r.1 > 0 {
                println!("| {op} | {name} | {} / {}; {}, {} | {} / {}; {}, {} |", b.0, b.1, b.2, b.3, r.0, r.1, r.2, r.3);
            }
        }
        if got.iter().flatten().all(|x| x.1 == 0) {
            println!("| {op} | (none found) | 0 | 0 |");
        }
    }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, len] => taint(side, op, len.parse().unwrap()),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}> <bytes> | secrets residue", OPS.join("|")),
    }
}
