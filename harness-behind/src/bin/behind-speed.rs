//! Every operation of `behind` beside Vulti's own code (src/reference), on
//! inputs read once: see vb_kit::speed.
use std::hint::black_box;
use vb_behind::frames::*;
use vb_behind::gen::{entry, record, MARKS, NOW};
use vb_behind::reference::behind::{of_devices, unrecorded_devices, unseen_devices, written_over, Seen};
use vb_behind::reference::lib_rs::of_entries;
use vb_behind::{Behind, RustRef};
use vb_kit::{speed::{blood, lib, many, many_of, row}, Rng};

type Op = unsafe extern "C" fn(i64, u64, *const u8, usize, *const u8, usize, u64, *mut u8, usize) -> u64;

fn main() {
    let l = lib("behind");
    let f: Op = unsafe { l.sym("vbb_behind").unwrap() };
    let call = |op, a: &[u8], b: &[u8], now, n| blood(|ns, len| unsafe { f(op, n, a.as_ptr(), a.len(), b.as_ptr(), b.len(), now, ns, len) });
    let mut r = Rng::new(0xBA5E);
    for count in [0, 100, 10_000] {
        let mut vault: Vec<_> = (0..count)
            .map(|i| entry(&format!("{:032x}", r.next_u64()), &format!("user{i}@example.com"), NOW - r.below(730 * 86_400), "a note"))
            .collect();
        let newest = vault.iter().map(|e| e.updated_at).max().unwrap_or(0);
        let times: Vec<u64> = vault.iter().map(|e| e.updated_at).collect();
        for (i, m) in MARKS.iter().enumerate() {
            vault.push(record(i as u8 + 1, NOW - i as u64 * 9 * 86_400, *m, newest, "{\"w\":"));
        }
        let (entries, deleted) = (write_entries(&vault), write_deleted(&[]));
        let c = read_contents(&RustRef.of_entries(&entries, &deleted, NOW).unwrap()).unwrap();
        let seen: Vec<Seen> = c.devices.iter().map(|d| Seen { device: d.clone(), unknown: false }).collect();
        let what = format!("{count} logins, {} devices", vault.len() - count);
        // Vulti's takes the entries, so each time has its own, made before the clock.
        row(&format!("of_entries, {what}"), &|n| call(3, &entries, &deleted, NOW, n), &|n| {
            many_of(n, || read_entries(&entries).unwrap(), |own| {
                let c = of_entries(own, &[], NOW);
                c.devices.len() as u64 + c.watermark % 1000 + c.behind.iter().map(|d| d.missing as u64).sum::<u64>()
            })
        });
        let (devices, changes) = (write_read(&seen), write_times(&times));
        row(&format!("of_devices, {what}"), &|n| call(2, &devices, &changes, NOW, n), &|n| {
            many(n, || of_devices(black_box(&seen), black_box(&times)).iter().map(|d| d.missing as u64 + d.oldest_missing % 1000).sum())
        });
        if count == 10_000 {
            let roster: Vec<u8> = (1..=8).collect();
            let behind = write_behind(&c.behind);
            row("unseen_devices, 8 devices", &|n| call(1, &behind, &roster, NOW + 40 * 86_400, n), &|n| {
                many(n, || unseen_devices(black_box(&c.behind).clone(), 1, roster.clone(), NOW + 40 * 86_400).len() as u64 + 1)
            });
            for (what, devices) in [("all recorded", &c.devices[..]), ("none recorded", &[])] {
                let frame = write_seen(devices);
                row(&format!("unrecorded_devices, {what}"), &|n| call(4, &frame, &roster, NOW, n), &|n| {
                    many_of(n, || (devices.to_vec(), roster.clone()), |(d, r)| unrecorded_devices(d, r).len() as u64 + 1)
                });
            }
        }
    }
    for notes in ["", "{\"w\":1700000000}", "{\"w\":1700000000,\"s\":1700000500}"] {
        row(&format!("written_over, notes {:?}", notes), &|n| call(5, notes.as_bytes(), b"", NOW, n), &|n| {
            many(n, || {
                let (at, text) = written_over(black_box(NOW), notes.to_string(), NOW + 1);
                text.len() as u64 + at % 1000
            })
        });
    }
}
