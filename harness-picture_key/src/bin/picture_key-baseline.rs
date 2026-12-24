//! Times hiding and reading through the C seam, the Rust reference and the
//! Blood library in turn, at the app's size, after checking that the
//! answers are the same.
//! `BLOOD_THREADS=8 cargo run --release -p vb-picture_key --bin picture_key-baseline`
//!
//! `BLOOD_THREADS` sets both sides (the reference never uses more than 8).
//! `VB_RUNS` (default 31) and `VB_WARM` (default 2).

use std::hint::black_box;
use std::time::Instant;
use vb_kit::{debug_build, fmt_ms};
use vb_picture_key::api::{Blood, Case, Fns, RustC, Seam};
use vb_picture_key::gen::{self, Kind};
use vb_picture_key::picture::hidden::{self, attack, image::Gray, BOOST, DEFAULT};

fn env(name: &str, default: usize) -> usize {
    std::env::var(name).ok().and_then(|s| s.parse().ok()).unwrap_or(default)
}

/// Median and fastest, in ns.
fn sorted(mut v: Vec<u64>) -> (u64, u64) {
    v.sort_unstable();
    (v[v.len() / 2], v[0])
}

fn once(s: &impl Seam, c: &Case) -> u64 {
    let t = Instant::now();
    black_box(s.run(black_box(c)));
    t.elapsed().as_nanos() as u64
}

fn main() {
    let (runs, warm) = (env("VB_RUNS", 31).max(1), env("VB_WARM", 2));
    let threads = env("BLOOD_THREADS", 0);
    vb_picture_key::set_reference_threads(threads);
    let (w, h) = (2048usize, 1536usize);
    let src = gen::picture(Kind::Gallery(1), w, h, 0);
    let k = gen::key(1);
    let marked = hidden::embed(&src, w, h, &k, &DEFAULT, &BOOST[3]);
    let g = Gray::from_rgba(&marked, w, h);
    let photo = attack::suite().remove(5).1(&g);
    let read = |g: &Gray| Case::new("read_gray", vec![gen::image(g), gen::params(&DEFAULT)], vec![]);
    let hide = |s: usize| {
        let i = vec![src.clone(), k.to_vec(), gen::params(&DEFAULT), gen::strength(&BOOST[s])];
        Case::new("embed", i, vec![w as u64, h as u64, 0])
    };
    let size = vec![w as u64, h as u64];
    let cases = [
        ("embed 2048x1536, step 3", hide(3)),
        ("embed 2048x1536, step 6 (textured)", hide(6)),
        ("find, the saved picture 2048x1536", Case::new("find", vec![marked], size.clone())),
        ("read, inkjet print photographed 2700x2160", read(&photo)),
        ("find, a picture with no key 2048x1536", Case::new("find", vec![src.clone()], size)),
    ];
    if debug_build() {
        println!("WARNING: a debug build; these times mean nothing.");
    }
    let rust = RustC(Fns::reference());
    let blood = Blood::load_or_skip();
    println!("{runs} runs each, in turn, after {warm} warm-ups; threads {threads} (0: Rust 8, Blood all)\n");
    println!("| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood/Rust median | fastest |");
    println!("|---|---|---|---|---|---|---|");
    for (what, c) in &cases {
        let same = blood.as_ref().is_none_or(|b| b.run(c) == rust.run(c));
        let (mut a, mut b) = (Vec::new(), Vec::new());
        for i in 0..warm + runs {
            let x = once(&rust, c);
            let y = blood.as_ref().map_or(0, |b| once(b, c));
            if i >= warm {
                a.push(x);
                b.push(y);
            }
        }
        let ((am, af), (bm, bf)) = (sorted(a), sorted(b));
        println!(
            "| {what} | {} | {} | {} | {} | {:.2} | {:.2}{} |",
            fmt_ms(am), fmt_ms(af), fmt_ms(bm), fmt_ms(bf),
            bm as f64 / am as f64,
            bf as f64 / af as f64,
            if same { "" } else { " ANSWERS DIFFER" }
        );
    }
}
