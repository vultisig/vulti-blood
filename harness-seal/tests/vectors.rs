//! What released builds of the core wrote, and what its own tests pin:
//! blood/seal reads and reproduces the bytes.

use vs_seal::*;

fn key_5eed() -> Vec<u8> {
    let mut k = vec![0u8; 32];
    k[30] = 0x5e;
    k[31] = 0xed;
    k
}

/// `Fixed(seed)` of vulti-core/tests/hash_pins.rs: SplitMix64.
fn fixed(seed: u64, n: usize) -> Vec<u8> {
    let mut s = seed;
    let mut out = Vec::new();
    while out.len() < n {
        s = s.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = s;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        out.extend_from_slice(&(z ^ (z >> 31)).to_le_bytes());
    }
    out.truncate(n);
    out
}

/// vulti-core/tests/known_answers.json `sealed1`: sealed by an earlier build
/// (p256 0.13) to the key of 0x5eed. Read from the core's own file.
#[test]
fn known_answers_sealed1_opens() {
    let path = "/Users/dev/Dev/Vulti/worktrees/align-core/crates/vulti-core/tests/known_answers.json";
    let text = std::fs::read_to_string(path).expect(path);
    let at = text.find("\"sealed1\": \"").expect("sealed1") + 12;
    let sealed = unhex(&text[at..at + text[at..].find('"').unwrap()]);
    let (plain, aad) = (b"known answer plaintext".to_vec(), b"known answer aad");
    let sk = key_5eed();
    let pk = blood::public_of_secret(&sk).unwrap();
    assert_eq!(pk, rust::public_of_secret(&sk).unwrap());
    assert_eq!(blood::open_secret(&sk, aad, &sealed), Ok(plain.clone()));
    assert_eq!(rust::open_secret(&sk, aad, &sealed), Ok(plain.clone()));
    let eph = blood::ephemeral(&sealed).unwrap();
    assert_eq!(eph[..], sealed[..33]);
    let x = rust::ecdh_x(&sk, &eph).unwrap();
    assert_eq!(blood::open_x(&x, &pk, aad, &sealed), Ok(plain.clone()));
    let shared = rust::ecdh_point(&sk, &eph).unwrap();
    assert_eq!(blood::open_shared(&shared, &pk, aad, &sealed), Ok(plain));
    assert_eq!(blood::open_secret(&sk, b"known answer aae", &sealed), Err(DECRYPT));
    println!("known_answers.json sealed1 ({} bytes): opened by blood three ways", sealed.len());
}

/// vulti-core/tests/hash_pins.rs `seals_and_slots`, the pin "seal".
#[test]
fn hash_pins_seal_is_reproduced() {
    let pin = unhex("03169c5045fd437a4818edde180862e8d91121976188ccb20dbd60f7bdbe0b21a3be898f78de748916a7c94d436ce4cc3bd41d672b54");
    let pk = blood::public_of_secret(&key_5eed()).unwrap();
    let random = fixed(1, 32);
    let (b, used) = blood::seal(&pk, b"aad", b"plain", &random);
    assert_eq!(b, Ok(pin.clone()));
    assert_eq!(used, 32);
    assert_eq!(rust::seal(&pk, b"aad", b"plain", &random).0, Ok(pin));
    println!("hash_pins.rs seal pin: reproduced by blood, byte for byte");
}

