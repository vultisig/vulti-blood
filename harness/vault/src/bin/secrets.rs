//! What the compiled code does with secrets, looked at while it runs (the
//! checks of harness-seal and harness-shares, for a session):
//!
//!   secrets taint <operation>   under valgrind (tools/taint.py)
//!       The session's m and k are marked "undefined" for memcheck, which
//!       then reports every branch on, and every address made from, anything
//!       computed from them: every key of the session.
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and looks for its secrets there: what the wipes left.
//!
//! Interpolating `k` runs in the harness, on the same stack: what THAT leaves
//! is found too. The keys of a session are made before.
//!
//! Nothing here prints a secret: only names and counts.

use p256::elliptic_curve::PrimeField;
use std::hint::black_box;
use vulti_core::sharing::PublicShares;
use vulti_core::vault::Entry;
use vv_vault::*;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

struct Case {
    setup: Setup,
    v: Vault,
    decoy: Vec<u8>,
    group: Vec<u8>,
    entry: Entry,
    record: Vec<u8>,
    local: Vec<u8>,
    proof: Vec<u8>,
    shares: Vec<u8>,
    partials: Vec<u8>,
    ks: Vec<u8>,
    rng: Rng,
}

const PASSWORD: &str = "correct horse battery staple, 32";

fn case() -> Case {
    let mut rng = Rng::for_case(0x5345_4352, 1);
    let r = &mut rng;
    let setup = Setup::new(r);
    let v = Vault::create(setup.group(), &setup.k, r);
    let decoy = serde_json::to_vec(&v.session.create_decoy(&v.group, r).unwrap()).unwrap();
    let mut entry = Entry { id: "a".into(), host: "x.com".into(), username: "jo".into(), password: PASSWORD.into(), updated_at: 9, ..Entry::default() };
    entry.totp = Some(vulti_core::totp::Totp::from_secret("JBSWY3DPEHPK3PXP", "X", "jo").unwrap());
    let record = v.session.seal_entry(&v.public, &entry, r).unwrap();
    let local = v.session.seal_local(b"label", PASSWORD.as_bytes(), r);
    let proof = v.session.cosign_proof(b"request").to_vec();
    let public: &PublicShares = &setup.shares[0].public;
    let partials = serde_json::to_vec(&[setup.partial(0, &v.public, r), setup.partial(1, &v.public, r)]).unwrap();
    let ks = setup.shares[..2].iter().flat_map(|s| [&[s.id][..], &s.pq.unwrap().to_repr()].concat()).collect();
    Case { group: up::ec(&v.group).to_vec(), shares: serde_json::to_vec(public).unwrap(), setup, v, decoy, entry, record, local, proof, partials, ks, rng }
}

const OPS: [&str; 12] = [
    "create", "unlock", "restore", "create_decoy", "open_decoy", "save", "open_record", "code_pieces", "seal_local", "open_local", "cosign_proof",
    "sign_retirement",
];

/// One operation by Blood. `s` is the session as it crosses.
fn blood_does(op: &str, c: &Case, s: &[u8]) -> Answer {
    let vault = c.v.json();
    let with = |op: i64, n: u64, args: &[&[u8]]| blood::with(op, n, s, &[], &[], args);
    up::with(&mut c.rng.clone(), || match op {
        "create" => blood::call(20, 0, &[&c.group, &s[32..]]),
        "unlock" => blood::call(21, 0, &[&vault, &c.shares, &c.partials, &c.ks]),
        "restore" => {
            let share = |i: usize| serde_json::to_vec(&c.setup.shares[i]).unwrap();
            blood::call(22, 0, &[&share(0), &share(1), &hex::decode(&c.v.public.wrapped_m).unwrap()])
        }
        "create_decoy" => with(36, 0, &[&c.group]),
        "open_decoy" => with(37, 0, &[&c.decoy, &c.group]),
        "save" => with(32, 0, &[&vault, &json(&c.entry)]),
        "open_record" => with(30, 0, &[&c.record]),
        "code_pieces" => with(34, 2, &[&entries(std::slice::from_ref(&c.entry))]),
        "seal_local" => with(38, 0, &[b"label", PASSWORD.as_bytes()]),
        "open_local" => with(39, 0, &[b"label", &c.local]),
        "cosign_proof" => with(41, 0, &[b"request", &c.proof]),
        "sign_retirement" => with(42, 0, &[b"a message"]),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    })
}

