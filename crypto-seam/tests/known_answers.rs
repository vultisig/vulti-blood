//! Each function against answers that were not made by it. Where they are
//! from is said at each.

mod common;
use common::*;
use p256::elliptic_curve::sec1::ToSec1Point;
use vulti_crypto::*;

// FIPS 180-2, B.1 and B.2, and the empty message: sha2 0.10.9's own
// tests/data/sha256.blb has the first two of them.
#[test]
fn sha256() {
    for (m, want) in [
        ("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
        ("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
        (
            "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
        ),
    ] {
        let one = out(32, |o, n| unsafe { vc_sha256(m.as_ptr(), m.len(), o, n) });
        assert_eq!(one, Ok(hex(want)));
        // In parts, cut at every place.
        for cut in 0..=m.len() {
            let h = handle(vc_sha256_new());
            for part in [&m[..cut], &m[cut..]] {
                assert_eq!(unsafe { vc_sha256_update(h, part.as_ptr(), part.len()) }, 0);
            }
            assert_eq!(out(32, |o, n| unsafe { vc_sha256_finish(h, o, n) }), Ok(hex(want)));
        }
    }
}

// RFC 4231, cases 1 to 4, 6 and 7, as hmac 0.12.1's own
// tests/data/sha256.blb has them (case 5 is a cut tag, which Vulti never uses).
#[test]
fn hmac_sha256() {
    let cases: [(Vec<u8>, Vec<u8>, &str); 6] = [
        (vec![0x0b; 20], b"Hi There".to_vec(), "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"),
        (b"Jefe".to_vec(), b"what do ya want for nothing?".to_vec(), "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"),
        (vec![0xaa; 20], vec![0xdd; 50], "773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"),
        ((1..=25).collect(), vec![0xcd; 50], "82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"),
        (
            vec![0xaa; 131],
            b"Test Using Larger Than Block-Size Key - Hash Key First".to_vec(),
            "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54",
        ),
        (
            vec![0xaa; 131],
            b"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.".to_vec(),
            "9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2",
        ),
    ];
    for (key, data, want) in cases {
        let k = secret(0, &key);
        let mut t = out(32, |o, n| unsafe { vc_hmac_sha256(k, data.as_ptr(), data.len(), o, n) }).unwrap();
        assert_eq!(t, hex(want));
        let verify = |t: &[u8]| unsafe { vc_hmac_sha256_verify(k, data.as_ptr(), data.len(), t.as_ptr(), t.len()) };
        assert_eq!(verify(&t), 0);
        // A cut tag is not the tag, and nor is a changed one.
        assert_eq!(verify(&t[..31]), VC_DECRYPT);
        assert_eq!(verify(&[]), VC_DECRYPT);
        t[31] ^= 1;
        assert_eq!(verify(&t), VC_DECRYPT);
        assert_eq!(vc_release(k), 0);
    }
}

// RFC 5869, A.3 (no salt, no info), its first 32 bytes: hkdf 0.12.4's own
// tests/tests.rs has it as "Test Case 3".
#[test]
fn hkdf_sha256() {
    let z = secret(1, &[0x0b; 22]);
    let want = hex("8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d");
    assert_eq!(tag(z, b""), Ok(want.clone()));
    // The key under the same label is those bytes: it opens what they seal.
    let k = handle(unsafe { vc_hkdf_key(z, std::ptr::null(), 0) });
    let same = secret(0, &want);
    assert_eq!(xopen(same, b"a", &xseal(k, b"a", b"text").unwrap()), Ok(b"text".to_vec()));
    assert_ne!(tag(z, b"other"), Ok(want));
}

// draft-arciszewski-xchacha-03, A.1: chacha20poly1305 0.10.1's own
// tests/lib.rs, `mod xchacha20`.
#[test]
fn xchacha20poly1305() {
    let key = secret(0, &(0x80..=0x9f).collect::<Vec<u8>>());
    let aad = hex("50515253c0c1c2c3c4c5c6c7");
    let nonce = hex("404142434445464748494a4b4c4d4e4f5051525354555657");
    let plain = b"Ladies and Gentlemen of the class of '99: If I could offer you only one tip for the future, sunscreen would be it.";
    let sealed = [
        nonce.clone(),
        hex("bd6d179d3e83d43b9576579493c0e939572a1700252bfaccbed2902c21396cbb
             731c7f1b0b4aa6440bf3a82f4eda7e39ae64c6708c54c216cb96b72e1213b452
             2f8c9ba40db5d945b11b69b982c1bb9e3f3fac2bc369488f76b2383565d3fff9
             21f9664c97637da9768812f615c68b13b52e"),
        hex("c0875924c1c7987947deafd8780acf49"),
    ]
    .concat();
    assert_eq!(xopen(key, &aad, &sealed), Ok(plain.to_vec()));
    // The nonce is the first thing a seal draws.
    seed(&nonce);
    assert_eq!(xseal(key, &aad, plain), Ok(sealed.clone()));
    seed(&[]);
    // Every byte is under the tag.
    for i in 0..sealed.len() {
        let mut bad = sealed.clone();
        bad[i] ^= 0x10;
        assert_eq!(xopen(key, &aad, &bad), Err(VC_DECRYPT), "byte {i}");
    }
    assert_eq!(xopen(key, b"", &sealed), Err(VC_DECRYPT));
}

// RFC 9380, J.1.1 (P256_XMD:SHA-256_SSWU_RO_), the first three: p256 0.14.0's
// own src/arithmetic/hash2curve.rs. The sign byte is the parity of its P.y.
#[test]
fn hash_to_curve() {
    let suite = b"QUUX-V01-CS02-with-P256_XMD:SHA-256_SSWU_RO_";
    for (m, want) in [
        ("", "03 2c15230b26dbc6fc9a37051158c95b79656e17a1a920b11394ca91c44247d3e4"),
        ("abc", "02 0bb8b87485551aa43ed54f009230450b492fead5f1cc91658775dac4a3388a0f"),
        ("abcdef0123456789", "03 65038ac8f2b1def042a5df0b33b1f4eca6bff7cb0f9c6c1526811864e544ed80"),
    ] {
        assert_eq!(to_point(suite, m.as_bytes()), Ok(hex(want)));
        // The same point, given whole and given short.
        let whole = vulti_core::PublicKey::from_sec1_bytes(&hex(want)).unwrap().to_sec1_point(false);
        for p in [whole.as_bytes(), &hex(want)] {
            assert_eq!(out(33, |o, n| unsafe { vc_p256_point(p.as_ptr(), p.len(), o, n) }), Ok(hex(want)));
            assert_eq!(out(65, |o, n| unsafe { vc_p256_point(p.as_ptr(), p.len(), o, n) }), Ok(whole.as_bytes().to_vec()));
        }
    }
}

/// What an earlier build of Vulti wrote: three members of vulti-core's
/// tests/known_answers.json at the pin, copied.
fn vulti(name: &str) -> String {
    let v: serde_json::Value = serde_json::from_str(include_str!("data/known_answers.json")).unwrap();
    v[name].as_str().unwrap().to_owned()
}

// tests/known_answers.rs, "P-256 seal": sealed to the scalar 0x5eed.
#[test]
fn a_seal_of_an_earlier_vulti_opens() {
    let mut scalar = [0u8; 32];
    scalar[30..].copy_from_slice(&[0x5e, 0xed]);
    let sealed = hex(&vulti("sealed1"));
    let point = out(33, |o, n| unsafe { vc_seal_ephemeral(sealed.as_ptr(), sealed.len(), o, n) }).unwrap();
    assert_eq!(point, sealed[..33]);
    let z = handle(ecdh(device(&scalar), &point));
    let own = device_public(&scalar);
    assert_eq!(open(z, &own, b"known answer aad", &sealed), Ok(b"known answer plaintext".to_vec()));
    assert_eq!(open(z, &own, b"another aad", &sealed), Err(VC_DECRYPT));
}

// tests/known_answers.rs, "the quick store's login": hash to curve, the
// device's answer, both HKDF labels and the cipher, together.
#[test]
fn a_quick_slot_of_an_earlier_vulti_opens() {
    let key = hex("1c9a4e335d7108e26b0f92a417c83e5529d06a814fb31277e9056ca1389d4210");
    let device = device(&key);
    let public: String = serde_json::from_str(&vulti("device_public")).unwrap();
    assert!(public.to_lowercase().contains(&hex::encode(&device_public(&key)[1..])));
    let store: serde_json::Value = serde_json::from_str(&vulti("quick")).unwrap();
    let point = to_point(b"vulti/quick/v1/P256_XMD:SHA-256_SSWU_RO_", b"name:example").unwrap();
    let z = handle(ecdh(device, &point));
    let tag = hex::encode(tag(z, b"vulti/quick/host-tag/v2:example.com").unwrap());
    let info = b"vulti/quick/host-key/v2:example.com";
    let k = handle(unsafe { vc_hkdf_key(z, info.as_ptr(), info.len()) });
    let plain = xopen(k, b"", &hex(store["slots"][&tag].as_str().expect("the slot is there"))).unwrap();
    let len = u32::from_be_bytes(plain[..4].try_into().unwrap()) as usize;
    let creds: serde_json::Value = serde_json::from_slice(&plain[4..4 + len]).unwrap();
    assert_eq!(creds[0]["password"], "pw-known");
}

/// Against vulti-core itself, both ways, and byte for byte from one stream.
#[test]
fn the_seal_is_vulti_cores() {
    use vulti_core::quick::SoftwareDeviceKey;
    use vulti_crypto::test_mode::Stream;
    let bytes = [7u8; 32];
    let theirs = SoftwareDeviceKey::from_bytes(bytes).unwrap();
    let public = theirs.public_key().unwrap();
    let (d, own) = (device(&bytes), device_public(&bytes));
    for n in [0usize, 1, 15, 16, 17, 255, 4096] {
        let plain: Vec<u8> = (0..n).map(|i| i as u8).collect();
        let s = format!("seed {n}");
        seed(s.as_bytes());
        let ours = seal(&own, b"label", &plain).unwrap();
        seed(&[]);
        assert_eq!(ours, vulti_core::seal::seal(&public, &plain, b"label", &mut Stream::new(s.as_bytes())).unwrap());
        // From the system's bytes: no two are one, and each side opens both.
        let ours = seal(&own, b"label", &plain).unwrap();
        assert_ne!(ours, seal(&own, b"label", &plain).unwrap());
        let secret = vulti_core::Scalar::from_repr_vartime(bytes);
        assert_eq!(vulti_core::seal::open_with_secret(&secret, &ours, b"label").unwrap(), plain);
        let sealed = vulti_core::seal::seal(&public, &plain, b"label", &mut vulti_core::rng::OsRng).unwrap();
        let z = handle(ecdh(d, &sealed[..33]));
        assert_eq!(open(z, &own, b"label", &sealed), Ok(plain));
    }
}

trait FromBytes {
    fn from_repr_vartime(b: [u8; 32]) -> Self;
}
impl FromBytes for vulti_core::Scalar {
    fn from_repr_vartime(b: [u8; 32]) -> Self {
        use p256::elliptic_curve::PrimeField;
        Option::from(Self::from_repr(b.into())).unwrap()
    }
}

#[test]
fn a_files_key_is_hex_and_no_other_key_is() {
    let digits = "00ff1c9a4e335d7108e26b0f92a417c83e5529d06a814fb31277e9056ca1389d";
    let from = |t: &str| unsafe { vc_file_key_from_hex(t.as_ptr(), t.len()) };
    let to = |k: u64| out(64, |o, n| unsafe { vc_file_key_to_hex(k, o, n) });
    for t in [digits.to_owned(), digits.to_uppercase()] {
        assert_eq!(to(handle(from(&t))), Ok(digits.as_bytes().to_vec()));
    }
    for bad in ["", &digits[..63], &digits[..62], &format!("{digits}00"), &digits.replace('f', "g")] {
        assert_eq!(from(bad), VC_MALFORMED, "{} digits", bad.len());
    }
    let (a, b) = (handle(vc_file_key_random()), handle(vc_file_key_random()));
    assert_ne!(to(a), to(b));
    let derived = handle(unsafe { vc_hkdf_key(secret(1, &[1; 32]), b"x".as_ptr(), 1) });
    assert_eq!(to(derived), Err(VC_WRONG_KIND));
}

#[test]
fn random_bytes_are_the_systems_unless_a_test_seeds_them() {
    let draw = |n: usize| out(n, |o, c| unsafe { vc_random(o, c) }).unwrap();
    assert_ne!(draw(32), draw(32));
    seed(b"one");
    let a = (draw(5), draw(70));
    seed(b"one");
    assert_eq!(a, (draw(5), draw(70)));
    // The seed first, then what is made of it.
    assert_eq!(&a.0[..3], b"one");
    let free = std::thread::spawn(move || draw(5)).join().unwrap();
    assert_ne!(free, a.0, "a seed is one thread's");
    seed(&[]);
    assert_ne!(draw(5), a.0);
}
