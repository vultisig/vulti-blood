//! Times the usage seam through the Rust reference, called directly and
//! through the C symbols, and through the Blood library's C symbols when
//! it is built (`target/blood/`, or `VB_BLOOD_LIB`). The Blood rows are
//! measured against "Rust, C seam": the same calls, the same buffers.
//!
//! `cargo run --release --bin baseline [-- --json]`

use std::hint::black_box;
use std::time::Instant;
use vb_harness::blood::BloodSeam;
use vb_harness::gen::{self, Rng, NOW};
use vb_harness::seam_c::CSeam;
use vb_harness::usage::{frame, RustRef, Usage};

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
    /// Median over "Rust, C seam"'s for the same operation (Blood rows).
    ratio: Option<f64>,
}

const RUST_SEAM: &str = "Rust, C seam";
const BLOOD_SEAM: &str = "Blood, C seam";

fn main() {
    let json = std::env::args().any(|a| a == "--json");
    let debug = cfg!(debug_assertions);

    let mut rng = Rng::new(0xBA5E_11E5);
    // A full record: 2,000 entries of 10 days, 20,000 cells.
    let full = gen::notes(&mut rng, 2_000, 10, NOW).into_bytes();
    let own = frame::own(&gen::own_recent(&mut rng, 200, 2_000, NOW));
    let three = gen::records(&mut rng, 3, 2_000, 10, NOW);
    let id = gen::id(1_000).into_bytes();

    // The Blood library, when it is built. A library that is there and
    // does not load is an error, not an absence.
    let mut notes: Vec<String> = Vec::new();
    let blood = if BloodSeam::built() {
        match BloodSeam::load() {
            Ok(b) => Some(b),
            Err(e) => {
                eprintln!("error: the Blood library does not load: {e}");
                std::process::exit(1);
            }
        }
    } else {
        notes.push(format!(
            "Blood library not built ({}): no Blood rows.",
            BloodSeam::path().display()
        ));
        None
    };

    let mut imps: Vec<(&'static str, &dyn Usage)> = vec![("Rust, direct", &RustRef), (RUST_SEAM, &CSeam)];
    if let Some(b) = &blood {
        // Timing a wrong answer says nothing: check the three answers
        // against the reference's first.
        let wrong: Vec<&str> = [
            ("add", b.add(&full, &own, NOW) == RustRef.add(&full, &own, NOW)),
            ("summary", b.summary(&three, NOW) == RustRef.summary(&three, NOW)),
            ("entry", b.entry(&three, &id, NOW) == RustRef.entry(&three, &id, NOW)),
        ]
        .into_iter()
        .filter(|(_, same)| !same)
        .map(|(op, _)| op)
        .collect();
        if let Some(t) = b.take_trap() {
            notes.push(format!("WARNING: the Blood library trapped on a benchmark input ({t}); its times are of a failed call."));
        }
        if !wrong.is_empty() {
            notes.push(format!(
                "WARNING: the Blood library's answer differs from the reference's for: {}. Its times are of a wrong answer.",
                wrong.join(", ")
            ));
        }
        if !b.reports_traps() {
            notes.push("The Blood library has no blood_last_trap_code: a trap would not be seen.".into());
        }
        imps.push((BLOOD_SEAM, b));
    }
    let mut rows = Vec::new();
    for (imp, u) in imps {
        let out = u.add(&full, &own, NOW).unwrap_or_default();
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
            ratio: None,
        });

        let out = u.summary(&three, NOW).unwrap_or_default();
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
            ratio: None,
        });

        let out = u.entry(&three, &id, NOW).unwrap_or_default();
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
            ratio: None,
        });
    }
    rows.sort_by_key(|r| match r.op {
        "add" => 0,
        "summary" => 1,
        _ => 2,
    });
    for i in 0..rows.len() {
        if rows[i].imp == BLOOD_SEAM {
            let rust = rows
                .iter()
                .find(|r| r.op == rows[i].op && r.imp == RUST_SEAM)
                .map(|r| r.median);
            rows[i].ratio = rust.map(|m| rows[i].median / m);
        }
    }
    if let Some(b) = &blood {
        if b.traps() > 0 {
            notes.push(format!("WARNING: {} timed calls into the Blood library trapped.", b.traps()));
        }
    }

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
                    "ratio_to_rust_c_seam": r.ratio.map(|x| (x * 1000.0).round() / 1000.0),
                })
            })
            .collect();
        println!(
            "{}",
            serde_json::json!({
                "module": "usage", "machine": machine, "build": build,
                "runs": RUNS, "warm_up": WARM, "rows": v,
                "blood": blood.as_ref().map(|b| b.lib_path().display().to_string()),
                "notes": notes,
            })
        );
    } else {
        println!("usage seam, {machine}, {build} build, median and fastest of {RUNS} runs after {WARM} warm-up");
        println!();
        // The ratio column only when there is a Blood row to give it to.
        let with_ratio = blood.is_some();
        if with_ratio {
            println!("| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |");
            println!("|---|---:|---:|---|---:|---:|---:|");
        } else {
            println!("| Operation | Input | Output | Implementation | Median | Fastest |");
            println!("|---|---:|---:|---|---:|---:|");
        }
        for r in &rows {
            let ratio = match (with_ratio, r.ratio) {
                (false, _) => String::new(),
                (true, Some(x)) => format!(" {x:.2}x |"),
                (true, None) => " |".into(),
            };
            println!(
                "| `{}`: {} | {} B | {} B | {} | {:.3} ms | {:.3} ms |{}",
                r.op,
                r.what,
                r.input,
                r.output,
                r.imp,
                r.median / 1e3,
                r.min / 1e3,
                ratio
            );
        }
        if with_ratio {
            println!();
            println!("Blood / Rust: the Blood library's median over \"{RUST_SEAM}\"'s, the same calls through the same C symbols. Under 1 is faster.");
        }
        for n in &notes {
            println!();
            println!("{n}");
        }
    }
    if debug {
        eprintln!("warning: this is a debug build; its times are not a baseline. Use --release.");
    }
}
