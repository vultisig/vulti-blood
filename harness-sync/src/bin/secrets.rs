//! What the compiled code does with secrets, looked at while it runs (the
//! checks of harness-vault, for a sync), as harness-ct's tools ask for it:
//!
//!   secrets list
//!   secrets taint <blood|rust> <operation>   under valgrind (../harness-ct/tools/taint.py)
//!       The session's m and k are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them: every key of the session.
//!   secrets plain <blood|rust> <operation>   the same, nothing marked (static_x86.py)
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern and
//!       looks for its secrets there: what the wipes left. Counted three ways:
//!       whole copies, the longest run of a secret's bytes, and how many of its
//!       bytes there are in all such runs.
//!
//! Nothing here prints a secret: only names and counts.

use p384::elliptic_curve::PrimeField;
use std::hint::black_box;
use vulti_core::sync::{Resolution, VaultLog};
use vulti_core::vault::{Entry, VaultPublic};
use vy_sync::sessions::{self, Op};
use vy_sync::*;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

/// The passwords of the case, 32 bytes each, by what becomes of them.
const PASSWORDS: [(&str, &str); 5] = [
    ("password that stays", "correct horse battery staple, 32"),
    ("password that lost", "the older one of two for a login"),
    ("password taken in", "a locked save for a new login, 3"),
    ("password that waits", "a locked save for a known login!"),
    ("notes that merge", "a line of notes, in one version."),
];

struct Case {
    v: Vault,
    setup: Setup,
    at: Rng,
    log: VaultLog,
    held: String,
    rng: Rng,
}

fn case() -> Case {
    let mut rng = Rng::for_case(0x5345_4352, 2);
    let r = &mut rng;
    let setup = Setup::new(r);
    let at = r.clone();
    let v = Vault::create(setup.group(), &setup.k, r);
    let login = |id: &str, host: &str, which: usize, at: u64| Entry {
        id: id.into(),
        host: host.into(),
        username: "jo".into(),
        password: PASSWORDS[which].1.into(),
        created_at: 5,
        updated_at: at,
        ..Entry::default()
    };
    let mut log = VaultLog::default();
    let noted = Entry { notes: PASSWORDS[4].1.into(), ..login("a", "x.com", 1, 8) };
    for e in [noted, login("a", "x.com", 0, 9)] {
        log.add(&v.session.seal_entry(&v.public, &e, r).unwrap());
    }
    log.add(&v.public.seal_entry(&login("s", "new.org", 2, 9), r).unwrap());
    let held = v.public.seal_entry(&login("t", "x.com", 3, 9), r).unwrap();
    log.add(&held);
    log.add(b"junk");
    Case { held: logs::id_of(&held), v, setup, at, log, rng }
}

/// `empty_log` is a reconcile with nothing to read or write: on Blood's side,
/// what the harness's making of the session leaves (seam.blood).
const OPS: [&str; 4] = ["empty_log", "reconcile", "resolve_update", "resolve_new"];

fn op_of(op: &str, c: &Case) -> Op {
    match op {
        "reconcile" | "empty_log" => Op::Reconcile,
        "resolve_update" => Op::Resolve(c.held.clone(), Resolution::Update { entry_id: "a".into() }),
        "resolve_new" => Op::Resolve(c.held.clone(), Resolution::AddAsNew),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    }
}

fn log_of(op: &str, c: &Case) -> VaultLog {
    if op == "empty_log" { VaultLog::default() } else { c.log.clone() }
}

fn blood_does(op: &str, c: &Case, s: &[u8]) -> bool {
    let (vault, log) = (c.v.json(), log_json(&log_of(op, c)));
    sessions::blood(s, &vault, &log, false, &op_of(op, c), 20, &mut c.rng.clone()).code == 1
}

/// The same by a real session that has read nothing.
fn rust_does(op: &str, c: &Case, u: &vulti_core::vault::UnlockedVault) -> bool {
    let mut log = log_of(op, c);
    black_box(sessions::rust(u, &c.v.public, &mut log, &op_of(op, c), 20, &mut c.rng.clone())).is_ok()
}

/// What static_x86.py watches: the operation alone.
#[no_mangle]
#[inline(never)]
pub fn vct_watched(f: &mut dyn FnMut()) {
    f();
    black_box(());
}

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

fn once(side: &str, op: &str, mark: bool) {
    let c = case();
    let mut s = c.v.secret();
    let mut ok = false;
    if side == "blood" {
        if mark {
            // VG_USERREQ__MAKE_MEM_UNDEFINED
            request(0x4d43_0001, s.as_ptr(), s.len());
        }
        let s = black_box(&mut s);
        vct_watched(&mut || ok = blood_does(op, &c, s));
    } else {
        // Rust's session comes from a generator that gives the marked `m`; so
        // its keys are made in the run too, as Blood's are.
        assert!(!mark, "the Rust side is not marked: its session cannot be made of a secret given");
        let u = again(&c);
        vct_watched(&mut || ok = rust_does(op, &c, &u));
    }
    request(0x4d43_0002, &ok as *const bool as *const u8, 1);
    println!("{side} {op}: {}", if black_box(ok) { "ran" } else { "REFUSED" });
}

