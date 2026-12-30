//! blood/frost against curve25519-dalek, ed25519-dalek and frost-ed25519:
//! the same inputs to both, and every output byte the same. Each case
//! follows from (SEED, thread, number), so a failure replays.
//!
//! VF_SCALE (default 1) multiplies every count; VF_THREADS (default 8).

use std::sync::atomic::{AtomicU64, Ordering};
use vf_frost::*;

const SEED: u64 = 0x5eed_f057_2026_1225;

fn scale(n: u64) -> u64 {
    let s: f64 = std::env::var("VF_SCALE").ok().and_then(|v| v.parse().ok()).unwrap_or(1.0);
    ((n as f64) * s).ceil() as u64
}

fn threads() -> u64 {
    std::env::var("VF_THREADS").ok().and_then(|v| v.parse().ok()).unwrap_or(8)
}

/// Runs `case(rng, number)` `total` times over the threads; each gives the
/// description of a mismatch or nothing. Panics with the first few.
fn run(name: &str, total: u64, salt: u64, case: impl Fn(&mut Rng, u64) -> Result<(), String> + Sync) -> u64 {
    let t = threads();
    let per = total.div_ceil(t);
    let done = AtomicU64::new(0);
    let failures = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|s| {
        for th in 0..t {
            let (case, done, failures) = (&case, &done, &failures);
            s.spawn(move || {
                let mut rng = Rng(SEED ^ salt.wrapping_mul(0x1000193) ^ (th << 48));
                for i in 0..per {
                    if let Err(e) = case(&mut rng, i) {
                        let mut f = failures.lock().unwrap();
                        if f.len() < 10 {
                            f.push(format!("{name}: thread {th} case {i}: {e}"));
                        }
                    }
                    done.fetch_add(1, Ordering::Relaxed);
                }
            });
        }
    });
    let f = failures.into_inner().unwrap();
    let n = done.load(Ordering::Relaxed);
    println!("{name}: {n} cases, {} mismatches", f.len());
    assert!(f.is_empty(), "{f:#?}");
    n
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

const P: [u8; 32] = [
    0xed, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
    0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f,
];
const L: [u8; 32] = [
    0xed, 0xd3, 0xf5, 0x5c, 0x1a, 0x63, 0x12, 0x58, 0xd6, 0x9c, 0xf7, 0xa2, 0xde, 0xf9, 0xde, 0x14, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0x10,
];

/// `base` plus a small signed number, as 256 bits that wrap.
fn near(base: &[u8; 32], delta: i64) -> [u8; 32] {
    let mut out = [0u8; 32];
    let mut carry = delta as i128;
    for i in 0..32 {
        let v = base[i] as i128 + (carry & 0xff);
        out[i] = v as u8;
        carry = (carry >> 8) + (v >> 8);
    }
    out
}

/// 32 bytes: random, or at an edge of the field, of the scalars or of the
/// limbs (all ones, single bits, runs at 51- and 64-bit boundaries).
fn edgy(rng: &mut Rng, modulus: &[u8; 32]) -> [u8; 32] {
    match rng.below(12) {
        0 => near(&[0; 32], rng.below(40) as i64 - 3),
        1 => near(modulus, rng.below(40) as i64 - 20),
        2 => {
            // p or l with the top bits set: a non-canonical encoding.
            let mut b = near(modulus, rng.below(40) as i64 - 20);
            b[31] |= (rng.below(16) as u8) << 4;
            b
        }
        3 => near(&[0xff; 32], -(rng.below(40) as i64)),
        4 => {
            let mut b = [0u8; 32];
            let bit = rng.below(256) as usize;
            b[bit / 8] = 1 << (bit % 8);
            near(&b, rng.below(3) as i64 - 1)
        }
        5 => {
            // Limbs of all ones or zero.
            let mut b = [0u8; 32];
            let mask = rng.next();
            for bit in 0..255usize {
                if (mask >> (bit / 51)) & 1 == 1 {
                    b[bit / 8] |= 1 << (bit % 8);
                }
            }
            if rng.below(2) == 0 {
                b[31] |= 0x80;
            }
            b
        }
        6 => {
            let mut b = [0u8; 32];
            let mask = rng.next();
            for w in 0..4 {
                if (mask >> w) & 1 == 1 {
                    b[8 * w..8 * w + 8].copy_from_slice(&[0xff; 8]);
                }
            }
            b
        }
        7 => {
            // Twice the modulus and around it.
            let mut b = [0u8; 32];
            let mut c = 0u16;
            for i in 0..32 {
                let v = 2 * modulus[i] as u16 + c;
                b[i] = v as u8;
                c = v >> 8;
            }
            near(&b, rng.below(7) as i64 - 3)
        }
        _ => rng.bytes(),
    }
}

