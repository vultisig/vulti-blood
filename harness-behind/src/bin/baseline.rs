//! Times the behind seam: Rust directly, Rust through the C symbols, and
//! the Blood library through the same symbols.
//!
//! `cargo run --release -p vb-behind --bin baseline`

use std::hint::black_box;
use vb_behind::frames::{read_contents, write_behind, write_deleted, write_entries, write_read, write_times};
use vb_behind::reference::behind::Seen;
use vb_behind::gen::{entry, record, Case, MARKS, NOW};
use vb_behind::{Behind, RustRef, Seam};
use vb_kit::{fmt_ms, time, Rng, Timing};

const WARM: usize = 5;
const RUNS: usize = 101;

fn runs(u: &dyn Behind, c: &Case, times: usize) -> Timing {
    time(WARM, RUNS, || {
        for _ in 0..times {
            black_box(black_box(c).run(u));
        }
    })
}

fn main() {
    if vb_kit::debug_build() {
        eprintln!("warning: a debug build; its times mean nothing. Use --release.");
    }
    // A large vault: 10,000 logins changed over two years, eight devices,
    // one of each kind of watermark.
    let mut r = Rng::new(0xBA5E);
    let mut vault: Vec<_> = (0..10_000)
        .map(|i| entry(&format!("{:032x}", r.next_u64()), &format!("user{i}@example.com"), NOW - r.below(730 * 86_400), "a note"))
        .collect();
    let newest = vault.iter().map(|e| e.updated_at).max().unwrap();
    let times: Vec<u64> = vault.iter().map(|e| e.updated_at).collect();
    for (i, m) in MARKS.iter().enumerate() {
        vault.push(record(i as u8 + 1, NOW - i as u64 * 9 * 86_400, *m, newest, "{\"w\":"));
    }
    let entries = write_entries(&vault);
    let c = read_contents(&RustRef.of_entries(&entries, &write_deleted(&[]), NOW).unwrap()).unwrap();
    let devices = write_read(&c.devices.iter().map(|d| Seen { device: d.clone(), unknown: false }).collect::<Vec<_>>());
    let sets = [
        ("unseen_devices, 8 devices, 10,000 calls", 10_000, Case::Unseen { behind: write_behind(&c.behind), me: 1, roster: (1..=8).collect(), now: NOW }),
        ("of_devices, 8 devices, 10,000 changes", 1, Case::OfDevices { devices, changes: write_times(&times) }),
        ("of_entries, 10,000 logins, 8 devices", 1, Case::OfEntries { entries, deleted: write_deleted(&[]), now: NOW }),
    ];
    let blood = Seam::blood_or_skip();
    println!("behind seam, {} {}, median and fastest of {RUNS} runs after {WARM} warm-up", std::env::consts::OS, std::env::consts::ARCH);
    println!();
    println!("| Run | Implementation | Median | Fastest | Blood / Rust (median) |");
    println!("|---|---|---:|---:|---:|");
    for (what, times, case) in &sets {
        let row = |name: &str, t: Timing, ratio: String| {
            println!("| {what} | {name} | {} | {} | {ratio} |", fmt_ms(t.median_ns), fmt_ms(t.fastest_ns));
        };
        row("Rust, direct", runs(&RustRef, case, *times), String::new());
        let rust = runs(&Seam::rust(), case, *times);
        row("Rust, C seam", rust, String::new());
        if let Some(b) = &blood {
            // Timing a wrong answer says nothing.
            assert!(case.run(b) == case.run(&RustRef), "Blood differs from the reference: {what}");
            let t = runs(b, case, *times);
            row("Blood, C seam", t, format!("{:.2}x", t.median_ns as f64 / rust.median_ns as f64));
            assert_eq!(b.traps(), 0, "a timed call trapped");
        }
    }
}
