//! The core's own stored bytes: tests/hash_pins.rs and
//! tests/known_answers.json of the pinned vulti-core, on both sides.
use vs3_seal3::*;

fn known() -> Vec<u8> {
    [vec![0x42; 48], vec![0x24; 64]].concat()
}

/// hash_pins.rs `Fixed(seed)`: `n` bytes.
fn fixed(seed: u64, n: usize) -> Vec<u8> {
    let mut s = seed;
    let mut next = || {
        s = s.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = s;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    };
    (0..n / 8).flat_map(|_| next().to_le_bytes()).collect()
}

fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| {
        (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b)
    });
    format!("{h:032x}")
}

/// `seals_and_slots`, "seal3". The same generator made a P-256 seal first:
/// 32 bytes.
#[test]
fn hash_pins_seal3_is_reproduced() {
    let source = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let random = &fixed(1, 32 + 48 + 32)[32..];
    let pk = blood::public(&known(), false).unwrap();
    for (sealed, taken) in [blood::seal(&pk, b"aad", b"plain", random), rust::seal(&pk, b"aad", b"plain", random)] {
        let sealed = sealed.unwrap();
        assert_eq!(taken, 80);
        assert!(source.contains(&format!("\"{} bytes, {}\"", sealed.len(), fnv(&sealed))));
        assert_eq!(blood::open(&known(), b"aad", &sealed).unwrap(), b"plain");
    }
}

#[test]
fn known_answers() {
    let text = std::fs::read(concat!(env!("VULTI_CORE_DIR"), "/tests/known_answers.json")).unwrap();
    let v: serde_json::Value = serde_json::from_slice(&text).unwrap();
    let at = |k: &str| hex::decode(v[k].as_str().unwrap()).unwrap();
    assert!(blood::public(&known(), false).unwrap() == at("hybrid_public"));
    assert!(rust::public(&known(), false).unwrap() == at("hybrid_public"));
    let sealed = at("sealed3");
    assert_eq!(blood::open(&known(), b"known answer aad", &sealed).unwrap(), b"known answer plaintext");
    assert_eq!(blood::open(&known(), b"known answer aae", &sealed), Err(DECRYPT));
}

/// No two answers of the harness mean the same.
#[test]
fn every_error_is_its_own() {
    let mut all = vec![BAD_ARG, TOO_SMALL, MALFORMED, DECRYPT, BAD_POINT, NO_RANDOM, TRAPPED, OTHER, LEFT];
    all.sort();
    all.dedup();
    assert_eq!(all.len(), 9);
}
