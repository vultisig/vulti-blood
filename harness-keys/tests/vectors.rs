//! The vectors typed into blood/keys/keys_tests.blood, each also asked of
//! the Rust crates here, and what each operation answers to arguments that
//! are wrong, beside crypto-seam's answer to the same.

use vk_keys::seam::Seam;
use vk_keys::{blood, rust, BAD_ARG, DECRYPT, MALFORMED, TOO_SMALL, WRONG_KIND};

const KEY_HEX: &[u8] = b"808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f";
const SUNSCREEN: &[u8] = b"Ladies and Gentlemen of the class of '99: If I could offer you only one tip for the future, sunscreen would be it.";
const SUNSCREEN_CT: &str = "bd6d179d3e83d43b9576579493c0e939572a1700252bfaccbed2902c21396cbb731c7f1b0b4aa6440bf3a82f4eda7e39ae64c6708c54c216cb96b72e1213b4522f8c9ba40db5d945b11b69b982c1bb9e3f3fac2bc369488f76b2383565d3fff921f9664c97637da9768812f615c68b13b52e";
const SUNSCREEN_TAG: &str = "c0875924c1c7987947deafd8780acf49";

// draft-irtf-cfrg-xchacha-03 §A.3.1: the nonce is the stream's first 24 bytes.
#[test]
fn the_drafts_vector_with_a_drawn_nonce() {
    let nonce: Vec<u8> = (0x40..0x58).collect();
    let aad = hex::decode("50515253c0c1c2c3c4c5c6c7").unwrap();
    let mut b = [0u8; 154];
    assert_eq!(blood::t_seal(&nonce, 0, KEY_HEX, &aad, SUNSCREEN, &mut b), 154);
    let mut r = [0u8; 154];
    assert_eq!(rust::seal(&rust::key_of(KEY_HEX), &mut rust::Stream::new(&nonce), &aad, SUNSCREEN, &mut r), 154);
    for sealed in [&b, &r] {
        assert_eq!(&sealed[..24], &nonce[..]);
        assert_eq!(hex::encode(&sealed[24..138]), SUNSCREEN_CT);
        assert_eq!(hex::encode(&sealed[138..]), SUNSCREEN_TAG);
    }
}

