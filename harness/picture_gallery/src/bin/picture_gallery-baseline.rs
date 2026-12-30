//! Times the gallery's pictures and the attacks through the C seam, the
//! Rust reference and the Blood library in turn, after checking that the
//! answers are the same.
//! `cargo run --release -p vb-picture_gallery --bin picture_gallery-baseline [word ...]`
//! (only the rows whose name has one of the words)
//!
//! `... picture_gallery-baseline once rust|blood INDEX W H` draws one
//! gallery picture and stops, for `/usr/bin/time -l` to measure; with
//! `photo` for INDEX, an 1800 px photo of an inkjet print of a W x H one.
//!
//! Threads: at most 8 on both sides (par.rs; in Blood at most 8 runs of rows
//! on its task pool, which `BLOOD_THREADS` can make smaller), for the noise
//! and the blurs of 65,536 values or more. The rest is one thread.

use std::hint::black_box;
use std::time::Instant;
use vb_kit::{debug_build, fmt_ms, Rng};
use vb_picture_gallery::api::{Blood, Case, Fns, RustC, Seam};
use vb_picture_gallery::gen::{self, bits, Kind};
use vb_picture_gallery::picture::hidden::gallery::{GALLERY, STYLES};

const WARM: usize = 2;

/// Median and fastest, in ns.
fn sorted(mut v: Vec<u64>) -> (u64, u64) {
    v.sort_unstable();
    (v[v.len() / 2], v[0])
}

fn timed(s: &impl Seam, c: &Case) -> u64 {
    let t = Instant::now();
    black_box(s.run(black_box(c)));
    t.elapsed().as_nanos() as u64
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let rust = RustC(Fns::reference());
    let blood = Blood::load_or_skip();
    if args.first().is_some_and(|a| a == "once") {
        let n: Vec<u64> = args[3..5].iter().map(|x| x.parse().expect("a number")).collect();
        let c = if args[2] == "photo" {
            let img = gen::image(&mut Rng::new(1), Kind::Picture, n[0] as usize, n[1] as usize);
            Case::new("print_photo", vec![img], vec![0, bits(1800.0), bits(0.2), bits(4.0), 1])
        } else {
            Case::new("gallery", vec![], vec![args[2].parse().expect("an index"), n[0], n[1]])
        };
        let out = match args[1].as_str() {
            "rust" => rust.run(&c),
            _ => blood.expect("the library").run(&c),
        };
        println!("{} bytes", out.bytes().map_or(0, <[u8]>::len));
        return;
    }
    let runs: usize = std::env::var("VB_RUNS").map_or(31, |s| s.parse().expect("VB_RUNS"));
    let r = &mut Rng::new(0xBA5E);
    let (w, h) = (1024, 768);
    let img = gen::image(r, Kind::Picture, w, h);
    let one = |op: &str, n: Vec<u64>| Case::new(op, vec![img.clone()], n);
    let photo = |printer: u64| vec![printer, bits(1100.0), bits(0.2), bits(4.0), 1];
    let mut cases: Vec<(String, Case)> = (0..GALLERY as u64)
        .map(|i| {
            let c = Case::new("gallery", vec![], vec![i, w as u64, h as u64]);
            (format!("gallery {i} {:?} {}", STYLES[i as usize % 12], i / 12), c)
        })
        .collect();
    for (what, c) in [
        ("attack jpeg 60", one("jpeg", vec![60])),
        ("attack noise 0.02", one("noise", vec![bits(0.02), 1])),
        ("attack quantize", one("quantize", vec![])),
        ("attack shrink to 800", one("shrink", vec![800])),
        ("attack screenshot", one("screenshot", vec![])),
        ("attack print_photo inkjet, 1100 px", one("print_photo", photo(0))),
        ("attack print_photo laser, 1100 px", one("print_photo", photo(1))),
    ] {
        cases.push((what.to_string(), c));
    }
    cases.retain(|(n, _)| args.is_empty() || args.iter().any(|a| n.contains(a.as_str())));

    if debug_build() {
        println!("WARNING: a debug build; these times mean nothing.");
    }
    println!(
        "{w}x{h}; {runs} runs each, in turn, after {WARM} warm-ups; BLOOD_THREADS={}\n",
        std::env::var("BLOOD_THREADS").unwrap_or("unset".into())
    );
    println!("| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood/Rust median | fastest |");
    println!("|---|---|---|---|---|---|---|");
    for (what, c) in &cases {
        let same = blood.as_ref().is_none_or(|b| b.run(c) == rust.run(c));
        let (mut a, mut b) = (Vec::new(), Vec::new());
        for i in 0..WARM + runs {
            let x = timed(&rust, c);
            let y = blood.as_ref().map_or(0, |b| timed(b, c));
            if i >= WARM {
                a.push(x);
                b.push(y);
            }
        }
        let ((am, af), (bm, bf)) = (sorted(a), sorted(b));
        println!(
            "| {what} | {} | {} | {} | {} | {:.2} | {:.2}{} |",
            fmt_ms(am),
            fmt_ms(af),
            fmt_ms(bm),
            fmt_ms(bf),
            bm as f64 / am as f64,
            bf as f64 / af as f64,
            if same { "" } else { " ANSWERS DIFFER" }
        );
    }
}