#[test]
fn field() {
    let n = run("field", scale(1_000_000), 1, |rng, _| {
        // The costly operations (inverse, square root, powers) one time in six.
        let op = if rng.below(6) == 0 { [4u32, 7, 10][rng.below(3) as usize] } else { [0u32, 1, 2, 3, 5, 6, 8, 9, 11][rng.below(9) as usize] };
        let a = edgy(rng, &P);
        let mut b = if rng.below(8) == 0 { a } else { edgy(rng, &P) };
        if op == 8 && rng.below(3) == 0 {
            // The same value in another encoding.
            b = a;
            b[31] ^= 0x80;
        }
        if op == 7 && rng.below(3) == 0 {
            // u = r*r*v: a square for certain.
            let r = edgy(rng, &P);
            let (_, rr) = rust::fe(3, &r, &r);
            let (_, u) = rust::fe(2, &rr, &b);
            let mut out = [0u8; 32];
            let (rc, want) = rust::fe(7, &u, &b);
            let bc = blood::fe(7, &u, &b, &mut out);
            if rc != bc || out != want {
                return Err(format!("sqrt_ratio_i of a square: {bc} vs {rc}"));
            }
            return Ok(());
        }
        let (rc, want) = rust::fe(op, &a, &b);
        let mut out = [0u8; 32];
        let bc = blood::fe(op, &a, &b, &mut out);
        if rc != bc || out != want {
            return Err(format!("op {op} a {} b {}: {bc} vs {rc}", hex(&a), hex(&b)));
        }
        Ok(())
    });
    assert!(n >= scale(1_000_000));
}

#[test]
fn scalars() {
    let n = run("scalars", scale(1_000_000), 2, |rng, _| {
        let op = if rng.below(12) == 0 { 3 } else { [0u32, 1, 2, 4, 5, 6, 7][rng.below(7) as usize] };
        let a = edgy(rng, &L);
        let b = if rng.below(8) == 0 { a } else { edgy(rng, &L) };
        let mut wide = [0u8; 64];
        wide[..32].copy_from_slice(&a);
        wide[32..].copy_from_slice(&edgy(rng, &L));
        if rng.below(4) == 0 {
            wide[32..].copy_from_slice(&[0xff; 32]);
        }
        let input: &[u8] = if op == 6 { &wide } else { &a };
        let (rc, want) = rust::sc(op, input, &b);
        let mut out = [0u8; 32];
        let bc = blood::sc(op, input, &b, &mut out);
        if rc != bc || out != want {
            return Err(format!("op {op} a {} b {}: {bc} vs {rc}", hex(input), hex(&b)));
        }
        Ok(())
    });
    assert!(n >= scale(1_000_000));
}

/// The eight points of small order, as curve25519-dalek has them.
fn torsion() -> Vec<[u8; 32]> {
    curve25519_dalek::constants::EIGHT_TORSION.iter().map(|p| p.compress().to_bytes()).collect()
}

/// An encoding to decompress: random bytes (half are points), a point of
/// the prime-order subgroup, one of mixed order, one of small order, or a
/// non-canonical encoding (y >= p, or x = 0 with the sign bit).
fn encoding(rng: &mut Rng, torsion: &[[u8; 32]]) -> [u8; 32] {
    let zero = [0u8; 32];
    match rng.below(10) {
        0 | 1 | 2 => rng.bytes(),
        3 | 4 => rust::pt(5, &zero, &zero, &rng.bytes()).1,
        5 => {
            let p = rust::pt(5, &zero, &zero, &rng.bytes()).1;
            rust::pt(1, &p, &torsion[rng.below(8) as usize], &zero).1
        }
        6 => {
            let mut t = torsion[rng.below(8) as usize];
            if rng.below(2) == 0 {
                t[31] ^= 0x80;
            }
            t
        }
        7 => {
            // y in p .. 2^255, with either sign: the 19 values dalek takes mod p.
            let mut b = near(&P, rng.below(19) as i64);
            b[31] |= (rng.below(2) as u8) << 7;
            b
        }
        8 => {
            // A small y, either sign.
            let mut b = near(&zero, rng.below(64) as i64);
            b[31] |= (rng.below(2) as u8) << 7;
            b
        }
        _ => edgy(rng, &P),
    }
}

