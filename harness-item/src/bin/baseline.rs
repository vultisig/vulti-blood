//! Times the seam on a large and on an ordinary item, the Rust reference
//! and the Blood library through the same C symbols.
//! `cargo run --release -p vb-item --bin baseline`

use std::hint::black_box;
use vb_item::{blood::BloodSeam, gen, seam_c::CSeam, ItemOps};
use vb_kit::{debug_build, time, Timing};

fn us(t: Timing) -> String {
    format!("{:.2} / {:.2} us", t.median_ns as f64 / 1e3, t.fastest_ns as f64 / 1e3)
}

fn main() {
    if debug_build() {
        eprintln!("warning: a debug build; not a baseline. Use --release.");
    }
    let blood = BloodSeam::load_or_skip();
    let big = gen::big_item();
    let card = gen::plain(
        "card",
        "",
        &[
            ("issuer", "ANZ"),
            ("cardholder", "A Smith"),
            ("number", "4000 0000 0000 0002"),
            ("expiry", "08/29"),
            ("cvv", "000"),
            ("pin", "0000"),
        ],
    )
    .into_bytes();
    let qr = format!("WIFI:T:WPA;S:{};P:{};;", "Home\\;5G ".repeat(8), "a\\:b\\\\c ".repeat(8)).into_bytes();
    let rows: Vec<(&str, &str, Vec<&[u8]>)> = vec![
        ("json", "large ID", vec![&big]),
        ("photos", "large ID", vec![&big]),
        ("search_text", "large ID", vec![&big]),
        ("json", "card", vec![&card]),
        ("display_title", "card", vec![&card]),
        ("search_text", "card", vec![&card]),
        ("from_wifi_qr", "a code", vec![&qr]),
        ("kinds", "the table", vec![]),
    ];
    println!("Median / fastest of 101 runs (each the mean of a batch) after 10 warm-up.");
    println!("| Operation | Input | Rust, C seam | Blood, C seam | Blood / Rust |");
    println!("|---|---:|---:|---:|---:|");
    for (op, what, args) in rows {
        let batch = if args.first().is_some_and(|a| a.len() > 10_000) { 1 } else { 1000 };
        let run = |s: &dyn ItemOps| {
            let t = time(10, 101, || {
                for _ in 0..batch {
                    black_box(s.run(op, black_box(&args)));
                }
            });
            Timing { median_ns: t.median_ns, fastest_ns: t.fastest_ns }
        };
        let per = |t: Timing| Timing { median_ns: t.median_ns / batch, fastest_ns: t.fastest_ns / batch };
        let r = run(&CSeam);
        let size: usize = args.iter().map(|a| a.len()).sum();
        let (b, ratio) = match &blood {
            Some(lib) => {
                assert_eq!(lib.run(op, &args), CSeam.run(op, &args), "{op}: a wrong answer is not timed");
                let b = run(lib);
                assert_eq!(lib.lib.traps(), 0);
                (us(per(b)), format!("{:.2}x", b.median_ns as f64 / r.median_ns as f64))
            }
            None => ("not built".into(), String::new()),
        };
        println!("| `{op}`, {what} | {size} B | {} | {b} | {ratio} |", us(per(r)));
    }
}
