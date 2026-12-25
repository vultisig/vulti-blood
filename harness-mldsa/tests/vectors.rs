//! Known answers. Built for ML-DSA-65 only (the other sets skip).
//!
//! 1. The one published vector on this machine: the IETF LAMPS example key
//!    (seed 00 01 .. 1f and its public key), in ../vectors.
//! 2. Fixed inputs in the shapes Vulti's core uses (pq_identity.rs: the key
//!    pair from a 32-byte seed, a signature under the context
//!    `vulti/id/v3` or `vulti/retire/v3` with 32 bytes of randomness),
//!    named by SHA3-256 digests. The digests below are asserted here against
//!    libcrux and against Blood, and blood/mldsa/mldsa_tests.blood asserts
//!    the same digests on its own: so the Blood package's own tests are
//!    tied to libcrux without the harness.

use vd_mldsa::{blood, digest, params, rust, unhex, ML_DSA_65, OK};

fn unbase64(text: &str) -> Vec<u8> {
    let mut out = Vec::new();
    let (mut acc, mut bits) = (0u32, 0);
    for c in text.bytes() {
        let v = match c {
            b'A'..=b'Z' => c - b'A',
            b'a'..=b'z' => c - b'a' + 26,
            b'0'..=b'9' => c - b'0' + 52,
            b'+' => 62,
            b'/' => 63,
            _ => continue,
        };
        acc = (acc << 6) | v as u32;
        bits += 6;
        if bits >= 8 {
            bits -= 8;
            out.push((acc >> bits) as u8);
        }
    }
    out
}

fn pem(file: &str) -> Vec<u8> {
    let path = format!("{}/vectors/{file}", env!("CARGO_MANIFEST_DIR"));
    let text = std::fs::read_to_string(&path).unwrap_or_else(|e| panic!("{path}: {e}"));
    let body: String = text.lines().filter(|l| !l.starts_with("-----")).collect();
    unbase64(&body)
}

