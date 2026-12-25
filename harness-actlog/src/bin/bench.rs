//! Speed of the two sides on the same work, one thread, median of 15 runs.
//! What crosses to Blood crosses as JSON, so the Rust side is given the same
//! JSON and gives the same back: both columns hold the reading and writing.

use std::hint::black_box;
use std::time::Instant;
use va_actlog::gen::*;
use va_actlog::*;
use vulti_core::activity::{self, ActivityBox, Event};
use vulti_core::backup::{self, Backup, BackupBlob};
use vulti_core::blob::blob_id;
use vulti_core::sync::VaultLog;
use vulti_core::vault::Entry;

fn time(per: u32, mut f: impl FnMut()) -> f64 {
    let mut all: Vec<f64> = (0..16)
        .map(|_| {
            let t = Instant::now();
            for _ in 0..per {
                f();
            }
            t.elapsed().as_secs_f64() * 1e6 / per as f64
        })
        .skip(1)
        .collect();
    all.sort_by(f64::total_cmp);
    all[7]
}

fn line(what: &str, per: u32, blood: impl FnMut(), rust: impl FnMut()) {
    let (b, r) = (time(per, blood), time(per, rust));
    println!("{what:<48} blood {b:>10.1} us   rust {r:>10.1} us   blood/rust {:.2}", b / r);
}

fn read(rows: &[u8]) -> Vec<Event> {
    let rows: Vec<(String, u64, u8, String, String, String, u32, u8)> = serde_json::from_slice(rows).unwrap();
    rows.into_iter()
        .map(|r| Event { id: r.0, at: r.1, device: r.2, kind: r.3, site: r.4, name: r.5, count: r.6, in_decoy: r.7 != 0 })
        .collect()
}

fn main() {
    let mut r = Rng::for_case(1, 1);
    let r = &mut r;
    for n in [35, 2_000] {
        let list: Vec<Event> = (0..n).map(|_| event(r, 1 << 40)).collect();
        let given = rows(&list);
        let per = 20_000 / n as u32;
        line(&format!("newest of {n} events"), per, || drop(black_box(blood::call(3, 0, 0, &given, &[], &[], &[]))), || {
            drop(black_box(rows(&activity::newest(read(&given)))))
        });
        line(&format!("record_entry of {n} events"), per.min(100), || drop(black_box(blood::call(4, 1, NOW, &given, &[], &[], &[]))), || {
            drop(black_box(json(&activity::record_entry(1, &read(&given), NOW))))
        });
    }
    let all: Vec<Entry> = (0..3).map(|_| record(r)).collect();
    let given = entries(&all);
    let parse = |b: &[u8]| -> Vec<Entry> {
        let (mut out, mut b) = (vec![], b);
        while !b.is_empty() {
            let n = u32::from_be_bytes(b[..4].try_into().unwrap()) as usize;
            out.push(serde_json::from_slice(&b[4..4 + n]).unwrap());
            b = &b[4 + n..];
        }
        out
    };
    line("events_of 3 records", 300, || drop(black_box(blood::call(7, 0, 0, &given, &[], &[], &[]))), || {
        drop(black_box(rows(&activity::events_of(&parse(&given)))))
    });

    let v = Vault::new(r);
    let mut b = b"VAB3".to_vec();
    b.extend(r.bytes(activity::BOX_SIZE - 4));
    line("from_bytes and to_bytes of a box", 50, || drop(black_box(blood::call(11, 0, 0, &b, &[], &[], &[]))), || {
        drop(black_box(ActivityBox::from_bytes(&b).unwrap().to_bytes()))
    });

    let mut log = VaultLog::default();
    for _ in 0..500 {
        log.add(&r.bytes(2_000));
    }
    let (vault, log_json, sec1) = (serde_json::to_vec(&v.public).unwrap(), serde_json::to_vec(&log).unwrap(), {
        use p384::elliptic_curve::sec1::ToSec1Point;
        v.group.to_sec1_point(true).as_bytes().to_vec()
    });
    let head = v.session.backup_header(&v.public, &v.group, &log, &[], true, NOW, r).unwrap();
    println!("a log of {} bytes of JSON:", log_json.len());
    line("read the log, write the header's JSON", 3, || drop(black_box(blood::call(24, NOW, 1, &vault, &sec1, &log_json, b"[]"))), || {
        let log: VaultLog = serde_json::from_slice(&log_json).unwrap();
        drop(black_box(serde_json::to_string(&serde_json::json!({"log": &log})).unwrap()));
    });
    line("backup_public", 100, || drop(black_box(blood::call(23, 0, 0, &head, &[], &[], &[]))), || {
        drop(black_box(serde_json::to_vec(&backup::backup_public(&head).unwrap()).unwrap()))
    });
    let big = r.bytes(16 << 20);
    let list = vec![BackupBlob { id: blob_id(&big), size: big.len() as u64 }];
    let blobs = serde_json::to_vec(&list).unwrap();
    let opened = Backup { created_at: 0, log: VaultLog::default(), with_files: true, blobs: list };
    line("read_blobs of one of 16 MiB", 1, || drop(black_box(blood::call(28, 0, 0, &blobs, &big, &[], &[]))), || {
        drop(black_box(backup::read_blobs(&opened, &big).unwrap()))
    });
}