/// The same by the real session, which was open before.
fn rust_does(op: &str, c: &Case) {
    let r = &mut c.rng.clone();
    let (v, u) = (&c.v.public, &c.v.session);
    match op {
        "create" => drop(black_box(vulti_core::vault::VaultPublic::create(&c.v.group, &c.setup.k, r).unwrap())),
        "unlock" => {
            let partials: Vec<vulti_core::unlock::PartialUnlock> = serde_json::from_slice(&c.partials).unwrap();
            let ks = [0, 1].map(|i: usize| (c.setup.shares[i].id, c.setup.shares[i].pq.unwrap()));
            drop(black_box(v.unlock(&c.setup.shares[0].public, &partials, &ks).unwrap()))
        }
        "restore" => {
            let w = hex::decode(&v.wrapped_m).unwrap();
            drop(black_box(vulti_core::vault::VaultPublic::restore(&c.setup.shares[0], &c.setup.shares[1], &w, r).unwrap()))
        }
        "create_decoy" => drop(black_box(u.create_decoy(&c.v.group, r).unwrap())),
        "open_decoy" => drop(black_box(u.open_decoy(&serde_json::from_slice(&c.decoy).unwrap()).unwrap())),
        "save" => drop(black_box(u.seal_entry(v, &c.entry, r).unwrap())),
        "open_record" => drop(black_box(u.open_record(&c.record).unwrap())),
        "code_pieces" => drop(black_box(u.code_pieces(std::slice::from_ref(&c.entry), 2).unwrap())),
        "seal_local" => drop(black_box(u.seal_local(b"label", PASSWORD.as_bytes(), r))),
        "open_local" => drop(black_box(u.open_local(b"label", &c.local).unwrap())),
        "cosign_proof" => drop(black_box(u.cosign_proof_ok(b"request", &c.proof))),
        "sign_retirement" => {
            // `sign_retirement` is private: a reconcile that retires.
            let mut log = vulti_core::sync::VaultLog::default();
            log.add(b"junk");
            drop(black_box(u.reconcile(v, &mut log, 1, r).unwrap()))
        }
        _ => unreachable!(),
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

fn taint(op: &str) {
    let c = case();
    let mut s = c.v.secret();
    // VG_USERREQ__MAKE_MEM_UNDEFINED
    request(0x4d43_0001, s.as_ptr(), s.len());
    let r = blood_does(op, &c, black_box(&mut s));
    let ok = r.is_ok();
    request(0x4d43_0002, &ok as *const bool as *const u8, 1);
    println!("{op}: {}", if black_box(ok) { "ran" } else { "REFUSED" });
}

// --------------------------------------------------------------- residue

const AREA: usize = 512 * 1024;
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

/// How far below the call each copy lies, in KiB, nearest first.
fn depths(hay: &[u8], needle: &[u8]) -> Vec<usize> {
    let mut at: Vec<usize> = hay.windows(needle.len()).enumerate().filter(|(_, w)| *w == needle).map(|(i, _)| (hay.len() - i) / 1024).collect();
    at.reverse();
    at
}

/// The longest stretch of `s` found, and how many of its bytes were found at
/// all, in stretches of 8 or more.
fn pieces_of(hay: &[u8], s: &[u8]) -> (usize, usize) {
    let (mut longest, mut seen) = (0, vec![false; s.len()]);
    let mut at: std::collections::HashMap<&[u8], Vec<usize>> = Default::default();
    for (i, w) in s.windows(8).enumerate() {
        at.entry(w).or_default().push(i);
    }
    for (h, w) in hay.windows(8).enumerate() {
        for &i in at.get(w).into_iter().flatten() {
            let n = hay[h..].iter().zip(&s[i..]).take_while(|(a, b)| a == b).count();
            longest = longest.max(n);
            seen[i..i + n].fill(true);
        }
    }
    (longest, seen.iter().filter(|x| **x).count())
}

/// How far down the stack was written, in KiB.
fn reached(hay: &[u8]) -> usize {
    (hay.len() - hay.iter().position(|b| *b != PATTERN).unwrap_or(hay.len())) / 1024
}

fn find(hay: &[u8], needle: &[u8]) -> usize {
    hay.windows(needle.len()).filter(|w| *w == needle).count()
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

/// What an operation works out from its secrets and that gives them, or what
/// they protect, by itself: agreed points, the products of a signature, keys
/// of one use. Made with the crates, from what the operation was given and
/// what it answered. (Rust draws the same random bytes and answers the same,
/// but in `sign_retirement`, where it signs another message: see there.)
fn derived(op: &str, c: &Case, answer: &[u8], scalar384: &dyn Fn(&str, &[u8]) -> Named) -> Named {
    use sha2::Digest;
    let sc = |b: &[u8]| -> p384::Scalar { Option::from(p384::Scalar::from_repr(p384::FieldBytes::try_from(b).unwrap())).unwrap() };
    let times = |r: &[u8], x: p384::Scalar| {
        p384::PublicKey::from_affine((p384::PublicKey::from_sec1_bytes(r).unwrap().to_projective() * x).to_affine()).unwrap()
    };
    let share = |i: usize| -> p384::Scalar {
        let v = serde_json::to_value(&c.setup.shares[i]).unwrap();
        serde_json::from_value(v["secret"].clone()).unwrap()
    };
    // Ids 1 and 2 at zero: 2 and -1.
    let (a, b) = (share(0).double(), -share(1));
    let x = a + b;
    let key = |label: &[u8]| sha2::Sha256::new().chain_update(label).chain_update(c.v.keys.author()).finalize().to_vec();
    match op {
        "create" | "unlock" | "restore" => {
            assert_eq!(up::ec(&p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::new(x).unwrap())), up::ec(&c.v.group));
            let w = if op == "create" {
                let from = answer.iter().position(|b| *b == b'{').unwrap();
                let v: serde_json::Value = serde_json::Deserializer::from_slice(&answer[from..]).into_iter().next().unwrap().unwrap();
                hex::decode(v["wrapped_m"].as_str().unwrap()).unwrap()
            } else {
                hex::decode(&c.v.public.wrapped_m).unwrap()
            };
            let z = times(&w[1..50], x);
            let k: [u8; 32] = c.setup.k.to_repr().into();
            let info = [&b"vulti/vault-key/v3"[..], &w[1..50], &up::ec(&c.v.group)].concat();
            let mut wrap = vec![0; 32];
            hkdf::Hkdf::<sha2::Sha256>::new(None, &[&up::ec(&z)[..], &k].concat()).expand(&info, &mut wrap).unwrap();
            let mut v = coordinate("x R", &z);
            v.push(("wrap key".into(), wrap));
            if op == "restore" {
                v.extend(scalar384("x", &x.to_repr()));
                v.extend(scalar384("share 1", &share(0).to_repr()));
                v.extend(scalar384("share 2", &share(1).to_repr()));
                v.extend(scalar384("share 1 times its coefficient", &a.to_repr()));
                v.extend(scalar384("share 2 times its coefficient", &b.to_repr()));
            }
            v
        }
        "save" => coordinate("e R", &times(&answer[1..50], sc(&c.v.keys.0[..48]))),
        "open_record" => coordinate("e R", &times(&c.record[1..50], sc(&c.v.keys.0[..48]))),
        "seal_local" | "open_local" => vec![("local key".into(), key(b"vulti/local/v1/label"))],
        "cosign_proof" => vec![("proof key".into(), key(b"vulti/cosign-request/v1"))],
        "sign_retirement" => {
            let (r, s) = (sc(&answer[..48]), sc(&answer[48..96]));
            let d = sc(&c.v.keys.0[176..224]);
            let z = <p384::Scalar as p384::elliptic_curve::ops::Reduce<p384::FieldBytes>>::reduce(&sha2::Sha384::digest(b"a message"));
            let inverse = s * Option::<p384::Scalar>::from((z + r * d).invert()).unwrap();
            let nonce: p384::Scalar = Option::from(inverse.invert()).unwrap();
            // The nonce is the one: its point's x is r.
            let point = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::new(nonce).unwrap());
            assert!(up::ec(&point)[1..] == answer[..48]);
            [("nonce", nonce), ("1/nonce", inverse), ("r d", r * d), ("z + r d", z + r * d)]
                .iter()
                .flat_map(|(n, x)| scalar384(n, &x.to_repr()))
                .collect()
        }
        _ => vec![],
    }
}

fn residue() {
    let c = case();
    let mut copy = vec![0u8; AREA];
    for wiped in [false, true] {
        let mut leave = || {
            let mut a = c.v.m;
            black_box(&mut a);
            if wiped { a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} copies", if wiped { "wiped" } else { "left" }, find(&copy, &c.v.m));
        assert_eq!(find(&copy, &c.v.m) == 0, wiped);
    }
    // A scalar lies in memory as its big-endian bytes, as its words (the
    // lowest first), or as the words of its Montgomery form (times 2^384, or
    // 2^256 for `k`). Everything else has one form.
    let scalar384 = |name: &str, be: &[u8]| {
        let x: p384::Scalar = Option::from(p384::Scalar::from_repr(p384::FieldBytes::try_from(be).unwrap())).unwrap();
        let mut mont = x;
        (0..384).for_each(|_| mont += mont);
        let words = |x: p384::Scalar| x.to_repr().iter().rev().copied().collect::<Vec<u8>>();
        vec![(name.to_string(), be.to_vec()), (format!("{name}, words"), words(x)), (format!("{name}, Montgomery"), words(mont))]
    };
    let of = |who: &str, m: [u8; 32]| {
        let k = up::Keys::of(&m).0;
        let mut v = vec![(format!("{who}m"), m.to_vec())];
        v.extend(scalar384(&format!("{who}entry ec"), &k[..48]));
        for (name, from, to) in [("kem seed", 48, 112), ("author", 112, 144), ("codes", 144, 176)] {
            v.push((format!("{who}{name}"), k[from..to].to_vec()));
        }
        v.extend(scalar384(&format!("{who}retire ec"), &k[176..224]));
        v.push((format!("{who}retire pq"), k[224..256].to_vec()));
        v
    };
    println!("\nWhat each operation left. Of each secret: at how many KiB below the call each whole copy lies;");
    println!("then, when there is more or less than whole copies, the longest stretch and how many of its bytes were found (in stretches of 8 or more).\n");
    println!("| operation | Blood reaches, KiB | Blood left | Rust reaches | Rust left |\n|---|---|---|---|---|");
    heap::start();
    for op in OPS {
        let s = c.v.secret();
        // The m a new vault draws, a decoy's, or this vault's.
        let mut m = c.v.m;
        if op == "create" {
            c.rng.clone().fill(&mut m);
        }
        let mut secrets = of("", m);
        if op.ends_with("decoy") {
            secrets.extend(of("decoy's ", up::decoy(&m)));
        }
        let mut mont = c.setup.k;
        (0..256).for_each(|_| mont += mont);
        let words = |x: p256::Scalar| x.to_repr().iter().rev().copied().collect::<Vec<u8>>();
        secrets.push(("k".into(), c.v.k.to_vec()));
        secrets.push(("k, words".into(), words(c.setup.k)));
        secrets.push(("k, Montgomery".into(), words(mont)));
        secrets.push(("password".into(), PASSWORD.into()));
        // Once before, so that nothing is set up while it is looked at.
        let answer = blood_does(op, &c, &s).unwrap();
        secrets.extend(derived(op, &c, &answer.1, &scalar384));
        let show = |copy: &[u8]| -> String {
            let all: Vec<String> = secrets
                .iter()
                .filter_map(|(n, b)| {
                    let (whole, (longest, bytes)) = (depths(copy, b), pieces_of(copy, b));
                    match (whole.is_empty(), bytes) {
                        (true, 0) => None,
                        (true, _) => Some(format!("{n}: no whole copy, {longest} in a row, {bytes} of {}", b.len())),
                        _ => Some(format!("{n} {whole:?}")),
                    }
                })
                .collect();
            format!("{} | {}", reached(copy), if all.is_empty() { "none".into() } else { all.join("; ") })
        };
        left_by(&mut || drop(black_box(blood_does(op, &c, &s))), &mut copy);
        let b = show(&copy);
        left_by(&mut || rust_does(op, &c), &mut copy);
        println!("| {op} | {b} | {} |", show(&copy));
    }
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        // As harness-ct/tools/taint.py asks (ct-check.sh).
        ["taint", op] | ["taint", "blood", op] => taint(op),
        ["residue"] => residue(),
        ["list"] => println!("{}", OPS.join(" ")),
        _ => panic!("secrets taint <operation> | residue | list"),
    }
}
