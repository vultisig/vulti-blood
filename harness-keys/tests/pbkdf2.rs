//! PBKDF2-HMAC-SHA256 of blood/keys/pbkdf2.blood against two Rust
//! references: emergency.rs's own loop on sha2's compression function
//! (`rust::stretch`, powers of two) and RFC 8018 written out with the `hmac`
//! crate (`rust::pbkdf2`, any count).
//!     VK_SEED=<seed> VK_FIRST=<case> VK_CASES=1 cargo test --offline --release --test pbkdf2 <test>

use vk_keys::{blood, env, rust, Rng, Tally, BAD_ARG, TOO_SMALL};

/// PBKDF2-HMAC-SHA256, 32 bytes: the answers to RFC 6070's inputs (that RFC
/// is SHA-1; these are the SHA-256 answers in common use) and RFC 7914 §11's
/// first vector, cut to its first block. Typed from memory in
/// blood/keys/keys_tests.blood: here both Rust references must give them too.
const VECTORS: [(&str, &str, u32, &str); 5] = [
    ("password", "salt", 1, "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"),
    ("password", "salt", 2, "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43"),
    ("password", "salt", 4096, "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a"),
    ("passwd", "salt", 1, "55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc"),
    // RFC 6070's fourth input: 2^24 iterations, also the most `open` accepts.
    ("password", "salt", 16777216, "cf81c66fe8cfc04d1f31ecb65dab4089f7f179e89b3b0bcb17ad10e3ac6eba46"),
];

#[test]
fn vectors() {
    for (p, s, n, want) in VECTORS {
        let mut out = [0u8; 32];
        assert_eq!(blood::pbkdf2(p.as_bytes(), s.as_bytes(), n, &mut out), 32, "blood, {n} iterations");
        assert_eq!(hex::encode(out), want, "blood, {n} iterations");
        if n <= 4096 {
            assert_eq!(hex::encode(rust::pbkdf2(p.as_bytes(), s.as_bytes(), n)), want, "rust (hmac), {n} iterations");
        }
        if n.is_power_of_two() {
            let log2 = n.trailing_zeros() as u8;
            assert_eq!(hex::encode(rust::stretch(p.as_bytes(), s.as_bytes(), log2)), want, "rust (emergency.rs), 2^{log2}");
            let mut o2 = [0u8; 32];
            assert_eq!(blood::stretch(p.as_bytes(), s.as_bytes(), log2, &mut o2), 32);
            assert_eq!(o2, out, "blood stretch, 2^{log2}");
        }
    }
    println!("pbkdf2 vectors: {} pass on blood and on rust (the last, 2^24, on emergency.rs's loop only)", VECTORS.len());
}

/// 1, 2, 1000 and the real count, on one input of the emergency key's shapes.
#[test]
fn the_named_counts() {
    let pass = b"correct horse battery staple";
    let salt: Vec<u8> = (0x10..0x20).collect();
    for n in [1u32, 2, 1000, 1 << 20] {
        let mut out = [0u8; 32];
        assert_eq!(blood::pbkdf2(pass, &salt, n, &mut out), 32);
        if n.is_power_of_two() {
            assert_eq!(out, rust::stretch(pass, &salt, n.trailing_zeros() as u8), "emergency.rs, {n}");
        }
        if n <= 1000 {
            assert_eq!(out, rust::pbkdf2(pass, &salt, n), "hmac, {n}");
        }
    }
    // The two Rust references agree with each other at the real count.
    assert_eq!(rust::stretch(pass, &salt, 20), rust::pbkdf2(pass, &salt, 1 << 20));
    println!("pbkdf2 at 1, 2, 1000 and 2^20: blood equals rust");
}

#[test]
fn refusals() {
    let mut out = [0xa5u8; 32];
    assert_eq!(blood::pbkdf2(b"p", b"s", 0, &mut out), BAD_ARG);
    assert_eq!(blood::stretch(b"p", b"s", 32, &mut out), BAD_ARG);
    assert_eq!(blood::stretch(b"p", b"s", 255, &mut out), BAD_ARG);
    assert_eq!(blood::pbkdf2(b"p", b"s", 1, &mut out[..31]), TOO_SMALL);
    assert_eq!(out, [0xa5u8; 32]);
    // 2^31, the most a u32 count holds, is accepted (not run: it is hours).
}

/// Passphrases and salts of every length around a SHA-256 block, at counts
/// that take microseconds: half at any count from 1 to 300 (against the hmac
/// crate), half at a power of two up to 2^10 (against emergency.rs's loop).
#[test]
fn random_at_reduced_counts() {
    let seed = env("VK_SEED", 0x564b_2d50_424b_4446);
    let first = env("VK_FIRST", 0);
    let cases = env("VK_PBKDF2_CASES", 2000);
    let mut t = Tally::new("random_at_reduced_counts", seed);
    let (mut any, mut pow2, mut long_pass, mut iterations) = (0u64, 0u64, 0u64, 0u64);
    for i in first..first + cases {
        let mut rng = Rng::for_case(seed, i);
        let pl = if rng.upto(3) == 0 { [0, 1, 31, 32, 33, 55, 56, 63, 64, 65, 100, 200][rng.upto(11) as usize] } else { rng.upto(100) };
        let sl = if rng.upto(3) == 0 { 16 } else { rng.upto(80) };
        let pass = rng.bytes(pl as usize);
        let salt = rng.bytes(sl as usize);
        long_pass += (pl > 64) as u64;
        let mut out = [0xa5u8; 32];
        if rng.upto(1) == 0 {
            let n = 1 + rng.upto(299) as u32;
            t.code(i, "blood's count", blood::pbkdf2(&pass, &salt, n, &mut out), 32);
            t.same(i, "blood and rust (hmac)", &out, &rust::pbkdf2(&pass, &salt, n));
            any += 1;
            iterations += n as u64;
        } else {
            let log2 = rng.upto(10) as u8;
            t.code(i, "blood's count", blood::stretch(&pass, &salt, log2, &mut out), 32);
            t.same(i, "blood and rust (emergency.rs)", &out, &rust::stretch(&pass, &salt, log2));
            pow2 += 1;
            iterations += 1 << log2;
        }
    }
    println!(
        "pbkdf2 random: seed {seed:#x}, cases {first}..{}: any count 1..300 {any}, 2^0..2^10 {pow2}, \
         passphrases over 64 bytes {long_pass}, {iterations} iterations in all; mismatches {}",
        first + cases,
        t.mismatches
    );
    t.finish();
}

/// The real thing: 2^20 iterations, a 16-byte salt, 20 random passphrases.
#[test]
fn random_at_the_real_count() {
    let seed = env("VK_SEED", 0x564b_2d50_424b_4446);
    let cases = env("VK_PBKDF2_REAL", 20);
    let mut t = Tally::new("random_at_the_real_count", seed);
    for i in 0..cases {
        let mut rng = Rng::for_case(seed ^ 0x7777, i);
        // 8 bytes is the shortest the core takes; one in four is past a block.
        let pass = if i % 4 == 3 { rng.some(65, 120) } else { rng.some(8, 64) };
        let salt = rng.bytes(16);
        let mut out = [0xa5u8; 32];
        t.code(i, "blood's count", blood::stretch(&pass, &salt, 20, &mut out), 32);
        t.same(i, "blood and rust (emergency.rs) at 2^20", &out, &rust::stretch(&pass, &salt, 20));
    }
    println!("pbkdf2 at 2^20: {cases} random passphrases, 16-byte salts; mismatches {}", t.mismatches);
    t.finish();
}
