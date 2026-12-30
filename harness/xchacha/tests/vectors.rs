//! The published vectors blood/xchacha/xchacha_tests.blood has, against the
//! Rust crates and against Blood: a vector typed wrong fails here on the
//! Rust side, whatever Blood says.

use vx_xchacha::{blood, hex, rust, unhex, BAD_ARG, DECRYPT, MALFORMED, TOO_LONG, TOO_SMALL};

const SUNSCREEN: &[u8] = b"Ladies and Gentlemen of the class of '99: If I could offer you only one tip for the future, sunscreen would be it.";
const SUNSCREEN_CT: &str = "bd6d179d3e83d43b9576579493c0e939572a1700252bfaccbed2902c21396cbb731c7f1b0b4aa6440bf3a82f4eda7e39ae64c6708c54c216cb96b72e1213b4522f8c9ba40db5d945b11b69b982c1bb9e3f3fac2bc369488f76b2383565d3fff921f9664c97637da9768812f615c68b13b52e";
const SUNSCREEN_TAG: &str = "c0875924c1c7987947deafd8780acf49";

fn counting(first: u8, n: usize) -> Vec<u8> {
    (0..n).map(|i| first.wrapping_add(i as u8)).collect()
}

// draft-irtf-cfrg-xchacha-03 §2.2.1
#[test]
fn hchacha20_draft_vector() {
    let key: [u8; 32] = counting(0, 32).try_into().unwrap();
    let nonce: [u8; 16] = unhex("000000090000004a0000000031415927").try_into().unwrap();
    let want = "82413b4227b27bfed30e42508a877d73a0f9e4d58a74a853c12ec41326d3ecdc";
    let mut r = [0u8; 32];
    rust::hchacha20(&key, &nonce, &mut r);
    assert_eq!(hex(&r), want, "rust");
    let mut b = [0u8; 32];
    assert_eq!(blood::hchacha20(&key, &nonce, &mut b), 32);
    assert_eq!(hex(&b), want, "blood");
}

// draft-irtf-cfrg-xchacha-03 §A.3.1
#[test]
fn aead_draft_vector() {
    let key: [u8; 32] = counting(0x80, 32).try_into().unwrap();
    let nonce: [u8; 24] = counting(0x40, 24).try_into().unwrap();
    let aad = unhex("50515253c0c1c2c3c4c5c6c7");
    let want = [hex(&nonce), SUNSCREEN_CT.into(), SUNSCREEN_TAG.into()].concat();
    let mut r = vec![0u8; SUNSCREEN.len() + 40];
    rust::seal(&key, &nonce, &aad, SUNSCREEN, &mut r);
    assert_eq!(hex(&r), want, "rust");
    let mut b = vec![0u8; SUNSCREEN.len() + 40];
    assert_eq!(blood::seal(&key, &nonce, &aad, SUNSCREEN, &mut b), 154);
    assert_eq!(hex(&b), want, "blood");
    let mut p = vec![0u8; SUNSCREEN.len()];
    assert_eq!(blood::open(&key, &aad, &r, &mut p), 114);
    assert_eq!(p, SUNSCREEN);
}

// RFC 5869 A.1 to A.3
#[test]
fn hkdf_rfc5869() {
    let cases: [(Vec<u8>, Vec<u8>, Vec<u8>, &str); 3] = [
        (counting(0, 13), vec![0x0b; 22], counting(0xf0, 10),
         "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"),
        (counting(0x60, 80), counting(0, 80), counting(0xb0, 80),
         "b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87"),
        (vec![], vec![0x0b; 22], vec![],
         "8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8"),
    ];
    for (i, (salt, ikm, info, want)) in cases.iter().enumerate() {
        let n = want.len() / 2;
        let mut r = vec![0u8; n];
        assert!(rust::hkdf(salt, ikm, info, &mut r));
        assert_eq!(&hex(&r), want, "rust, case {}", i + 1);
        let mut b = vec![0u8; n];
        assert_eq!(blood::hkdf(salt, ikm, info, &mut b), n as i64);
        assert_eq!(&hex(&b), want, "blood, case {}", i + 1);
    }
}

