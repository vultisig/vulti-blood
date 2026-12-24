//! Times the totp seam, Rust and Blood through the same C symbols:
//! `cargo run --release -p vb-totp --bin baseline`. One run is a batch of
//! 1,000 calls (a single call is near the clock's resolution).

use std::hint::black_box;
use vb_kit::{debug_build, time, Rng};
use vb_totp::gen::Case;
use vb_totp::{CSeam, Ops, RustRef};

const WARM: usize = 5;
const RUNS: usize = 41;
const CALLS: usize = 1000;

fn main() {
    if debug_build() {
        eprintln!("warning: a debug build; its times mean nothing. Use --release.");
    }
    let rust = CSeam::reference();
    let blood = CSeam::blood();
    let code = |alg: &str| {
        let u = format!(
            "otpauth://totp/Northbank:jo%40example.com?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=Northbank&digits=6&period=30&algorithm={alg}"
        );
        (RustRef.parse_otpauth(u.as_bytes()).unwrap(), u.into_bytes())
    };
    let (t1, uri) = code("SHA1");
    let (t256, _) = code("SHA256");
    let (t512, _) = code("SHA512");
    let key = Rng::new(1).bytes(32);
    let (p1, p2) = (RustRef.piece_for(&t1, 1, &key).unwrap(), RustRef.piece_for(&t1, 2, &key).unwrap());
    let now = 1_790_000_000;
    let long = format!(
        "otpauth://totp/{}?secret={}&issuer={}",
        "%C3%A9".repeat(2000),
        "GEZDGNBV".repeat(1000),
        "Northbank%20".repeat(1000)
    );
    let rows = [
        ("code_at, SHA-1", Case::CodeAt(t1.clone(), now)),
        ("code_at, SHA-256", Case::CodeAt(t256, now)),
        ("code_at, SHA-512", Case::CodeAt(t512, now)),
        ("parse_otpauth", Case::ParseOtpauth(uri)),
        ("parse_otpauth, 32 KB URI", Case::ParseOtpauth(long.into_bytes())),
        ("piece_for", Case::PieceFor(t1, 2, key)),
        ("join", Case::Join(p1, p2)),
    ];
    println!("totp seam, {} {}: a call, from {RUNS} runs of {CALLS} calls after {WARM} warm-up runs", std::env::consts::OS, std::env::consts::ARCH);
    println!();
    println!("| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |");
    println!("|---|---:|---:|---:|---:|---:|");
    for (name, c) in &rows {
        let batch = |o: &dyn Ops| {
            let t = time(WARM, RUNS, || {
                for _ in 0..CALLS {
                    black_box(black_box(c).run(o));
                }
            });
            // Nanoseconds a batch are picoseconds a call.
            (t.median_ns as f64 / CALLS as f64, t.fastest_ns as f64 / CALLS as f64)
        };
        let r = batch(&rust);
        match &blood {
            Some(b) => {
                // Timing a wrong answer says nothing.
                assert_eq!(c.run(b), c.run(&RustRef), "{name}: the answers differ");
                let l = batch(b);
                println!("| {name} | {:.0} ns | {:.0} ns | {:.0} ns | {:.0} ns | {:.2}x |", r.0, r.1, l.0, l.1, l.0 / r.0);
            }
            None => println!("| {name} | {:.0} ns | {:.0} ns | | | |", r.0, r.1),
        }
    }
    if let Some(b) = &blood {
        println!("\nTraps in the timed calls: {}", b.traps());
    }
}
