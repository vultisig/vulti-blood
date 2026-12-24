//! The copy in src/reference against Vulti's own crate at the pin:
//! `unseen_devices` as the apps call it, and `UnlockedVault.reconcile` on
//! real sealed vaults.

use std::collections::HashMap;
use std::sync::Arc;
use vb_behind::gen::{self, shuffle};
use vb_behind::reference::{behind, lib_rs};
use vb_kit::Rng;
use vulti_ffi as ffi;

fn theirs(d: &behind::DeviceBehind) -> ffi::DeviceBehind {
    ffi::DeviceBehind { id: d.id, name: d.name.clone(), last_seen: d.last_seen, missing: d.missing, oldest_missing: d.oldest_missing }
}

fn all_theirs(v: &[behind::DeviceBehind]) -> Vec<ffi::DeviceBehind> {
    v.iter().map(theirs).collect()
}

#[test]
fn the_copied_unseen_devices_is_vultis() {
    assert_eq!(behind::UNSEEN_ASK, ffi::UNSEEN_ASK);
    let mut r = Rng::new(3);
    for _ in 0..20_000 {
        let (records, me, roster, now) = gen::random_ask(&mut r);
        assert_eq!(
            all_theirs(&behind::unseen_devices(records.clone(), me, roster.clone(), now)),
            ffi::unseen_devices(all_theirs(&records), me, roster, now)
        );
    }
}

/// A new vault, made as a one-device vault makes its own (all three parts
/// played here).
fn vault() -> ffi::NewVault {
    let parts: Vec<(u8, Arc<ffi::SetupSession>)> =
        [1, 4, 5].map(|id| (id, ffi::SetupSession::one_device(id, b"behind".to_vec()).unwrap())).into();
    let dealings = parts.iter().map(|(_, p)| p.dealing().unwrap()).collect();
    let shares: HashMap<u8, Vec<u8>> = parts.iter().map(|(id, p)| (*id, p.share_for(1).unwrap())).collect();
    ffi::create_vault_unlocked(&parts[0].1.finalize(dealings, shares).unwrap()).unwrap()
}

/// behind.rs's own test of the whole path, here because the types it
/// builds are private to vulti-ffi.
#[test]
fn the_vault_counts_what_a_device_misses_from_its_record() {
    let v = vault();
    let log = ffi::VaultLog::new();
    let login = |id: &str, at: u64| ffi::Entry {
        id: id.into(),
        host: "a.com".into(),
        username: id.into(),
        password: "pw".into(),
        created_at: at,
        updated_at: at,
        ..ffi::Entry::default()
    };
    let add = |e: ffi::Entry| log.add(v.unlocked.seal_entry(&v.vault, e).unwrap());
    add(login("a", 100));
    let seen = ffi::DeviceSeen { id: 2, name: "Pixel".into(), synced_at: 150, watermark: 100 };
    add(ffi::device_entry(seen.clone()));
    add(login("b", 200));
    add(login("c", 300));
    let got = v.unlocked.reconcile(&v.vault, &log, 400).unwrap();
    assert_eq!(got.devices, vec![seen]);
    assert_eq!(got.watermark, 300);
    assert_eq!(
        got.behind,
        vec![ffi::DeviceBehind { id: 2, name: "Pixel".into(), last_seen: 150, missing: 2, oldest_missing: 200 }]
    );
}

/// Random vaults, sealed and reconciled by Vulti, against the copied
/// statements given the same entries; and reconciled again with the
/// records added in another order, as another device would hold them.
#[test]
fn the_copied_statements_are_reconciles() {
    let v = vault();
    let mut r = Rng::new(11);
    let (mut devices, mut damaged) = (0, 0);
    for round in 0..60 {
        let mut entries = gen::random_vault(&mut r);
        if round % 10 == 0 {
            // One device under two ids: the order is reconcile's own.
            entries.push(gen::entry("vulti-device-1", "one", 5, ""));
            entries.push(gen::entry("vulti-device-01", "ONE", 6, "{\"w\":4}"));
        }
        // An id once, as a vault has it, and no time that sealing or
        // merging adds to at the end of its range.
        let mut ids = std::collections::HashSet::new();
        entries.retain(|e| ids.insert(e.id.clone()) && e.updated_at < u64::MAX - 1 && e.updated_at > 0);
        let sealed: Vec<Vec<u8>> = entries
            .iter()
            .map(|e| {
                let e = ffi::Entry {
                    id: e.id.clone(),
                    host: if e.id.starts_with("vulti-") { String::new() } else { format!("{}.com", e.id) },
                    username: e.username.clone(),
                    password: "pw".into(),
                    notes: e.notes.clone(),
                    created_at: e.updated_at,
                    updated_at: e.updated_at,
                    ..ffi::Entry::default()
                };
                v.unlocked.seal_entry(&v.vault, e).unwrap()
            })
            .collect();
        let reconcile = |order: &[usize]| {
            let log = ffi::VaultLog::new();
            for &i in order {
                log.add(sealed[i].clone());
            }
            v.unlocked.reconcile(&v.vault, &log, gen::NOW).unwrap()
        };
        let mut order: Vec<usize> = (0..sealed.len()).collect();
        let got = reconcile(&order);
        assert_eq!(got.dropped, 0);
        // Bookkeeping has no host: reconcile's order is by username, then id.
        entries.sort_by(|a, b| (&a.username, &a.id).cmp(&(&b.username, &b.id)));
        let ours = lib_rs::of_entries(entries.clone());
        assert_eq!(got.watermark, ours.watermark, "{entries:?}");
        assert_eq!(got.behind, all_theirs(&ours.behind), "{entries:?}");
        let seen: Vec<lib_rs::DeviceSeen> = got
            .devices
            .iter()
            .map(|d| lib_rs::DeviceSeen { id: d.id, name: d.name.clone(), synced_at: d.synced_at, watermark: d.watermark })
            .collect();
        assert_eq!(seen, ours.devices, "{entries:?}");
        devices += seen.len();
        damaged += seen.iter().filter(|d| d.watermark == 0).count();

        shuffle(&mut r, &mut order);
        let again = reconcile(&order);
        assert_eq!((again.behind, again.watermark, again.devices), (got.behind, got.watermark, got.devices));
    }
    println!("60 sealed vaults, {devices} device records, {damaged} with no watermark: reconcile and the copy agree, in two orders");
}
