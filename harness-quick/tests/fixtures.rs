//! The core's own known-answer bytes for the quick tier
//! (vulti-core/tests/known_answers.json, made by a released build): Blood
//! reads the store, re-encodes it to the same bytes, finds the slot and opens
//! it, and gives the device's public key.

use p256::elliptic_curve::sec1::ToSec1Point;
use vq_quick::*;

/// tests/known_answers.rs, `DEVICE_KEY`.
const DEVICE_KEY: [u8; 32] = [
    0x1c, 0x9a, 0x4e, 0x33, 0x5d, 0x71, 0x08, 0xe2, 0x6b, 0x0f, 0x92, 0xa4, 0x17, 0xc8, 0x3e, 0x55,
    0x29, 0xd0, 0x6a, 0x81, 0x4f, 0xb3, 0x12, 0x77, 0xe9, 0x05, 0x6c, 0xa1, 0x38, 0x9d, 0x42, 0x10,
];

const FIXTURE: &str = concat!(env!("VULTI_CORE_DIR"), "/tests/known_answers.json");

#[test]
fn the_cores_known_answers() {
    let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(FIXTURE).unwrap()).unwrap();
    let store = v["quick"].as_str().unwrap().as_bytes();
    let dev = Dev::Soft(&DEVICE_KEY);

    // The store re-encodes to the same bytes.
    let (_, again) = blood::call(STORE, dev, store, b"", b"", b"", b"").unwrap();
    assert_eq!(&again[..8], &1u64.to_le_bytes());
    assert_eq!(&again[8..], store, "the store re-encodes");

    // The host's slot is found and opens to the fixture's login.
    let want = br#"[{"username":"kim","password":"pw-known"}]"#;
    let (taken, got) = blood::call(GET, dev, store, b"example.com", b"", b"", b"").unwrap();
    assert_eq!(taken, 0);
    assert_eq!(got, want);
    assert_eq!(rust::call(GET, dev, store, b"example.com", b"", b"", b"").unwrap().1, want);
    // Another host, and another key, find nothing.
    assert_eq!(blood::call(GET, dev, store, b"example.org", b"", b"", b"").unwrap().1, b"null");
    let mut other = DEVICE_KEY;
    other[31] ^= 1;
    assert_eq!(blood::call(GET, Dev::Soft(&other), store, b"example.com", b"", b"", b"").unwrap().1, b"null");

    // The device's public key, as the fixture has it (serde's form of a
    // `PublicKey`, which Rust gives from the same key).
    let public: vulti_core::PublicKey = serde_json::from_str(v["device_public"].as_str().unwrap()).unwrap();
    assert_eq!(blood::key(2, &DEVICE_KEY, b"").unwrap(), public.to_sec1_point(true).as_bytes());
    assert_eq!(blood::key(3, &DEVICE_KEY, b"").unwrap(), public.to_sec1_point(false).as_bytes());
}