// RFC 4231 cases 1 and 2 on the Rust side (Blood's are in keys_tests.blood,
// where a key need not be 32 bytes), and a 32-byte key on both.
#[test]
fn hmac_vectors() {
    assert_eq!(hex::encode(rust::hmac(&[0x0b; 20], b"Hi There")), "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7");
    assert_eq!(
        hex::encode(rust::hmac(b"Jefe", b"what do ya want for nothing?")),
        "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    );
    let mut b = [0u8; 32];
    assert_eq!(blood::hmac(KEY_HEX, b"what do ya want for nothing?", &mut b), 32);
    assert_eq!(b, rust::hmac(&rust::key_of(KEY_HEX), b"what do ya want for nothing?"));
}

// RFC 5869 A.3: its first 32 bytes.
#[test]
fn hkdf_vector() {
    let want = "8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d";
    assert_eq!(hex::encode(rust::hkdf32(&[0x0b; 22], b"")), want);
    let mut b = [0u8; 32];
    assert_eq!(blood::hkdf_tag(&[0x0b; 22], b"", &mut b), 32);
    assert_eq!(hex::encode(b), want);
}

#[test]
fn the_stream() {
    let seed = [1u8, 2, 3, 4, 5];
    let mut b = [0u8; 43];
    assert_eq!(blood::t_random(&seed, 0, &mut b), 43);
    let mut c0 = seed.to_vec();
    c0.extend(0u64.to_le_bytes());
    let mut c1 = seed.to_vec();
    c1.extend(1u64.to_le_bytes());
    assert_eq!(&b[..5], &seed);
    assert_eq!(&b[5..37], &rust::sha256(&c0));
    assert_eq!(&b[37..], &rust::sha256(&c1)[..6]);
}

/// Wrong arguments: Blood's answer, what the Rust seam's code says for the
/// same, and (when it is built) the Rust seam's own answer.
#[test]
fn wrong_arguments_get_the_seams_codes() {
    let seam = Seam::load();
    let mut sealed = [0u8; 45];
    assert_eq!(blood::t_seal(b"seed", 0, KEY_HEX, b"aad", b"plain", &mut sealed), 45);
    let shared = [7u8; 32];
    let mut checks: Vec<(&str, i64, i64, Option<i64>)> = Vec::new();
    let mut room = [0xa5u8; 64];
    let s = seam.as_ref();

    checks.push(("seal: room one byte short", blood::seal(KEY_HEX, b"aad", b"plain", &mut room[..44]), TOO_SMALL, s.map(|s| s.seal(KEY_HEX, b"aad", b"plain", &mut [0u8; 44]))));
    checks.push(("seal: a key that is no hex", blood::seal(b"none", b"aad", b"plain", &mut room[..45]), MALFORMED, s.map(|s| s.seal(b"none", b"aad", b"plain", &mut [0u8; 45]))));
    assert!(room.iter().all(|v| *v == 0xa5), "a refused seal wrote");
    checks.push(("open: 39 bytes", blood::open(KEY_HEX, b"aad", &sealed[..39], &mut room), MALFORMED, s.map(|s| s.open(KEY_HEX, b"aad", &sealed[..39], &mut [0u8; 64]))));
    checks.push(("open: nothing", blood::open(KEY_HEX, b"aad", &[], &mut room), MALFORMED, s.map(|s| s.open(KEY_HEX, b"aad", &[], &mut [0u8; 64]))));
    checks.push(("open: room one byte short", blood::open(KEY_HEX, b"aad", &sealed, &mut room[..4]), TOO_SMALL, s.map(|s| s.open(KEY_HEX, b"aad", &sealed, &mut [0u8; 4]))));
    assert!(room.iter().all(|v| *v == 0xa5), "a refused open wrote");
    checks.push(("open: 44 of the 45 bytes", blood::open(KEY_HEX, b"aad", &sealed[..44], &mut room), DECRYPT, s.map(|s| s.open(KEY_HEX, b"aad", &sealed[..44], &mut [0u8; 64]))));
    checks.push(("open: another aad", blood::open(KEY_HEX, b"aae", &sealed, &mut room), DECRYPT, s.map(|s| s.open(KEY_HEX, b"aae", &sealed, &mut [0u8; 64]))));
    checks.push(("open: right", blood::open(KEY_HEX, b"aad", &sealed, &mut room), 5, s.map(|s| s.open(KEY_HEX, b"aad", &sealed, &mut [0u8; 64]))));
    checks.push(("open: an empty plaintext", {
        let mut e = [0u8; 40];
        assert_eq!(blood::t_seal(b"seed", 0, KEY_HEX, b"", b"", &mut e), 40);
        blood::open(KEY_HEX, b"", &e, &mut [])
    }, 0, s.map(|s| {
        let mut e = [0u8; 40];
        s.seed(b"seed");
        assert_eq!(s.seal(KEY_HEX, b"", b"", &mut e), 40);
        s.seed(&[]);
        s.open(KEY_HEX, b"", &e, &mut [])
    })));
    let mut room = [0xa5u8; 64];
    checks.push(("hex: room for 63 digits", blood::hex_round(KEY_HEX, &mut room[..63]), TOO_SMALL, s.map(|s| s.hex_round(KEY_HEX, &mut [0u8; 63]))));
    checks.push(("hex: of a derived key", blood::hkdf_key_hex(&shared, b"info", &mut room), WRONG_KIND, s.map(|s| s.hkdf_key_hex(&shared, b"info", &mut [0u8; 64]))));
    checks.push(("hex: of a derived key, room short too", blood::hkdf_key_hex(&shared, b"info", &mut room[..3]), WRONG_KIND, s.map(|s| s.hkdf_key_hex(&shared, b"info", &mut [0u8; 3]))));
    checks.push(("hmac: room for 31 bytes", blood::hmac(KEY_HEX, b"data", &mut room[..31]), TOO_SMALL, s.map(|s| s.hmac(KEY_HEX, b"data", &mut [0u8; 31]))));
    checks.push(("hkdf tag: room for 31 bytes", blood::hkdf_tag(&shared, b"info", &mut room[..31]), TOO_SMALL, s.map(|s| s.hkdf_tag(&shared, b"info", &mut [0u8; 31]))));
    assert!(room.iter().all(|v| *v == 0xa5), "a refused call wrote");
    checks.push(("verify: a tag of 31 bytes", blood::hmac_verify(KEY_HEX, b"data", &[0u8; 31]), DECRYPT, s.map(|s| s.hmac_verify(KEY_HEX, b"data", &[0u8; 31]))));
    checks.push(("verify: no tag", blood::hmac_verify(KEY_HEX, b"data", &[]), DECRYPT, s.map(|s| s.hmac_verify(KEY_HEX, b"data", &[]))));
    checks.push(("random: 1 MiB and a byte", blood::random(&mut vec![0u8; (1 << 20) + 1]), BAD_ARG, s.map(|s| s.random(&mut vec![0u8; (1 << 20) + 1]))));
    checks.push(("random: 1 MiB", blood::random(&mut vec![0u8; 1 << 20]), 1 << 20, s.map(|s| s.random(&mut vec![0u8; 1 << 20]))));

    let mut bad = 0;
    for (what, got, want, seam_says) in &checks {
        let ok = got == want && seam_says.map_or(true, |s| s == *got);
        bad += !ok as u32;
        println!("{} {what}: blood {got}, expected {want}, crypto-seam {}", if ok { "ok  " } else { "FAIL" }, seam_says.map_or("not built".into(), |s| s.to_string()));
    }
    assert_eq!(bad, 0);
}