#[test]
fn points_decompress() {
    let t = torsion();
    let zero = [0u8; 32];
    // Every small-order encoding and every y in p .. p + 19, both signs, first.
    let mut fixed = Vec::new();
    for e in &t {
        fixed.push(*e);
        let mut f = *e;
        f[31] ^= 0x80;
        fixed.push(f);
    }
    for d in 0..19 {
        for s in 0..2u8 {
            let mut b = near(&P, d);
            b[31] |= s << 7;
            fixed.push(b);
        }
    }
    for a in &fixed {
        let (rc, want) = rust::pt(0, a, &zero, &zero);
        let mut out = [0u8; 32];
        let bc = blood::pt(0, a, &zero, &zero, &mut out);
        assert!(rc == bc && out == want, "{}: {bc} vs {rc}", hex(a));
    }
    let valid = AtomicU64::new(0);
    let invalid = AtomicU64::new(0);
    let elements = AtomicU64::new(0);
    let n = run("points: decompress, compress, the order checks", scale(200_000), 3, |rng, _| {
        let a = encoding(rng, &t);
        let (rc, want) = rust::pt(0, &a, &zero, &zero);
        let mut out = [0u8; 32];
        let bc = blood::pt(0, &a, &zero, &zero, &mut out);
        if rc != bc || out != want {
            return Err(format!("{}: {bc} vs {rc}", hex(&a)));
        }
        if rc == NO {
            invalid.fetch_add(1, Ordering::Relaxed);
        } else {
            valid.fetch_add(1, Ordering::Relaxed);
            if rc & 8 != 0 {
                elements.fetch_add(1, Ordering::Relaxed);
            }
        }
        Ok(())
    });
    println!(
        "  of them: {} decompress ({} are group elements for FROST), {} do not",
        valid.into_inner(),
        elements.into_inner(),
        invalid.into_inner()
    );
    assert!(n >= scale(200_000));
}

#[test]
fn points_arithmetic() {
    let t = torsion();
    // 100,000 scalar multiplications (ops 4 to 7), and as many of the rest.
    let n = run("points: scalar multiplications", scale(100_000), 4, |rng, _| {
        let op = [4u32, 4, 5, 5, 6, 7][rng.below(6) as usize];
        let a = loop {
            let e = encoding(rng, &t);
            if rust::pt(0, &e, &e, &e).0 != NO {
                break e;
            }
        };
        let b = edgy(rng, &L);
        let s = edgy(rng, &L);
        let (rc, want) = rust::pt(op, &a, &b, &s);
        let mut out = [0u8; 32];
        let bc = blood::pt(op, &a, &b, &s, &mut out);
        if rc != bc || out != want {
            return Err(format!("op {op} a {} b {} s {}: {bc} vs {rc}", hex(&a), hex(&b), hex(&s)));
        }
        Ok(())
    });
    assert!(n >= scale(100_000));
    run("points: add, double, negate, subtract, equal", scale(100_000), 5, |rng, _| {
        let op = [1u32, 2, 3, 8, 9][rng.below(5) as usize];
        let a = encoding(rng, &t);
        let b = match rng.below(6) {
            0 => a,
            // -a: the sum is the identity.
            1 => rust::pt(3, &a, &a, &a).1,
            _ => encoding(rng, &t),
        };
        let s = [0u8; 32];
        let (rc, want) = rust::pt(op, &a, &b, &s);
        let mut out = [0u8; 32];
        let bc = blood::pt(op, &a, &b, &s, &mut out);
        if rc != bc || out != want {
            return Err(format!("op {op} a {} b {}: {bc} vs {rc}", hex(&a), hex(&b)));
        }
        Ok(())
    });
}

#[test]
fn ed25519_verify() {
    let t = torsion();
    let accepted = AtomicU64::new(0);
    let n = run("ed25519 verify", scale(100_000), 6, |rng, _| {
        let seed: [u8; 32] = rng.bytes();
        let mut msg = vec![0u8; rng.below(200) as usize];
        rng.fill(&mut msg);
        let (mut key, sig) = rust::ed_sign(&seed, &msg);
        let mut sig = sig.to_vec();
        let kind = rng.below(16);
        match kind {
            // As signed.
            0 | 1 | 2 | 3 => {}
            // One bit of the signature, the key or the message.
            4 | 5 => {
                let bit = rng.below(512) as usize;
                sig[bit / 8] ^= 1 << (bit % 8);
            }
            6 => {
                let bit = rng.below(256) as usize;
                key[bit / 8] ^= 1 << (bit % 8);
            }
            7 => {
                if msg.is_empty() {
                    msg.push(0);
                } else {
                    let bit = rng.below(8 * msg.len() as u64) as usize;
                    msg[bit / 8] ^= 1 << (bit % 8);
                }
            }
            // s + l: the same s mod l in a second encoding.
            8 => {
                let mut c = 0u16;
                for i in 0..32 {
                    let v = sig[32 + i] as u16 + L[i] as u16 + c;
                    sig[32 + i] = v as u8;
                    c = v >> 8;
                }
            }
            // s at an edge.
            9 => sig[32..].copy_from_slice(&edgy(rng, &L)),
            // A key of small order, with s = 0 and R of small order: what a
            // verification without the cofactor may accept.
            10 | 11 => {
                key = t[rng.below(8) as usize];
                sig[..32].copy_from_slice(&t[rng.below(8) as usize]);
                sig[32..].copy_from_slice(&[0; 32]);
                if rng.below(4) == 0 {
                    key[31] ^= 0x80;
                }
                if rng.below(4) == 0 {
                    sig[31] ^= 0x80;
                }
            }
            // A key that is the signer's plus a point of small order.
            12 => key = rust::pt(1, &key, &t[rng.below(8) as usize], &[0; 32]).1,
            // R or the key replaced by any encoding.
            13 => sig[..32].copy_from_slice(&encoding(rng, &t)),
            14 => key = encoding(rng, &t),
            // A length that is not 64.
            _ => {
                let n = [0usize, 1, 32, 63, 65, 96][rng.below(6) as usize];
                sig.resize(n, 0);
            }
        }
        let want = rust::ed_verify(&key, &msg, &sig);
        let got = blood::ed_verify(&key, &msg, &sig);
        if got != if want { YES } else { NO } {
            return Err(format!("kind {kind} key {} sig {}: blood {got}, rust {want}", hex(&key), hex(&sig)));
        }
        if kind < 4 && !want {
            return Err("a signature as signed did not verify".into());
        }
        if want {
            accepted.fetch_add(1, Ordering::Relaxed);
        }
        Ok(())
    });
    println!("  of them: {} accepted by both, the rest refused by both", accepted.into_inner());
    assert!(n >= scale(100_000));
}

