//! A minimal reproduction, NOT APPLIED and not a fix (reports/crypto/vault.md,
//! "For the owner" 1), against vultisig/vulti 3f6bfc16.
//!
//! When a session has read two authenticated versions of an entry with the
//! same `updated_at`, `UnlockedVault::cached_version` takes the one its
//! HashMap yields last (`max_by` keeps the last of equals), and std's HashMap
//! orders each map by a random seed. So the change times (`stamps`) that the
//! next save writes differ from session to session, for the same log and the
//! same save.
//!
//! To run: copy to crates/vulti-core/tests/ and `cargo test --test stamp_tie`.
//! It uses the core's public functions only. The test asserts what one would
//! expect, so it FAILS at 3f6bfc16. (It could pass by chance once in 2^63.)
use std::collections::BTreeSet;
use vulti_core::rng::OsRng;
use vulti_core::sync::VaultLog;
use vulti_core::vault::{Entry, VaultPublic};

#[test]
fn a_save_is_stamped_the_same_in_every_session() {
    let rng = &mut OsRng;
    let group = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::new(p384::Scalar::from(7u64)).unwrap());
    let (_, main) = VaultPublic::create(&group, &p256::Scalar::from(9u64), rng).unwrap();
    // The decoy vault only because a session of it can be opened again and
    // again without a threshold unlock: each is a new session of one vault.
    let vault = main.create_decoy(&group, rng).unwrap();
    let version = |password: &str, updated_at: u64| Entry {
        id: "a".into(),
        host: "example.com".into(),
        password: password.into(),
        updated_at,
        ..Entry::default()
    };

    // Two devices saved the entry in the same second.
    let mut log = VaultLog::default();
    let one = main.open_decoy(&vault).unwrap();
    for password in ["first", "second"] {
        let sealed = one.seal_entry(&vault, &version(password, 100), rng).unwrap();
        log.add(&sealed);
    }

    let mut seen = BTreeSet::new();
    for _ in 0..64 {
        let session = main.open_decoy(&vault).unwrap();
        // Reads the whole log into the session's cache. A copy of the log, so
        // that each session reads the same two versions.
        let mut copy: VaultLog = serde_json::from_value(serde_json::to_value(&log).unwrap()).unwrap();
        session.reconcile(&vault, &mut copy, 150, rng).unwrap();
        // The same save each time: `password` is as in one of the two.
        let sealed = session.seal_entry(&vault, &version("first", 200), rng).unwrap();
        let written = serde_json::to_value(session.open_record(&sealed).unwrap().0).unwrap();
        seen.insert(written["stamps"].to_string());
    }
    assert_eq!(seen.len(), 1, "one save, written with different change times: {seen:#?}");
}
