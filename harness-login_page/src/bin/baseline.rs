//! Times the login_page seam: Rust directly, Rust through the C symbols,
//! and the Blood library through the same symbols.
//!
//! `cargo run --release -p vb-login-page --bin baseline`
//!
//! One call takes well under a microsecond, so a run is a batch of calls.

use std::hint::black_box;
use vb_kit::{fmt_ms, time, Timing};
use vb_login_page::gen::{self, Case};
use vb_login_page::{BloodSeam, CSeam, LoginPage, RustRef};

const WARM: usize = 5;
const RUNS: usize = 41;

fn batch(u: &dyn LoginPage, cases: &[Case]) -> Timing {
    time(WARM, RUNS, || {
        for c in cases {
            black_box(gen::run(u, black_box(c)));
        }
    })
}

fn main() {
    if vb_kit::debug_build() {
        eprintln!("warning: a debug build; its times mean nothing. Use --release.");
    }
    let all = gen::random_cases(0xBA5E, 40_000);
    let of = |op: &str| -> Vec<Case> { all.iter().filter(|c| c.op == op).take(5_000).cloned().collect() };
    let long = {
        // An address at the limit: 2,048 bytes, half path, half query.
        let mut a = format!("https://accounts.example.com/{}?", "a/".repeat(500));
        while a.len() + 26 <= 2048 {
            a.push_str("action=login&token=abcdef&");
        }
        a.push_str(&"x".repeat(2048 - a.len()));
        vec![Case { op: "normalize", args: vec![a.into_bytes(), b"example.com".to_vec()] }; 1_000]
    };
    let sets = [
        ("normalize, 5,000 mixed addresses", of("normalize")),
        ("open, 5,000 mixed", of("open")),
        ("of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups)", of("of_proposal")),
        ("normalize, 1,000 of a 2,048-byte address", long),
    ];
    let blood = BloodSeam::load_or_skip();
    println!("login_page seam, {} {}, median and fastest of {RUNS} runs after {WARM} warm-up", std::env::consts::OS, std::env::consts::ARCH);
    println!();
    println!("| Batch | Input | Implementation | Median | Fastest | Blood / Rust |");
    println!("|---|---:|---|---:|---:|---:|");
    for (what, cases) in &sets {
        let input: usize = cases.iter().flat_map(|c| &c.args).map(Vec::len).sum();
        let row = |name: &str, t: Timing, ratio: String| {
            println!("| {what} | {input} B | {name} | {} | {} | {ratio} |", fmt_ms(t.median_ns), fmt_ms(t.fastest_ns));
        };
        row("Rust, direct", batch(&RustRef, cases), String::new());
        let rust = batch(&CSeam, cases);
        row("Rust, C seam", rust, String::new());
        if let Some(b) = &blood {
            // Timing a wrong answer says nothing.
            for c in cases {
                assert!(gen::run(b, c) == gen::run(&RustRef, c), "Blood differs from the reference: {c:?}");
            }
            let t = batch(b, cases);
            row("Blood, C seam", t, format!("{:.2}x", t.median_ns as f64 / rust.median_ns as f64));
            assert_eq!(b.lib.traps(), 0, "a timed call trapped");
        }
    }
}
