//! Times the genpass seam: Rust and Blood through the same C symbols, a
//! thousand calls a run. `cargo run --release -p vb-genpass --bin baseline`

use std::hint::black_box;
use vb_genpass::{BloodSeam, CSeam, Case, Genpass, RustRef, Style};
use vb_kit::{debug_build, time, Rng};

const CALLS: usize = 1000;
const WARM: usize = 10;
const RUNS: usize = 101;

fn main() {
    if debug_build() {
        eprintln!("warning: a debug build; use --release");
    }
    let mut rng = Rng::new(0xBA5E);
    let default = Style { words: 3, digits: 1, special: 1 };
    let sets: Vec<(&str, Vec<Case>)> = vec![
        ("generate_password, default style", (0..CALLS).map(|_| Case::Generate { style: default, random: rng.bytes(64) }).collect()),
        ("strength_line, default style", vec![Case::Strength(default); CALLS]),
        ("password_bits, default style", vec![Case::Bits(default); CALLS]),
        ("human_duration, 11,000 years", vec![Case::Duration((11_437.0 * vb_genpass::gen::YEAR).to_bits()); CALLS]),
    ];
    let blood = BloodSeam::load_or_skip();
    println!("genpass seam, {} {}, {CALLS} calls a run, {RUNS} runs after {WARM} warm-up; times are per call", std::env::consts::OS, std::env::consts::ARCH);
    println!("\n| Operation | Implementation | Median | Fastest | Blood / Rust |\n|---|---|---:|---:|---:|");
    for (what, cases) in &sets {
        let run = |u: &dyn Genpass| {
            assert!(cases.iter().all(|c| u.run(c) == RustRef.run(c)), "a wrong answer is not worth timing");
            time(WARM, RUNS, || {
                for c in cases {
                    black_box(u.run(black_box(c)));
                }
            })
        };
        let us = |ns: u64| format!("{:.3} us", ns as f64 / 1e3 / CALLS as f64);
        let r = run(&CSeam);
        println!("| {what} | Rust, C seam | {} | {} | |", us(r.median_ns), us(r.fastest_ns));
        if let Some(b) = &blood {
            let t = run(b);
            println!("| {what} | Blood, C seam | {} | {} | {:.2}x |", us(t.median_ns), us(t.fastest_ns), t.median_ns as f64 / r.median_ns as f64);
            assert_eq!(b.lib.traps(), 0, "a timed call trapped");
        }
    }
}