fn again(c: &Case) -> vulti_core::vault::UnlockedVault {
    VaultPublic::create(&c.setup.group(), &c.setup.k, &mut c.at.clone()).unwrap().1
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

/// Whole copies; the longest run of its bytes, of 8 or more; how many of its
/// bytes can be put together from all such runs (harness-ct's).
fn find(hay: &[u8], needle: &[u8]) -> (usize, usize, usize) {
    let (a, b, c, _) = find_at(hay, needle);
    (a, b, c)
}

/// And how many KiB below the call the longest run lies.
fn find_at(hay: &[u8], needle: &[u8]) -> (usize, usize, usize, usize) {
    let (a, b, c, d, _) = find_where(hay, needle);
    (a, b, c, d)
}

/// And which of its bytes those are, by place (0 is the first of the form):
/// places only, never the bytes.
fn find_where(hay: &[u8], needle: &[u8]) -> (usize, usize, usize, usize, String) {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let (mut longest, mut seen, mut i, mut deep) = (0, vec![false; needle.len()], 0, 0);
    while i + 8 <= hay.len() {
        let Some(at) = needle.windows(8).position(|x| x == &hay[i..i + 8]) else {
            i += 1;
            continue;
        };
        let n = hay[i..].iter().zip(&needle[at..]).take_while(|(x, y)| x == y).count();
        if n > longest {
            (longest, deep) = (n, (hay.len() - i) / 1024);
        }
        seen[at..at + n].fill(true);
        i += n;
    }
    let mut places = vec![];
    let mut j = 0;
    while j < seen.len() {
        let k = (j..seen.len()).find(|k| !seen[*k]).unwrap_or(seen.len());
        if k > j {
            places.push(format!("{j}..{k}"));
        }
        j = k + 1;
    }
    (whole, longest, seen.iter().filter(|x| **x).count(), deep, places.join(" "))
}

/// p of P-384, big-endian.
const P: &str = "fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000ffffffff";

/// x * 2^384 mod p, all big-endian: a coordinate's Montgomery form.
fn mont_p(x: &[u8]) -> Vec<u8> {
    let p = hex::decode(P).unwrap();
    let mut x = x.to_vec();
    for _ in 0..384 {
        let mut carry = 0;
        for b in x.iter_mut().rev() {
            (*b, carry) = ((*b << 1) | carry, *b >> 7);
        }
        if carry == 1 || x >= p {
            let mut borrow = 0i16;
            for (a, b) in x.iter_mut().zip(&p).rev() {
                let d = *a as i16 - *b as i16 - borrow;
                (*a, borrow) = (d as u8, (d < 0) as i16);
            }
        }
    }
    x
}

type Named = Vec<(String, Vec<u8>)>;

/// A coordinate in the forms it is computed with.
fn coordinate(name: &str, point: &p384::PublicKey) -> Named {
    let x = &up::ec(point)[1..];
    let le = |b: &[u8]| b.iter().rev().copied().collect::<Vec<u8>>();
    vec![(name.to_string(), x.to_vec()), (format!("{name}, words"), le(x)), (format!("{name}, Montgomery"), le(&mont_p(x)))]
}

/// A scalar as its big-endian bytes, as its words (the lowest first), and as
/// the words of its Montgomery form.
fn scalar384(name: &str, x: p384::Scalar) -> Named {
    let words = |x: p384::Scalar| x.to_repr().iter().rev().copied().collect::<Vec<u8>>();
    let mut mont = x;
    (0..384).for_each(|_| mont += mont);
    vec![(name.to_string(), x.to_repr().to_vec()), (format!("{name}, words"), words(x)), (format!("{name}, Montgomery"), words(mont))]
}

fn sc(b: &[u8]) -> p384::Scalar {
    Option::from(p384::Scalar::from_repr(p384::FieldBytes::try_from(b).unwrap())).unwrap()
}

/// What an operation works out from its secrets and that gives them, or what
/// they protect, by itself: the point agreed for every record it opens or
/// seals, and the nonce and the products of every retirement's signature. Made
/// with the crates, from the log before and the log after. (As harness-vault's.)
fn derived(before: &[u8], after: &[u8], keys: &[u8]) -> Named {
    use sha2::Digest;
    let mut out = Named::new();
    let (e, d) = (sc(&keys[..48]), sc(&keys[176..224]));
    let mut seen = std::collections::BTreeSet::new();
    for log in [before, after] {
        let v: serde_json::Value = serde_json::from_slice(log).unwrap();
        for (id, blob) in v["records"].as_object().unwrap() {
            let b = hex::decode(blob.as_str().unwrap()).unwrap();
            if b.len() > 50 && seen.insert(id.clone()) {
                let r = p384::PublicKey::from_sec1_bytes(&b[1..50]).unwrap();
                let z = p384::PublicKey::from_affine((r.to_projective() * e).to_affine()).unwrap();
                out.extend(coordinate(&format!("agreed point {}", seen.len()), &z));
            }
        }
        for (i, (_, b)) in v["batches"].as_object().into_iter().flatten().enumerate() {
            let ids: Vec<String> = serde_json::from_value(b["ids"].clone()).unwrap();
            let sig = p384::ecdsa::Signature::from_der(&hex::decode(b["ec"].as_str().unwrap()).unwrap()).unwrap().to_bytes();
            let (r, s) = (sc(&sig[..48]), sc(&sig[48..]));
            let z = <p384::Scalar as p384::elliptic_curve::ops::Reduce<p384::FieldBytes>>::reduce(&sha2::Sha384::digest(logs::message(&ids)));
            let inverse = s * Option::<p384::Scalar>::from((z + r * d).invert()).unwrap();
            let nonce: p384::Scalar = Option::from(inverse.invert()).unwrap();
            // The nonce is the one: its point's x is r.
            let point = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::new(nonce).unwrap());
            assert!(up::ec(&point)[1..] == sig[..48]);
            for (n, x) in [("nonce", nonce), ("1/nonce", inverse), ("r d", r * d), ("z + r d", z + r * d)] {
                out.extend(scalar384(&format!("{n}, batch {i}"), x));
            }
        }
    }
    out
}

