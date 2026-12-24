//! Times `analyze_with_usage` on a vault of 5,000 logins, and its parts:
//! `cargo run --release -p vb-health --bin baseline`.

use std::hint::black_box;
use vb_health::{gen, CSeam, Call, Health, RustRef};
use vb_kit::{fmt_ms, time, Timing};

fn main() {
    if vb_kit::debug_build() {
        eprintln!("warning: a debug build; its times are not a baseline. Use --release.");
    }
    let whole = gen::realistic(5_000);
    let none = vec![0u8; 4];
    let mut rows: Vec<(&str, Call)> = vec![
        (
            "analyze_with_usage, 5,000 logins, replies for a tenth, 3 records",
            whole.clone(),
        ),
        (
            "analyze, the same logins, no replies",
            Call::new("analyze", vec![whole.args[0].clone(), none], whole.now),
        ),
        (
            "breach_prefixes, the same logins",
            Call::new("breach_prefixes", vec![whole.args[0].clone()], 0),
        ),
        (
            "analyze, no logins",
            Call::new("analyze", vec![vec![0; 4], vec![0; 4]], whole.now),
        ),
        (
            "estimate_bits, 13 characters",
            Call::new("estimate_bits", vec![b"BridgeOrbit4.".to_vec()], 0),
        ),
        (
            "estimate_bits, 20,000 characters",
            Call::new("estimate_bits", vec![b"qwertyuiop-Zx9".repeat(1429)], 0),
        ),
    ];
    let rust = CSeam::reference();
    let blood = CSeam::blood();
    println!("health seam, median and fastest of 31 runs after 3 warm-up");
    println!("| Call | Input | Rust, C seam: median (fastest) | Blood, C seam: median (fastest) | Blood / Rust |");
    println!("|---|---:|---:|---:|---:|");
    for (what, c) in rows.drain(..) {
        let want = RustRef.run(&c);
        assert_eq!(rust.run(&c), want, "{what}");
        let input: usize = c.args.iter().map(Vec::len).sum();
        // Turn about, so that a busy spell falls on both.
        // Turn about, so that a busy spell falls on both.
        let sides: Vec<&CSeam> = [Some(&rust), blood.as_ref()]
            .into_iter()
            .flatten()
            .collect();
        let mut ns = vec![Vec::new(); sides.len()];
        for round in 0..3 + 31 {
            for (s, ns) in sides.iter().zip(&mut ns) {
                let one = time(0, 1, || {
                    black_box(s.run(black_box(&c)));
                });
                if round >= 3 {
                    ns.push(one.median_ns);
                }
            }
        }
        for s in &sides {
            assert!(
                s.run(&c) == want,
                "{what}: a wrong answer is not worth timing"
            );
        }
        let t: Vec<Timing> = ns
            .into_iter()
            .map(|mut n| {
                n.sort_unstable();
                Timing {
                    median_ns: n[n.len() / 2],
                    fastest_ns: n[0],
                }
            })
            .collect();
        let show = |t: &Timing| format!("{} ({})", fmt_ms(t.median_ns), fmt_ms(t.fastest_ns));
        let (b, ratio) = match t.get(1) {
            Some(b) => (
                show(b),
                format!(
                    "{:.2} ({:.2})",
                    b.median_ns as f64 / t[0].median_ns as f64,
                    b.fastest_ns as f64 / t[0].fastest_ns as f64
                ),
            ),
            None => ("not built".into(), "".into()),
        };
        println!("| {what} | {input} B | {} | {b} | {ratio} |", show(&t[0]));
    }
    if let Some(b) = &blood {
        assert_eq!(b.traps(), 0);
    }
}