/// The codes of the two sides are told apart: one of each, by name.
#[test]
fn every_error_is_its_own() {
    let sk = key_5eed();
    let pk = rust::public_of_secret(&sk).unwrap();
    let good = [0x11u8; 32];
    for f in [blood::seal, rust::seal] {
        assert_eq!(f(&pk, b"", b"", &[0u8; 32]).0, Err(BAD_POINT));
        assert_eq!(f(&pk, b"", b"", &[0u8; 31]).0, Err(NO_RANDOM));
        assert_eq!(f(&[0u8; 33], b"", b"", &good).0, Err(BAD_POINT));
        assert_eq!(f(&pk, b"", b"", &good).0.map(|v| v.len()), Ok(49));
    }
    for f in [blood::deal, rust::deal] {
        assert_eq!(f(&sk, 2, &[1, 2, 0], &good).0, Err(BAD_DEVICE_ID));
        assert_eq!(f(&sk, 1, &[1, 2, 3], &good).0, Err(BAD_THRESHOLD));
        assert_eq!(f(&sk, 4, &[1, 2, 3], &good).0, Err(BAD_THRESHOLD));
        assert_eq!(f(&sk, 2, &[1, 2, 3], &[]).0, Err(NO_RANDOM));
        assert_eq!(f(&ORDER, 2, &[1, 2, 3], &good).0, Err(BAD_SCALAR));
        assert_eq!(f(&sk, 2, &[3, 1, 2], &good).0.map(|v| (v.len(), v[0], v[33], v[66])), Ok((99, 1, 2, 3)));
    }
    for f in [blood::open_secret, rust::open_secret] {
        assert_eq!(f(&sk, b"", &[2u8; 32]), Err(MALFORMED));
        assert_eq!(f(&sk, b"", &[0u8; 60]), Err(BAD_POINT));
    }
}

/// crypto-seam/src/test_mode.rs `Stream`: the seed itself, then SHA-256 of
/// the seed and a counter (u64, little-endian), 0, 1, 2 and on.
fn seam_stream(seed: &[u8], blocks: u64) -> Vec<u8> {
    use sha2::{Digest, Sha256};
    let mut out = seed.to_vec();
    for i in 0..blocks {
        out.extend_from_slice(&Sha256::new().chain_update(seed).chain_update(i.to_le_bytes()).finalize());
    }
    out
}

/// The repo's own vectors of share.rs and device.rs (vectors/share.tsv,
/// vectors/device.tsv), which are seal.rs under a fixed aad: every `seal`
/// line is reproduced from its seed, every `open` line is opened (or refused
/// with the same error) by a device key that is asked through the host.
#[test]
fn the_repos_vectors_of_share_and_device() {
    let mut total = [0u64; 4];
    for (file, aad) in [("share.tsv", rust::SHARE_AAD), ("device.tsv", rust::DEVICE_PACKAGE_AAD)] {
        let path = format!("{}/../vectors/{file}", env!("CARGO_MANIFEST_DIR"));
        let text = std::fs::read_to_string(&path).expect(&path);
        let (mut seals, mut opens, mut refused) = (0, 0, 0);
        for (n, line) in text.lines().enumerate() {
            let f: Vec<&str> = line.split('\t').collect();
            if f[0] != "seal" && f[0] != "open" {
                continue;
            }
            let want_field = unhex(f[f.len() - 1]);
            let want: Out = match want_field[0] {
                0 => Ok(want_field[1..].to_vec()),
                1 => Err(MALFORMED),
                2 => Err(DECRYPT),
                3 => Err(BAD_POINT),
                4 => Err(DEVICE_KEY),
                t => panic!("{file}:{}: tag {t}", n + 1),
            };
            refused += want.is_err() as u64;
            let arg = |i: usize, kind: char| {
                assert_eq!(f[i].chars().next(), Some(kind), "{file}:{}", n + 1);
                unhex(&f[i][1..])
            };
            let got = if f[0] == "seal" {
                seals += 1;
                let random = seam_stream(&unhex(f[1]), 8);
                let (got, _) = blood::seal(&arg(2, 'b'), aad, &arg(3, 'b'), &random);
                assert_eq!(got, rust::seal(&arg(2, 'b'), aad, &arg(3, 'b'), &random).0, "{file}:{}", n + 1);
                got
            } else {
                opens += 1;
                let key: [u8; 32] = arg(2, 'd').try_into().unwrap();
                let ctx = host::add(host::Key::Software(key));
                let got = blood::open_device(ctx, &arg(3, 'b'), aad, &arg(4, 'b'));
                assert!(host::calls(ctx) <= 1);
                got
            };
            assert_eq!(got.is_ok(), want.is_ok(), "{file}:{}: accepted or refused", n + 1);
            assert!(got == want, "{file}:{}: bytes or error differ", n + 1);
        }
        println!("vectors/{file}: {seals} seal lines reproduced, {opens} open lines opened or refused alike ({refused} refusals)");
        total[0] += seals;
        total[1] += opens;
        total[2] += refused;
        total[3] += 1;
    }
    assert!(total[0] > 50 && total[1] > 100 && total[2] > 20);
}
