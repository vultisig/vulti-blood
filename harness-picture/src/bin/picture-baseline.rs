//! Times the operations through the C seam, the Rust reference and the
//! Blood library in turn, on large inputs, after checking that the answers
//! are the same.
//! `cargo run --release -p vb-picture --bin picture-baseline [op ...]`
//!
//! Threads: both use up to 8 for row work, when it has 65,536 values or
//! more; `BLOOD_THREADS` can lower the Blood library's. The rows
//! marked "1 thread" are one thread on both sides whatever the setting:
//! the operation has no row work, or too little.

use std::hint::black_box;
use std::time::Instant;
use vb_kit::{debug_build, Rng};
use vb_picture::api::{Blood, Case, Fns, RustC, Seam};
use vb_picture::gen::{self, bits, Kind};

const WARM: usize = 3;
const RUNS: usize = 31;

fn fmt(ns: u64) -> String {
    if ns < 100_000 {
        format!("{:.2} us", ns as f64 / 1e3)
    } else {
        vb_kit::fmt_ms(ns)
    }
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
    let only: Vec<String> = std::env::args().skip(1).collect();
    let r = &mut Rng::new(0xBA5E);
    let img = gen::image(r, Kind::Picture, 2048, 2048);
    let small = gen::image(r, Kind::Picture, 255, 255);
    let car = gen::carray(r, Kind::Noise, 1024, 1024, false);
    let rgba = r.bytes(4 * 2048 * 2048);
    let f = gen::f32_list(&gen::floats(r, Kind::Noise, 512, 512));
    let g = gen::f32_list(&gen::floats(r, Kind::Noise, 512, 512));
    let row = gen::carray(r, Kind::Noise, 16384, 1, false);
    let msg: Vec<u8> = r.bytes(160).iter().map(|x| x & 1).collect();
    let soft = gen::f32_list(&gen::soft(r, 160, 0.6, 17));
    let none = gen::f32_list(&gen::soft(r, 0, 0.6, 17));
    let long = gen::f32_list(&gen::soft(r, 16_000, 0.6, 17));
    let mut cases = vec![
        ("blur 2048x2048, sigma 2", Case::new("blur", vec![img.clone()], vec![bits(2.0)])),
        ("blur 2048x2048, sigma 12", Case::new("blur", vec![img.clone()], vec![bits(12.0)])),
        ("blur 255x255, sigma 12 (1 thread)", Case::new("blur", vec![small.clone()], vec![bits(12.0)])),
        ("resize 2048x2048 to 1000x1000", Case::new("resize", vec![img.clone()], vec![1000, 1000])),
        ("resize 255x255 to 1024x1024 (1 thread)", Case::new("resize", vec![small], vec![1024, 1024])),
        ("whiten 2048x2048, 3 and 0.7", Case::new("whiten", vec![img.clone()], vec![bits(3.0), bits(0.7)])),
        ("fft2 1024x1024", Case::new("fft2", vec![car], vec![0])),
        ("fft2 16384x1 (1 thread)", Case::new("fft2", vec![row], vec![0])),
        ("xcorr 512x512", Case::new("xcorr", vec![f, g], vec![512])),
        ("noise 1024x1024 (1 thread)", Case::new("noise", vec![], vec![1024, 1024, bits(6.0), 3])),
        ("fbm 1024x1024, 5 octaves (1 thread)", Case::new("fbm", vec![], vec![1024, 1024, bits(60.0), 5, 3])),
        ("from_rgba 2048x2048 (1 thread)", Case::new("from_rgba", vec![rgba], vec![2048, 2048])),
        ("to_rgba 2048x2048 (1 thread)", Case::new("to_rgba", vec![img], vec![])),
        ("conv_encode 160 bits (1 thread)", Case::new("conv_encode", vec![msg], vec![])),
        ("conv_decode 0 bits: the call alone", Case::new("conv_decode", vec![none], vec![])),
        ("conv_decode 160 bits (1 thread)", Case::new("conv_decode", vec![soft], vec![])),
        ("conv_decode 16,000 bits (1 thread)", Case::new("conv_decode", vec![long], vec![])),
    ];
    cases.retain(|(_, c)| only.is_empty() || only.iter().any(|o| o == c.name()));

    if debug_build() {
        println!("WARNING: a debug build; these times mean nothing.");
    }
    let rust = RustC(Fns::reference());
    let blood = Blood::load_or_skip();
    println!(
        "{RUNS} runs each, in turn, after {WARM} warm-ups; BLOOD_THREADS={}\n",
        std::env::var("BLOOD_THREADS").unwrap_or("unset".into())
    );
    println!("| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood/Rust median | fastest |");
    println!("|---|---|---|---|---|---|---|");
    for (what, c) in &cases {
        let same = blood.as_ref().is_none_or(|b| b.run(c) == rust.run(c));
        let (mut a, mut b) = (Vec::new(), Vec::new());
        for i in 0..WARM + RUNS {
            let x = once(&rust, c);
            let y = blood.as_ref().map_or(0, |b| once(b, c));
            if i >= WARM {
                a.push(x);
                b.push(y);
            }
        }
        let ((am, af), (bm, bf)) = (sorted(a), sorted(b));
        println!(
            "| {what} | {} | {} | {} | {} | {:.2} | {:.2}{} |",
            fmt(am),
            fmt(af),
            fmt(bm),
            fmt(bf),
            bm as f64 / am as f64,
            bf as f64 / af as f64,
            if same { "" } else { " ANSWERS DIFFER" }
        );
    }
}