fn residue() {
    let c = case();
    let mut copy = vec![0u8; AREA];
    for wiped in [false, true] {
        let mut leave = || {
            let mut a = c.v.m;
            black_box(&mut a);
            if wiped {
                a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) })
            }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &c.v.m).0);
        assert_eq!(find(&copy, &c.v.m).0 == 0, wiped);
    }
    let keys = up::Keys::of(&c.v.m).0;
    let mut fixed: Named = vec![("m".into(), c.v.m.to_vec())];
    fixed.extend(scalar384("entry ec", sc(&keys[..48])));
    fixed.extend(scalar384("retire ec", sc(&keys[176..224])));
    for (name, from, to) in [("kem seed", 48, 112), ("author", 112, 144), ("codes", 144, 176), ("retire pq", 224, 256)] {
        fixed.push((name.into(), keys[from..to].to_vec()));
    }
    let words = |x: p256::Scalar| p256::elliptic_curve::PrimeField::to_repr(&x).iter().rev().copied().collect::<Vec<u8>>();
    let mut mont = c.setup.k;
    (0..256).for_each(|_| mont += mont);
    fixed.push(("k".into(), c.v.k.to_vec()));
    fixed.push(("k, words".into(), words(c.setup.k)));
    fixed.push(("k, Montgomery".into(), words(mont)));
    fixed.extend(PASSWORDS.iter().map(|(n, p)| (n.to_string(), p.as_bytes().to_vec())));
    println!("\nWhole copies / longest run / bytes in all, of each secret; what is not listed is 0 / 0 / 0.\n");
    println!("| operation | side | stack used, KiB | found |\n|---|---|---|---|");
    heap::start();
    for op in OPS {
        let s = c.v.secret();
        // What it writes is the same on both sides, from the same bytes.
        let before = log_json(&log_of(op, &c));
        let a = sessions::blood(&s, &c.v.json(), &before, false, &op_of(op, &c), 20, &mut c.rng.clone()).body;
        let n = u32::from_be_bytes(a[..4].try_into().unwrap()) as usize;
        let mut secrets = fixed.clone();
        secrets.extend(derived(&before, &a[4..4 + n], &keys));
        println!("| {op} | looked for | | {} forms of {} secrets |", secrets.len(), secrets.iter().filter(|x| !x.0.ends_with("words") && !x.0.ends_with("Montgomery")).count());
        for side in ["blood", "rust"] {
            // Once before: the first call of a thread sets things up.
            for _ in 0..2 {
                let mut ok = false;
                let session = again(&c);
                left_by(&mut || ok = if side == "blood" { blood_does(op, &c, &s) } else { rust_does(op, &c, &session) }, &mut copy);
                assert!(ok);
            }
            assert!(copy[0] == PATTERN && copy[1] == PATTERN, "{op}: used more than AREA");
            let used = (copy.len() - copy.iter().position(|b| *b != PATTERN).unwrap()) / 1024;
            let found: Vec<String> = secrets
                .iter()
                .map(|(n, x)| (n, x.len(), find_where(&copy, x)))
                .filter(|x| x.2 .1 > 0)
                .map(|(n, len, f)| format!("{n} ({len} bytes) {} / {} / {}, {} KiB down, its bytes {}", f.0, f.1, f.2, f.3, f.4))
                .collect();
            println!("| {op} | {side} | {used} | {} |", if found.is_empty() { "none".into() } else { found.join("; ") });
        }
    }
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["taint", side, op] => once(side, op, true),
        ["plain", side, op] => once(side, op, false),
        ["residue"] => residue(),
        ["list"] => println!("{}", OPS.join(" ")),
        _ => panic!("secrets taint|plain <blood|rust> <operation> | residue | list"),
    }
}
