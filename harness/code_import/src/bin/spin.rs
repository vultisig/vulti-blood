//! `spin CASE rust|blood SECONDS`: one of the baseline's or hostile's inputs
//! again and again, for a profiler (`sample PID`).

use std::time::{Duration, Instant};
use vb_code_import::{blood::Blood, gen, seam_c::CSeam, Seam};

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let all = gen::large().into_iter().chain(gen::hostile(16 * 1024 * 1024));
    let (name, case) = all.into_iter().find(|(n, _)| n.contains(&a[1])).expect("no such case");
    let blood = (a[2] == "blood").then(|| Blood::load().unwrap());
    let end = Instant::now() + Duration::from_secs(a[3].parse().unwrap());
    let (mut n, mut best) = (0u32, f64::MAX);
    while Instant::now() < end {
        let t = Instant::now();
        std::hint::black_box(match &blood {
            Some(b) => b.call(&case),
            None => CSeam.call(&case),
        });
        best = best.min(t.elapsed().as_secs_f64() * 1e3);
        n += 1;
    }
    println!("{name}: {} {n} runs, best {best:.3} ms", a[2]);
}