/// Both sides gave the same answer, which is returned.
fn same<T: PartialEq + Clone>(what: &str, b: Result<T, i64>, r: Result<T, i64>) -> Result<Result<T, i64>, String> {
    match (&b, &r) {
        (Ok(x), Ok(y)) if x == y => Ok(b),
        (Err(x), Err(y)) if x == y => Ok(b),
        (Ok(_), Ok(_)) => Err(format!("{what}: the bytes differ")),
        (Err(x), Err(y)) => Err(format!("{what}: blood refuses with {x}, rust with {y}")),
        (Ok(_), Err(y)) => Err(format!("{what}: blood answers, rust refuses with {y}")),
        (Err(x), Ok(_)) => Err(format!("{what}: blood refuses with {x}, rust answers")),
    }
}

fn ok<T>(what: &str, r: Result<T, i64>) -> Result<T, String> {
    r.map_err(|e| format!("{what}: refused with {e}"))
}

/// A key shared among 2 to 5 members with threshold 2, their identifiers
/// 1..n or any distinct 16-bit numbers, and two of them in either order.
struct Deal {
    key: [u8; 32],
    members: Vec<Member>,
    a: usize,
    b: usize,
    msg: Vec<u8>,
}

fn deal(rng: &mut Rng) -> Deal {
    let n = 2 + rng.below(4) as usize;
    let ids: Vec<u16> = if rng.below(4) == 0 {
        let mut v: Vec<u16> = Vec::new();
        while v.len() < n {
            let id = 1 + rng.below(65535) as u16;
            if !v.contains(&id) {
                v.push(id);
            }
        }
        v
    } else {
        (1..=n as u16).collect()
    };
    let (key, members) = rust::deal(&ids, 2, rng);
    let a = rng.below(n as u64) as usize;
    let b = (a + 1 + rng.below(n as u64 - 1) as usize) % n;
    let mut msg = vec![0u8; rng.below(200) as usize];
    rng.fill(&mut msg);
    Deal { key, members, a, b, msg }
}

fn entries(d: &Deal) -> Vec<Entry> {
    d.members.iter().map(|m| (m.id, m.verifying_share)).collect()
}

