//! Times the usage seam through the Rust reference, called directly and
//! through the C symbols. The Blood port is timed by the same code once
//! `CSeam` resolves to it.
//!
//! `cargo run --release --bin baseline [-- --json]`

use std::hint::black_box;
use std::time::Instant;
use vb_harness::gen::{self, Rng, NOW};
use vb_harness::seam_c::CSeam;
use vb_harness::usage::{RustRef, Usage};

const WARM: usize = 5;
const RUNS: usize = 41;

/// (median, min) in microseconds.
fn time(mut f: impl FnMut()) -> (f64, f64) {
    for _ in 0..WARM {
        f();
    }
    let mut t: Vec<f64> = (0..RUNS)
        .map(|_| {
            let s = Instant::now();
            f();
            s.elapsed().as_secs_f64() * 1e6
        })
        .collect();
    t.sort_by(|a, b| a.partial_cmp(b).unwrap());
    (t[RUNS / 2], t[0])
}

struct Row {
    op: &'static str,
    what: String,
    input: usize,
    output: usize,
    imp: &'static str,
    median: f64,
    min: f64,
}

fn main() {
    let json = std::env::args().any(|a| a == "--json");
    let debug = cfg!(debug_assertions);

    let mut rng = Rng::new(0xBA5E_11E5);
    // A full record: 2,000 entries of 10 days, 20,000 cells.
    let full = gen::notes(&mut rng, 2_000, 10, NOW);
    let own = gen::own_recent(&mut rng, 200, 2_000, NOW);
    let three = gen::records(&mut rng, 3, 2_000, 10, NOW);
    let id = gen::id(1_000);

    let imps: [(&'static str, &dyn Usage); 2] = [("Rust, direct", &RustRef), ("Rust, C seam", &CSeam)];
    let mut rows = Vec::new();
    for (imp, u) in imps {
        let out = u.add(&full, &own, NOW).expect("uses are added");
        let (median, min) = time(|| {
            black_box(u.add(black_box(&full), black_box(&own), NOW));
        });
        rows.push(Row {
            op: "add",
            what: "parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it".into(),
            input: full.len() + own.len(),
            output: out.len(),
            imp,
            median,
            min,
        });

        let out = u.summary(&three, NOW).expect("a summary");
        let (median, min) = time(|| {
            black_box(u.summary(black_box(&three), NOW));
        });
        rows.push(Row {
            op: "summary",
            what: "3 full records".into(),
            input: three.len(),
            output: out.len(),
            imp,
            median,
            min,
        });

        let out = u.entry(&three, &id, NOW).expect("an entry");
        let (median, min) = time(|| {
            black_box(u.entry(black_box(&three), black_box(&id), NOW));
        });
        rows.push(Row {
            op: "entry",
            what: "one entry in 3 full records".into(),
            input: three.len() + id.len(),
            output: out.len(),
            imp,
            median,
            min,
        });
    }
    rows.sort_by_key(|r| match r.op {
        "add" => 0,
        "summary" => 1,
        _ => 2,
    });

    let machine = format!("{} {}", std::env::consts::OS, std::env::consts::ARCH);
    let build = if debug { "debug" } else { "release" };
    if json {
        let v: Vec<serde_json::Value> = rows
            .iter()
            .map(|r| {
                serde_json::json!({
                    "op": r.op, "impl": r.imp, "what": r.what,
                    "input_bytes": r.input, "output_bytes": r.output,
                    "median_us": (r.median * 10.0).round() / 10.0,
                    "min_us": (r.min * 10.0).round() / 10.0,
                })
            })
            .collect();
        println!(
            "{}",
            serde_json::json!({
                "module": "usage", "machine": machine, "build": build,
                "runs": RUNS, "warm_up": WARM, "rows": v,
            })
        );
    } else {
        println!("usage seam, {machine}, {build} build, median and fastest of {RUNS} runs after {WARM} warm-up");
        println!();
        println!("| Operation | Input | Output | Implementation | Median | Fastest |");
        println!("|---|---:|---:|---|---:|---:|");
        for r in &rows {
            println!(
                "| `{}`: {} | {} B | {} B | {} | {:.3} ms | {:.3} ms |",
                r.op,
                r.what,
                r.input,
                r.output,
                r.imp,
                r.median / 1e3,
                r.min / 1e3
            );
        }
    }
    if debug {
        eprintln!("warning: this is a debug build; its times are not a baseline. Use --release.");
    }
}