#[test]
fn the_lamps_example_key() {
    let p = params();
    if p != ML_DSA_65 {
        println!("skipped: built for {}", p.name());
        return;
    }
    // PrivateKeyInfo { 0, id-ml-dsa-65, [0] seed }: the seed is the last 32 bytes.
    let der = pem("ML-DSA-65-seed.priv");
    let oid = unhex("0609608648016503040312");
    assert!(der.windows(oid.len()).any(|w| w == oid), "not an id-ml-dsa-65 key");
    let seed: [u8; 32] = der[der.len() - 32..].try_into().unwrap();
    assert_eq!(seed, std::array::from_fn(|i| i as u8), "the example seed is 00..1f");
    assert_eq!(der[der.len() - 34..der.len() - 32], [0x80, 0x20]);
    // SubjectPublicKeyInfo { id-ml-dsa-65, BIT STRING }: the key is the last 1952 bytes.
    let spki = pem("ML-DSA-65.pub");
    assert!(spki.windows(oid.len()).any(|w| w == oid));
    assert_eq!(spki.len(), 22 + 1952);
    assert_eq!(spki[17..22], [0x03, 0x82, 0x07, 0xa1, 0x00], "BIT STRING of 1953 bytes");
    let want = &spki[22..];

    let (mut pk, mut sk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    assert_eq!(blood::keygen(&seed, &mut pk, &mut sk), OK);
    assert!(pk == want, "Blood: public key of the LAMPS example");
    let (mut rpk, mut rsk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    rust::keygen(&p, seed, &mut rpk, &mut rsk);
    assert!(rpk == want, "libcrux: public key of the LAMPS example");
    assert!(sk == rsk);
    println!("lamps example: sha3-256(pk) = {}", digest(want));
}

/// (seed byte pattern, context, message length, rnd byte) -> digests of
/// pk, sk and the signature. The same table is in mldsa_tests.blood.
const FIXED: [(u8, &str, usize, u8, &str, &str, &str); 4] = [
    (
        0, "vulti/id/v3", 0, 0,
        "1800725067e388d837d911fe4f66101cc1961b1bb755030dc574272cfb00013f",
        "4ecfbd119980b1090a7feda39c225539ffa3ef3ff673b239b60189bfd4541170",
        "f8cb2324d58966cbcfb20cba7cc26a9020dd0973caa8aab8f49c24157c6529f6",
    ),
    (
        0, "vulti/id/v3", 97, 0x55,
        "1800725067e388d837d911fe4f66101cc1961b1bb755030dc574272cfb00013f",
        "4ecfbd119980b1090a7feda39c225539ffa3ef3ff673b239b60189bfd4541170",
        "e269d6105df15cef0b97c153a83912e2b34a8a257de4851bbc7a63503656fee4",
    ),
    (
        1, "vulti/retire/v3", 64, 0xa7,
        "16d248ccc3ca9f97663c2e51e91c5f9419014b1345c07a074a0e27c3eba50636",
        "92ef0a2b03f10406a8e2c2a435ef6f25fdcd6b3d4dc3555ae42221e1d98e3f3d",
        "b4a77a41db08e57a272baaca0a20b4621c0a97ca5ff02299f5c8ff213690b2d9",
    ),
    (
        2, "", 2000, 0,
        "2296e53764bdeb125dfba09d26d58ada88aa06065368d26a2d08518eba1216e9",
        "8842c79b4dc4866c8b31fc9f302acb04de0aecbde62f02ddd2dd5f0fc0d978c6",
        "a041f35f3c661623c1f5068b3d418737dd5b48179f0c899758bfad13f55f5c43",
    ),
];

fn seed_of(tag: u8) -> [u8; 32] {
    // 0: 00..1f (the LAMPS seed); otherwise tag, tag+7, tag+14, ..
    std::array::from_fn(|i| if tag == 0 { i as u8 } else { tag.wrapping_add(7 * i as u8) })
}

#[test]
fn fixed_inputs_in_the_shapes_the_core_uses() {
    let p = params();
    if p != ML_DSA_65 {
        println!("skipped: built for {}", p.name());
        return;
    }
    for (n, &(tag, ctx, ml, rb, pk_d, sk_d, sig_d)) in FIXED.iter().enumerate() {
        let seed = seed_of(tag);
        let msg: Vec<u8> = (0..ml).map(|i| (i * 3 + n) as u8).collect();
        let rnd = [rb; 32];
        let (mut rpk, mut rsk, mut rsig) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len], vec![0u8; p.sig_len]);
        rust::keygen(&p, seed, &mut rpk, &mut rsk);
        assert_eq!(rust::sign(&p, &rsk, &msg, ctx.as_bytes(), rnd, &mut rsig), OK);
        let got = (digest(&rpk), digest(&rsk), digest(&rsig));
        if std::env::var("VD_PRINT").is_ok() {
            println!("ROW {n} {} {} {}", got.0, got.1, got.2);
            continue;
        }
        assert_eq!((got.0.as_str(), got.1.as_str(), got.2.as_str()), (pk_d, sk_d, sig_d), "libcrux, row {n}");

        let (mut bpk, mut bsk, mut bsig) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len], vec![0u8; p.sig_len]);
        assert_eq!(blood::keygen(&seed, &mut bpk, &mut bsk), OK);
        assert_eq!(blood::sign(&bsk, &msg, ctx.as_bytes(), &rnd, &mut bsig), OK);
        assert!(bpk == rpk && bsk == rsk && bsig == rsig, "Blood, row {n}");
        assert_eq!(blood::verify(&bpk, &msg, ctx.as_bytes(), &bsig), OK);
        // Under the core's other context the signature is refused.
        let other = if ctx == "vulti/id/v3" { "vulti/retire/v3" } else { "vulti/id/v3" };
        assert_ne!(blood::verify(&bpk, &msg, other.as_bytes(), &bsig), OK);
        assert_ne!(rust::verify(&p, &rpk, &msg, other.as_bytes(), &rsig), OK);
    }
}