/// One whole signing on both sides with the same randomness: every value
/// the same, and the signature good for ed25519-dalek. Then two signings
/// where one signer is Blood and the other Rust.
fn signing(rng: &mut Rng, key: &[u8; 32], members: &[Member], a: &Member, b: &Member, msg: &[u8]) -> Result<(), String> {
    let vs: Vec<Entry> = members.iter().map(|m| (m.id, m.verifying_share)).collect();
    let (ra, rb): ([u8; 64], [u8; 64]) = (rng.bytes(), rng.bytes());
    let (na, ca) = ok("commit a", same("commit a", blood::commit(&a.secret, &ra), rust::commit(&a.secret, &ra))?)?;
    let (nb, cb) = ok("commit b", same("commit b", blood::commit(&b.secret, &rb), rust::commit(&b.secret, &rb))?)?;
    let signers = [(a.id, ca), (b.id, cb)];
    ok("identifier", same("identifier", blood::identifier(a.id as u32), rust::identifier(a.id))?)?;
    let rho = ok(
        "binding factors",
        same("binding factors", blood::binding_factors(&signers, key, msg), rust::binding_factors(&signers, key, msg))?,
    )?;
    if rho.len() != 2 {
        return Err("not two binding factors".into());
    }
    let za = ok(
        "share a",
        same("share a", blood::sign(&na, &ca, a, key, 2, &signers, msg), rust::sign(&na, &ca, a, key, 2, &signers, msg))?,
    )?;
    let zb = ok(
        "share b",
        same("share b", blood::sign(&nb, &cb, b, key, 2, &signers, msg), rust::sign(&nb, &cb, b, key, 2, &signers, msg))?,
    )?;
    for (m, z, good) in [(a, &za, true), (b, &zb, true), (a, &zb, false)] {
        let v = ok(
            "verify share",
            same(
                "verify share",
                blood::verify_share(m.id, &m.verifying_share, z, &signers, key, msg),
                rust::verify_share(m.id, &m.verifying_share, z, &signers, key, msg),
            )?,
        )?;
        if v != good {
            return Err(format!("a share that should verify as {good} verified as {v}"));
        }
    }
    let shares = [(b.id, zb), (a.id, za)];
    let sig = ok(
        "aggregate",
        same(
            "aggregate",
            blood::aggregate(&signers, msg, &shares, key, &vs, 2),
            rust::aggregate(&signers, msg, &shares, key, &vs, 2),
        )?,
    )?;
    if !rust::ed_verify(key, msg, &sig) {
        return Err("ed25519-dalek refuses the signature".into());
    }
    if blood::ed_verify(key, msg, &sig) != YES {
        return Err("blood's Ed25519 refuses the signature".into());
    }
    if ok("verify", same("verify", blood::verify(key, msg, &sig), rust::verify(key, msg, &sig))?)? != true {
        return Err("frost's verify refuses the signature".into());
    }

    // Mixed, with fresh randomness: a is Blood and b Rust, the aggregator
    // Rust; then a Rust and b Blood, the aggregator Blood.
    for blood_first in [true, false] {
        let (ra, rb): ([u8; 64], [u8; 64]) = (rng.bytes(), rng.bytes());
        let (na, ca) = ok("mixed commit", if blood_first { blood::commit(&a.secret, &ra) } else { rust::commit(&a.secret, &ra) })?;
        let (nb, cb) = ok("mixed commit", if blood_first { rust::commit(&b.secret, &rb) } else { blood::commit(&b.secret, &rb) })?;
        let signers = [(b.id, cb), (a.id, ca)];
        let (za, zb) = if blood_first {
            (blood::sign(&na, &ca, a, key, 2, &signers, msg), rust::sign(&nb, &cb, b, key, 2, &signers, msg))
        } else {
            (rust::sign(&na, &ca, a, key, 2, &signers, msg), blood::sign(&nb, &cb, b, key, 2, &signers, msg))
        };
        let shares = [(a.id, ok("mixed share", za)?), (b.id, ok("mixed share", zb)?)];
        let sig = ok(
            "mixed aggregate",
            if blood_first {
                rust::aggregate(&signers, msg, &shares, key, &vs, 2)
            } else {
                blood::aggregate(&signers, msg, &shares, key, &vs, 2)
            },
        )?;
        if !rust::ed_verify(key, msg, &sig) {
            return Err(format!("mixed (blood first: {blood_first}): ed25519-dalek refuses the signature"));
        }
    }
    Ok(())
}

#[test]
fn frost_signing() {
    let n = run("frost: whole two-signer signings", scale(50_000), 7, |rng, _| {
        let d = deal(rng);
        signing(rng, &d.key, &d.members, &d.members[d.a], &d.members[d.b], &d.msg)
    });
    assert!(n >= scale(50_000));
}

/// The core's keys: the root moved by the tweak of a key id, each member's
/// part of it the same on both sides, and a whole signing under it whose
/// signature is good under root + t*B.
#[test]
fn frost_moved_keys() {
    run("frost: the core's moved keys", scale(10_000), 8, |rng, _| {
        let d = deal(rng);
        let key_id: [u8; 16] = rng.bytes();
        let t = rust::tweak(&d.key, &key_id);
        if blood::tweak(&d.key, &key_id) != Ok(t) {
            return Err("the tweak differs".into());
        }
        let mut moved = Vec::new();
        let mut key = [0u8; 32];
        for m in &d.members {
            let (secret, verifying_share, vk) = ok(
                "key package",
                same(
                    "key package",
                    blood::key_package(m.id, &m.secret, &d.key, &m.verifying_share, &key_id),
                    rust::key_package(m.id, &m.secret, &d.key, &m.verifying_share, &key_id),
                )?,
            )?;
            key = vk;
            moved.push(Member { id: m.id, secret, verifying_share });
        }
        if key == d.key {
            return Err("the moved key is the root".into());
        }
        signing(rng, &key, &moved, &moved[d.a], &moved[d.b], &d.msg)
    });
}

/// A valid point that is not `not`.
fn other_point(rng: &mut Rng, not: &[u8]) -> [u8; 32] {
    loop {
        let p = rust::pt(5, &[0; 32], &[0; 32], &rng.bytes()).1;
        if p != not {
            return p;
        }
    }
}

