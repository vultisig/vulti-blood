//! How long files made to cost memory or time take on each side: 50 MB, past
//! the limit, and 16 MB, just within it.

use std::time::Instant;
use vb_code_import::{blood::Blood, gen, seam_c::CSeam, Seam};

fn main() {
    if vb_kit::debug_build() {
        println!("DEBUG BUILD: these timings mean nothing");
    }
    let blood = Blood::load();
    println!("| Input | Bytes | Rust ms | Blood ms | Result |");
    println!("|---|---:|---:|---:|---|");
    for at in [50 * 1024 * 1024, 16 * 1024 * 1024] {
        for (name, case) in gen::hostile(at) {
            let bytes: usize = case.inputs().iter().map(|b| b.len()).sum();
            let run = |s: &dyn Seam| {
                // The best of three: other work runs on this machine.
                let mut best = f64::MAX;
                let mut out = None;
                for _ in 0..3 {
                    let t = Instant::now();
                    out = Some(s.call(&case));
                    best = best.min(t.elapsed().as_secs_f64() * 1e3);
                }
                (best, out.unwrap())
            };
            let (rust, want) = run(&CSeam);
            let mine = blood.as_ref().map(|b| {
                let (ms, got) = run(b);
                assert!(got == want && b.trap().is_none(), "{name}: differs");
                format!("{ms:.1}")
            });
            let result = match want.bytes() {
                Some([1]) => "NotCodeExport",
                Some([3]) => "FileTooLarge",
                Some([0, ..]) => "read",
                _ => "?",
            };
            println!("| {name} | {bytes} | {rust:.1} | {} | {result} |", mine.unwrap_or_default());
        }
    }
}
