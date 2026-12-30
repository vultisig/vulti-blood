//! Old and new devices in one vault (blood/usage/HARDENING.md,
//! "Compatibility"): the reference before the hardening (336499a) and
//! the hardened one, on records that either of them wrote.
//!
//! A device only ever rewrites its own record, and every device reads
//! all of them. So for any record a device of either version wrote with
//! a right clock: both versions must read the same record from it, show
//! the same totals, and be able to carry on from it.

use vb_harness::gen::{self, Rng, DAY, NOW};
use vulti_core::usage as new;
use vulti_core_old::usage as old;

type Uses = std::collections::BTreeMap<String, (u64, Vec<(u32, u32)>)>;

/// Both versions' reading of `notes`: the same record.
fn read(notes: &str, what: &str) -> (old::Record, new::Record) {
    let o = old::Record::parse(notes).unwrap_or_else(|| panic!("{what}: the old version cannot read it"));
    let n = new::Record::parse(notes).unwrap_or_else(|| panic!("{what}: the new version cannot read it"));
    assert_eq!(o.since, n.since, "{what}: since");
    let (ou, nu): (&Uses, &Uses) = (&o.uses, &n.uses);
    assert_eq!(ou, nu, "{what}: uses");
    (o, n)
}

/// Both versions' totals over the same records, at `now`.
fn totals_agree(records: &[(u8, String)], ids: &[String], now: u64, what: &str) {
    let (mut o, mut n) = (Vec::new(), Vec::new());
    for (d, notes) in records {
        let (ro, rn) = read(notes, what);
        o.push((*d, ro));
        n.push((*d, rn));
    }
    for id in ids {
        let (a, b) = (old::entry_usage(&o, id, now), new::entry_usage(&n, id, now));
        assert_eq!(
            (a.total, a.recent, a.last_used, &a.months, &a.devices),
            (b.total, b.recent, b.last_used, &b.months, &b.devices),
            "{what}: entry {id}"
        );
    }
    let (a, b) = (old::summary(&o, now), new::summary(&n, now));
    assert_eq!(a.since, b.since, "{what}: summary since");
    let mut ar: Vec<_> = a.recent.iter().map(|(k, v)| (k.clone(), *v, a.last_used[k])).collect();
    ar.sort();
    let br: Vec<_> = b.recent.iter().map(|(k, v)| (k.clone(), *v, b.last_used[k])).collect();
    assert_eq!(ar, br, "{what}: summary");
}

fn cells(notes: &str) -> usize {
    new::Record::parse(notes).map_or(0, |r| r.uses.values().map(|u| u.1.len()).sum())
}

/// Three devices share a vault for `rounds` rounds of uses: device 1 on
/// the old version, device 2 hardened, device 3 moving from old to new
/// half way. After every round both versions read every record alike.
fn mixed_vault(seed: u64, entries: usize, days: usize, rounds: usize, uses: usize) {
    let mut rng = Rng::new(seed);
    let mut now = NOW;
    let ids: Vec<String> = (0..entries + 3).map(gen::id).collect();
    let mut notes: Vec<Option<String>> = (0..3)
        .map(|_| (days > 0).then(|| gen::notes(&mut rng, entries, days, now)))
        .collect();
    let mut most = 0;
    for round in 0..rounds {
        now += rng.below(3 * DAY);
        for device in 0..3usize {
            let own = gen::own_mixed(&mut rng, uses, entries, now);
            let hardened = device == 1 || (device == 2 && round >= rounds / 2);
            let prev = notes[device].as_deref();
            let next = if hardened {
                new::add(prev.and_then(new::Record::parse), &own, now).map(|r| r.to_notes())
            } else {
                old::add(prev.and_then(old::Record::parse), &own, now).map(|r| r.to_notes())
            };
            if let Some(n) = next {
                most = most.max(cells(&n));
                notes[device] = Some(n);
            }
        }
        let records: Vec<(u8, String)> = notes
            .iter()
            .enumerate()
            .filter_map(|(d, n)| Some((d as u8 + 1, n.clone()?)))
            .collect();
        let what = format!("seed {seed} round {round}");
        totals_agree(&records, &ids, now, &what);
        // And a while later, as days age out.
        totals_agree(&records, &ids, now + rng.below(800 * DAY), &what);
    }
    println!("seed {seed}: {entries} entries, {rounds} rounds, the largest record {most} cells: both versions agree");
}

#[test]
fn old_and_new_devices_read_each_others_records_alike() {
    for seed in 1..=40 {
        let mut rng = Rng::new(seed * 77);
        mixed_vault(seed, 1 + rng.below(30) as usize, rng.below(12) as usize, 30, 1 + rng.below(20) as usize);
    }
}

/// The same at the most a record keeps, where the two versions cut
/// differently and the hardened one keeps entries with no day.
#[test]
fn old_and_new_devices_agree_on_full_records() {
    mixed_vault(1001, 2_050, 10, 6, 60);
    mixed_vault(1002, 2_500, 8, 6, 400);
}

/// What only a hardened device writes: an entry with a last use and no
/// day (its day went from a full record). The old version reads it as
/// that, and an old device that carries on from such a record drops it.
#[test]
fn an_entry_with_no_day_reads_the_same_on_the_old_version() {
    let day = NOW / DAY - 200;
    let u: serde_json::Map<String, serde_json::Value> = (0..20_000)
        .map(|e| (format!("e{e:05}"), serde_json::json!([day * DAY + e, day, 1])))
        .collect();
    let full = serde_json::json!({"v": 1, "since": day - 100, "u": u}).to_string();
    let own = vec![("e00000".to_string(), day * DAY), ("x".to_string(), NOW)];
    let written = new::add(new::Record::parse(&full), &own, NOW).unwrap().to_notes();
    assert!(written.contains(&format!("\"e00000\":[{}]", day * DAY)), "the entry stays, without a day");
    let (o, n) = read(&written, "a hardened device's full record");
    assert_eq!(o.uses["e00000"], (day * DAY, vec![]));
    let ids = vec!["e00000".to_string(), "e00001".to_string(), "x".to_string()];
    totals_agree(&[(1, written.clone()), (2, full.clone())], &ids, NOW, "a hardened device's full record");
    // The hardened device counts nothing twice; an old one carries on.
    assert!(new::add(Some(n), &own, NOW).is_none());
    let carried = old::add(Some(o), &[("y".to_string(), NOW)], NOW).unwrap().to_notes();
    read(&carried, "an old device carrying on from it");
}
