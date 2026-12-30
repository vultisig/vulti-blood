//! What earlier builds of the core gave: `activity_box` of vulti-core's
//! tests/hash_pins.rs pins a whole activity box and the id of a decoy's copy
//! to the bytes of the hash crates before the present ones. Blood gives the
//! same. (The vault, its keys and the seals are the harness's, as in the
//! other tests; every mark, filler, id and layout is Blood's.)

use std::collections::BTreeMap;
use va_actlog::*;
use vulti_core::pq_share;
use vulti_core::seal3::{self, HybridSecret};
use vulti_core::sharing::{dkg_deal, dkg_finalize};

/// hash_pins.rs's: FNV-1a, 128 bits.
fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| {
        (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b)
    });
    format!("{h:032x}")
}

/// hash_pins.rs's `vault`.
fn vault(seed: u64) -> Vault {
    let rng = &mut Rng::raw(seed);
    let all = [1u8, 2, 3];
    let dealt: Vec<_> = all.iter().map(|&m| dkg_deal(m, 2, b"hash-pins", rng).unwrap()).collect();
    let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
    let got: BTreeMap<u8, p384::Scalar> = dealt.iter().zip(all).map(|((s, _), d)| (d, s.share_for(1).unwrap())).collect();
    let share = dkg_finalize(1, 2, &all, b"hash-pins", &dealings, &got).unwrap();
    let k = p256::Scalar::from(0x5eed_u64 + seed);
    pq_share::deal(&k, 2, &all, rng).unwrap();
    Vault::create(share.public.group_public, &k, rng)
}

fn call(op: i64, n1: u64, n2: u64, a: &[u8], b: &[u8], c: &[u8], d: &[u8]) -> Vec<u8> {
    let (tag, out) = blood::call(op, n1, n2, a, b, c, d).unwrap();
    assert!(tag);
    out
}

#[test]
fn activity_box() {
    let rng = &mut Rng::raw(7);
    let v = vault(3);
    let decoy = v.decoy(rng);
    let random = [rng.bytes(16), (0..64).flat_map(|_| rng.bytes(32)).collect()].concat();
    let filler = HybridSecret::random(rng).public();
    let cells: Vec<u8> = (0..256).flat_map(|_| seal3::seal(&filler, &[0; 256], b"vulti/activity/v1", rng).unwrap()).collect();
    let b = call(12, 0, 0, &random, &cells, &HybridSecret::random(rng).public().to_bytes(), &[]);
    let held = logins(&[("x.com".into(), "jo".into(), "pw".into())]);
    let b = call(15, 0, 0, &b, &v.derived_key(b"vulti/activity/fill/v1"), &decoy.to.to_bytes(), &held);
    assert_eq!((b.len(), fnv(&b).as_str()), (364261, "9b60a09ebe6b324dd58811217b021586"));

    let event = call(1, 50, 1, b"unlock", b"", b"", &rng.bytes(8));
    let record = call(8, 1, 51, &[], &event, &[], &[]);
    let key = v.derived_key(b"vulti/activity/copy/v1");
    let plan = call(9, 1, 52, &key, &pieces([&record]), &[], &[]);
    let plan: serde_json::Value = serde_json::from_slice(&plan).unwrap();
    let shown = call(7, 0, 0, &pieces([serde_json::to_vec(&plan["decoy"][0]).unwrap()]), &[], &[], &[]);
    let shown: serde_json::Value = serde_json::from_slice(&shown).unwrap();
    assert_eq!(shown.as_array().unwrap().len(), 1);
    assert_eq!(shown[0][0], "55949b51f72bc9d1");
    println!("both pins of hash_pins.rs `activity_box` are Blood's");
}
