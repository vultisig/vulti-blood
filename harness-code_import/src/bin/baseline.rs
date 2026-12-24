//! Rust through the C seam against Blood through the C seam, on large
//! inputs.

use vb_code_import::{blood::Blood, gen, seam_c::CSeam, Seam};
use vb_kit::{fmt_ms, time};

fn main() {
    if vb_kit::debug_build() {
        println!("DEBUG BUILD: these timings mean nothing");
    }
    let blood = Blood::load();
    println!("| Input | Bytes in | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |");
    println!("|---|---:|---:|---:|---:|---:|---:|");
    for (name, case) in gen::large() {
        let bytes: usize = case.inputs().iter().map(|b| b.len()).sum();
        let want = CSeam.call(&case);
        assert!(want.bytes().is_some(), "{name}: the reference reads it");
        let r = time(10, 60, || assert!(CSeam.call(&case).bytes().is_some()));
        let Some(b) = &blood else {
            println!("| {name} | {bytes} | {} | {} | | | |", fmt_ms(r.median_ns), fmt_ms(r.fastest_ns));
            continue;
        };
        assert_eq!(b.call(&case), want, "{name}");
        let t = time(10, 60, || assert!(b.call(&case).bytes().is_some()));
        println!(
            "| {name} | {bytes} | {} | {} | {} | {} | {:.2} |",
            fmt_ms(r.median_ns),
            fmt_ms(r.fastest_ns),
            fmt_ms(t.median_ns),
            fmt_ms(t.fastest_ns),
            t.median_ns as f64 / r.median_ns as f64
        );
    }
}
