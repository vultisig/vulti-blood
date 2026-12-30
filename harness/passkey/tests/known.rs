//! Known answers: the core's own fixture (tests/known_answers.json: a
//! passkey as stored, its COSE key, SPKI and a signature) read and
//! reproduced by Blood, and blood/passkey/vectors_tests.blood up to date.

use vpk_passkey::vectors::*;
use vpk_passkey::*;

#[test]
fn the_cores_known_answers_are_blood_s_too() {
    let [json, cose, spki, sig] = core_fixture();
    let j = json.as_bytes();
    // The Rust at align-core still gives them (else the fixture is not its).
    assert_eq!(rust::json(j).unwrap(), j);
    assert_eq!(hex::encode(rust::public(COSE, j).unwrap()), cose);
    // Blood reads the stored passkey and writes the same bytes.
    assert_eq!(blood::json(j).unwrap(), j, "stored JSON read and written again");
    assert_eq!(hex::encode(blood::public(COSE, j).unwrap()), cose, "COSE key");
    assert_eq!(hex::encode(blood::public(SPKI, j).unwrap()), spki, "SPKI");
    let a = parts(&blood::assert(j, &CORE_HASH).unwrap(), 4).unwrap();
    assert_eq!(hex::encode(&a[3]), sig, "signature");
    let mut msg = a[2].clone();
    msg.extend_from_slice(&CORE_HASH);
    assert_eq!(rust::verify(&hex::decode(&spki).unwrap()[26..], &msg, &a[3]), VALID);
    println!("core fixture: JSON {} bytes, COSE {}, SPKI {}, signature {} reproduced by Blood", j.len(), cose.len() / 2, spki.len() / 2, sig.len() / 2);
}

#[test]
fn the_blood_vectors_are_what_the_rust_gives_now() {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../blood/passkey/vectors_tests.blood");
    assert!(std::fs::read_to_string(path).unwrap() == blood_tests(), "blood/passkey/vectors_tests.blood is stale: run gen_vectors");
}