fn canonical(rng: &mut Rng) -> [u8; 32] {
    rust::sc(5, &rng.bytes::<32>(), &[0; 32]).1
}

/// One thing wrong in a signing: both sides refuse at the same step with
/// the same code, which names the same signer where one is to blame.
#[test]
fn frost_corrupted() {
    let t = torsion();
    let kinds: Vec<AtomicU64> = (0..11).map(|_| AtomicU64::new(0)).collect();
    let n = run("frost: one thing wrong", scale(20_000), 9, |rng, _| {
        let d = deal(rng);
        let (key, msg) = (&d.key, &d.msg[..]);
        let (a, b) = (&d.members[d.a], &d.members[d.b]);
        let vs = entries(&d);
        let (ra, rb): ([u8; 64], [u8; 64]) = (rng.bytes(), rng.bytes());
        let (na, ca) = ok("commit", same("commit", blood::commit(&a.secret, &ra), rust::commit(&a.secret, &ra))?)?;
        let (nb, cb) = ok("commit", same("commit", blood::commit(&b.secret, &rb), rust::commit(&b.secret, &rb))?)?;
        let signers = [(a.id, ca), (b.id, cb)];
        // The first signer in the order of identifiers: whom frost names
        // when both shares are wrong.
        let first = a.id.min(b.id);
        let sign = |n: &[u8; 64], c: &[u8; 64], m: &Member, list: &[Signer]| {
            same("share", blood::sign(n, c, m, key, 2, list, msg), rust::sign(n, c, m, key, 2, list, msg))
        };
        let aggregate = |list: &[Signer], shares: &[Entry], vs: &[Entry]| {
            same("aggregate", blood::aggregate(list, msg, shares, key, vs, 2), rust::aggregate(list, msg, shares, key, vs, 2))
        };
        let expect = |what: &str, got: Result<[u8; 64], i64>, want: i64| match got {
            Err(e) if e == want => Ok(()),
            Err(e) => Err(format!("{what}: refused with {e}, not {want}")),
            Ok(_) => Err(format!("{what}: a signature was given")),
        };
        let expect_share = |what: &str, got: Result<[u8; 32], i64>, want: i64| match got {
            Err(e) if e == want => Ok(()),
            Err(e) => Err(format!("{what}: refused with {e}, not {want}")),
            Ok(_) => Err(format!("{what}: a share was given")),
        };
        let kind = rng.below(11) as usize;
        kinds[kind].fetch_add(1, Ordering::Relaxed);
        match kind {
            // One bit of b's signature share.
            0 => {
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                let mut zb = ok("share", sign(&nb, &cb, b, &signers)?)?;
                let bit = rng.below(256) as usize;
                zb[bit / 8] ^= 1 << (bit % 8);
                let want = if rust::sc(7, &zb, &zb).0 == YES { invalid_share(b.id) } else { BAD_SCALAR };
                expect("a share with one bit changed", aggregate(&signers, &[(a.id, za), (b.id, zb)], &vs)?, want)?;
                let v = same(
                    "verify share",
                    blood::verify_share(b.id, &b.verifying_share, &zb, &signers, key, msg),
                    rust::verify_share(b.id, &b.verifying_share, &zb, &signers, key, msg),
                )?;
                if v == Ok(true) {
                    return Err("the changed share verifies".into());
                }
            }
            // b's share is another scalar.
            1 => {
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                expect("another scalar as a share", aggregate(&signers, &[(a.id, za), (b.id, canonical(rng))], &vs)?, invalid_share(b.id))?;
            }
            // b signs with a share that is not its own.
            2 => {
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                let wrong = Member { secret: canonical(rng), ..b.clone() };
                let zb = ok("share", sign(&nb, &cb, &wrong, &signers)?)?;
                expect("a share of another key", aggregate(&signers, &[(a.id, za), (b.id, zb)], &vs)?, invalid_share(b.id))?;
            }
            // The aggregator has another commitment for b than the signers had.
            3 => {
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                let zb = ok("share", sign(&nb, &cb, b, &signers)?)?;
                let mut c = cb;
                let half = 32 * rng.below(2) as usize;
                let p = other_point(rng, &cb[half..half + 32]);
                c[half..half + 32].copy_from_slice(&p);
                expect("another commitment at the aggregator", aggregate(&[(a.id, ca), (b.id, c)], &[(a.id, za), (b.id, zb)], &vs)?, invalid_share(first))?;
            }
            // One bit of b's commitment, as a and the aggregator get it.
            4 => {
                let mut c = cb;
                let bit = rng.below(512) as usize;
                c[bit / 8] ^= 1 << (bit % 8);
                let list = [(a.id, ca), (b.id, c)];
                let valid = rust::pt(0, c[..32].try_into().unwrap(), &[0; 32], &[0; 32]).0 & 8 != 0
                    && rust::pt(0, c[32..].try_into().unwrap(), &[0; 32], &[0; 32]).0 & 8 != 0;
                let za = sign(&na, &ca, a, &list)?;
                if !valid {
                    expect_share("a commitment that is no point", za, BAD_POINT)?;
                    expect("a commitment that is no point", aggregate(&list, &[(a.id, [1; 32]), (b.id, [1; 32])], &vs)?, BAD_POINT)?;
                } else {
                    // Another point (one changed bit in sixteen or so gives
                    // one): a signs for the list it was given, which is the
                    // aggregator's, and b for its own commitment, so b's
                    // share is the wrong one.
                    let za = ok("share", za)?;
                    let zb = ok("share", sign(&nb, &cb, b, &signers)?)?;
                    expect("a changed commitment", aggregate(&list, &[(a.id, za), (b.id, zb)], &vs)?, invalid_share(b.id))?;
                }
            }
            // b's commitment is of small order (the identity among them),
            // or a point with a small-order part.
            5 => {
                let mut c = cb;
                let half = 32 * rng.below(2) as usize;
                let mut p = t[rng.below(8) as usize];
                if rng.below(3) == 0 {
                    p = rust::pt(1, &other_point(rng, &[]), &t[1 + rng.below(7) as usize], &[0; 32]).1;
                }
                c[half..half + 32].copy_from_slice(&p);
                let list = [(a.id, ca), (b.id, c)];
                expect_share("a commitment of small or mixed order", sign(&na, &ca, a, &list)?, BAD_POINT)?;
                expect("a commitment of small or mixed order", aggregate(&list, &[(a.id, [1; 32]), (b.id, [1; 32])], &vs)?, BAD_POINT)?;
            }
            // The aggregator has another verifying share for b.
            6 => {
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                let zb = ok("share", sign(&nb, &cb, b, &signers)?)?;
                let wrong: Vec<Entry> =
                    vs.iter().map(|(id, v)| if *id == b.id { (*id, other_point(rng, v)) } else { (*id, *v) }).collect();
                // The signature itself is good: the shares are not checked.
                let sig = ok("aggregate", aggregate(&signers, &[(a.id, za), (b.id, zb)], &wrong)?)?;
                if !rust::ed_verify(key, msg, &sig) {
                    return Err("ed25519-dalek refuses the signature".into());
                }
                // With a's share wrong too, the check of shares runs: a is
                // named if it comes first, else b, whose verifying share is
                // not its own.
                let mut bad = za;
                bad[0] ^= 1;
                if rust::sc(7, &bad, &bad).0 == YES {
                    expect("a wrong verifying share", aggregate(&signers, &[(a.id, bad), (b.id, zb)], &wrong)?, invalid_share(first))?;
                }
            }
            // The list has another commitment for a than its nonces'.
            7 => {
                let mut c = ca;
                let half = 32 * rng.below(2) as usize;
                let p = other_point(rng, &ca[half..half + 32]);
                c[half..half + 32].copy_from_slice(&p);
                expect_share("not its own commitment", sign(&na, &ca, a, &[(a.id, c), (b.id, cb)])?, INCORRECT_COMMITMENT)?;
            }
            // a is not among the signers.
            8 => {
                let other = loop {
                    let id = 1 + rng.below(65535) as u16;
                    if id != a.id && id != b.id {
                        break id;
                    }
                };
                expect_share("not among the signers", sign(&na, &ca, a, &[(other, ca), (b.id, cb)])?, MISSING_COMMITMENT)?;
            }
            // Fewer signers than the threshold.
            9 => {
                expect_share("one signer", sign(&na, &ca, a, &[(a.id, ca)])?, TOO_FEW_COMMITMENTS)?;
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                expect("one share", aggregate(&[(a.id, ca)], &[(a.id, za)], &vs)?, TOO_FEW_SHARES)?;
                expect("a share missing", aggregate(&signers, &[(a.id, za)], &vs)?, UNKNOWN_IDENTIFIER)?;
            }
            // The message the aggregator has is not the one signed.
            _ => {
                let za = ok("share", sign(&na, &ca, a, &signers)?)?;
                let zb = ok("share", sign(&nb, &cb, b, &signers)?)?;
                let mut other = msg.to_vec();
                other.push(1);
                let shares = [(a.id, za), (b.id, zb)];
                let got = same(
                    "aggregate",
                    blood::aggregate(&signers, &other, &shares, key, &vs, 2),
                    rust::aggregate(&signers, &other, &shares, key, &vs, 2),
                )?;
                expect("another message", got, invalid_share(first))?;
            }
        }
        Ok(())
    });
    println!("  by kind: {:?}", kinds.iter().map(|k| k.load(Ordering::Relaxed)).collect::<Vec<_>>());
    assert!(n >= scale(20_000));
}