/// The lengths of the task, to the byte, both directions: 0, 1, 63, 64, 65,
/// 16 KiB, 1 MiB, and their neighbours.
#[test]
fn boundary_lengths_agree() {
    let mut rng = vx_xchacha::Rng::new(0x626f756e64617279);
    for n in [0usize, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 191, 192, 193, 255, 256, 257,
              511, 512, 513, 1023, 1024, 1025, 16383, 16384, 16385, 65535, 65536, 65537, 1048575, 1048576, 1048577] {
        for aad_len in [0usize, 1, 15, 16, 17, 300] {
            let key: [u8; 32] = rng.bytes(32).try_into().unwrap();
            let nonce: [u8; 24] = rng.bytes(24).try_into().unwrap();
            let aad = rng.bytes(aad_len);
            let plain = rng.bytes(n);
            let mut r = vec![0u8; n + 40];
            let mut b = vec![0u8; n + 40];
            rust::seal(&key, &nonce, &aad, &plain, &mut r);
            assert_eq!(blood::seal(&key, &nonce, &aad, &plain, &mut b), (n + 40) as i64, "n={n}");
            assert!(r == b, "sealed differs at n={n} aad={aad_len}");
            let mut p = vec![0xa5u8; n];
            assert_eq!(blood::open(&key, &aad, &r, &mut p), n as i64);
            assert!(p == plain, "opened differs at n={n} aad={aad_len}");
            let mut q = vec![0u8; n];
            assert!(rust::open(&key, &aad, &b, &mut q) && q == plain);
        }
    }
}

/// What the C functions answer to arguments that are not a call.
#[test]
fn blood_refuses_what_is_not_a_call() {
    let key = [7u8; 32];
    let nonce = [9u8; 24];
    let mut out = vec![0xa5u8; 200];
    assert_eq!(blood::seal(&key[..31], &nonce, b"", b"abc", &mut out), BAD_ARG);
    assert_eq!(blood::seal(&key, &nonce[..23], b"", b"abc", &mut out), BAD_ARG);
    assert_eq!(blood::seal(&key, &nonce, b"", b"abc", &mut out[..42]), TOO_SMALL);
    assert!(out.iter().all(|&x| x == 0xa5), "a refused seal wrote");
    assert_eq!(blood::seal(&key, &nonce, b"", b"abc", &mut out), 43);
    let sealed = out[..43].to_vec();
    let mut p = vec![0xa5u8; 16];
    assert_eq!(blood::open(&key[..31], b"", &sealed, &mut p), BAD_ARG);
    assert_eq!(blood::open(&key, b"", &sealed[..39], &mut p), MALFORMED);
    assert_eq!(blood::open(&key, b"", &sealed, &mut p[..2]), TOO_SMALL);
    assert!(p.iter().all(|&x| x == 0xa5), "a refused open wrote");
    assert_eq!(blood::open(&key, b"x", &sealed, &mut p), DECRYPT);
    assert!(p.iter().all(|&x| x == 0), "a failed open left bytes in the room");
    assert_eq!(blood::open(&key, b"", &sealed, &mut p), 3);
    assert_eq!(&p[..3], b"abc");
    let mut h = [0u8; 32];
    assert_eq!(blood::hchacha20(&key, &nonce[..15], &mut h), BAD_ARG);
    assert_eq!(blood::hchacha20(&key, &nonce[..16], &mut h[..31]), TOO_SMALL);
    let mut okm = vec![0u8; 8161];
    assert_eq!(blood::hkdf(b"", b"k", b"", &mut okm), TOO_LONG);
    assert!(!rust::hkdf(b"", b"k", b"", &mut okm));
    assert_eq!(blood::hkdf(b"", b"k", b"", &mut okm[..8160]), 8160);
    assert_eq!(blood::hkdf(b"", b"", b"", &mut okm[..0]), 0);
    assert_eq!(blood::last_trap(), 0);
}