/// Inputs that one check alone refuses: a signer twice, a signer 0, a share of
/// l or more, a signer whose verifying share is not known though every signature
/// share is good, and moved keys that end at the identity.
#[test]
fn frost_refuses_what_one_check_refuses() {
    // l, little-endian: s + l is the same scalar, written otherwise.
    const L: [u8; 32] = [
        0xed, 0xd3, 0xf5, 0x5c, 0x1a, 0x63, 0x12, 0x58, 0xd6, 0x9c, 0xf7, 0xa2, 0xde, 0xf9, 0xde, 0x14, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0x10,
    ];
    let plus_l = |s: &[u8; 32]| {
        let (mut o, mut c) = ([0u8; 32], 0u16);
        for i in 0..32 {
            c += s[i] as u16 + L[i] as u16;
            o[i] = c as u8;
            c >>= 8;
        }
        o
    };
    run("frost: what one check refuses", scale(2_000), 10, |rng, _| {
        let d = deal(rng);
        let (key, msg) = (&d.key, &d.msg[..]);
        let (a, b) = (&d.members[d.a], &d.members[d.b]);
        let vs = entries(&d);
        let (ra, rb): ([u8; 64], [u8; 64]) = (rng.bytes(), rng.bytes());
        let (na, ca) = ok("commit", rust::commit(&a.secret, &ra))?;
        let (nb, cb) = ok("commit", rust::commit(&b.secret, &rb))?;
        let signers = [(a.id, ca), (b.id, cb)];
        let refused = |what: &str, got: Result<(), i64>, want: i64| {
            if got == Err(want) { Ok(()) } else { Err(format!("{what}: {got:?}, not {want}")) }
        };
        let sign = |m: &Member, list: &[Signer]| {
            same("share", blood::sign(&na, &ca, m, key, 2, list, msg), rust::sign(&na, &ca, m, key, 2, list, msg))
        };
        let aggregate = |list: &[Signer], shares: &[Entry], vs: &[Entry]| {
            same("aggregate", blood::aggregate(list, msg, shares, key, vs, 2), rust::aggregate(list, msg, shares, key, vs, 2))
        };
        let za = ok("share", sign(a, &signers)?)?;
        let zb = ok("share", rust::sign(&nb, &cb, b, key, 2, &signers, msg))?;
        let good = [(a.id, za), (b.id, zb)];
        ok("aggregate", aggregate(&signers, &good, &vs)?)?;

        for list in [vec![(a.id, ca), (a.id, ca)], vec![(a.id, ca), (b.id, cb), (b.id, ca)]] {
            refused("a signer twice", sign(a, &list)?.map(drop), DUPLICATE)?;
            let shares: Vec<Entry> = list.iter().map(|(id, _)| (*id, za)).collect();
            refused("a signer twice", aggregate(&list, &shares, &vs)?.map(drop), DUPLICATE)?;
        }
        refused("a signer 0", sign(a, &[(a.id, ca), (0, cb)])?.map(drop), BAD_IDENTIFIER)?;
        let over = Member { secret: plus_l(&a.secret), ..a.clone() };
        refused("a share of l or more", sign(&over, &signers)?.map(drop), BAD_SCALAR)?;
        let without: Vec<Entry> = vs.iter().filter(|(id, _)| *id != b.id).cloned().collect();
        refused("no verifying share for a signer", aggregate(&signers, &good, &without)?.map(drop), UNKNOWN_IDENTIFIER)?;
        let stranger = [(a.id, za), (if a.id.max(b.id) < 65535 { a.id.max(b.id) + 1 } else { a.id.min(b.id) - 1 }, zb)];
        refused("a share of nobody's", aggregate(&signers, &stranger, &vs)?.map(drop), UNKNOWN_IDENTIFIER)?;

        // The core's moved keys.
        let key_id: [u8; 16] = rng.bytes();
        let package = |id: u16, share: &[u8; 32], verifying: &[u8; 32]| {
            same(
                "key package",
                blood::key_package(id, share, key, verifying, &key_id),
                rust::key_package(id, share, key, verifying, &key_id),
            )
        };
        ok("key package", package(a.id, &a.secret, &a.verifying_share)?)?;
        refused("identifier 0", package(0, &a.secret, &a.verifying_share)?.map(drop), BAD_IDENTIFIER)?;
        refused("a root share of l or more", package(a.id, &plus_l(&a.secret), &a.verifying_share)?.map(drop), BAD_SCALAR)?;
        // -t B, which the move takes to the identity.
        let tb = rust::pt(5, &[0; 32], &[0; 32], &rust::tweak(key, &key_id)).1;
        let minus = rust::pt(3, &tb, &[0; 32], &[0; 32]).1;
        refused("moved to the identity", package(a.id, &a.secret, &minus)?.map(drop), BAD_POINT)
    });
}
