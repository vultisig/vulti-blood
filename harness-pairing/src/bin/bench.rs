//! Each step, Blood against Rust, on the same inputs: the median of VPR_RUNS
//! runs (default 21), both sides timed one after the other in each. The
//! Blood side carries its state over as bytes, which the Rust does not.
use std::hint::black_box;
use std::time::Instant;
use vpr_pairing::*;

fn main() {
    let runs: usize = std::env::var("VPR_RUNS").map_or(21, |v| v.parse().unwrap());
    let mut r = Rng::new(9);
    let (a, b) = (Who::new(&mut r), Who::new(&mut r));
    let (s1, s2, s3) = (r.bytes(400), r.bytes(400), r.bytes(400));
    let none = allowed(None);
    let init = blood::new(1, &a, &s1).0.unwrap();
    let offer = init[..OFFER].to_vec();
    let (response, wait) = two(&blood::respond(&offer, &b, &none, &s2).0.unwrap());
    let (finish, sa) = two(&blood::finish(&init, &a, &response, &none, &s3).0.unwrap());
    let fresh = || rust::new(1, &a, &s1).0.unwrap();
    let waiting = || rust::respond(&offer, &b, &none, &s2).0.unwrap().1;
    let big = vec![7u8; 1 << 20];
    println!("| Step | Blood | Rust | Blood / Rust |\n|---|---|---|---|");
    let row = |name: &str, n: usize, blood: &mut dyn FnMut() -> f64, rust: &mut dyn FnMut() -> f64| {
        let (mut tb, mut tr) = (vec![], vec![]);
        for _ in 0..runs {
            tb.push((0..n).map(|_| blood()).sum::<f64>() / n as f64);
            tr.push((0..n).map(|_| rust()).sum::<f64>() / n as f64);
        }
        let mid = |v: &mut Vec<f64>| { v.sort_by(|x, y| x.partial_cmp(y).unwrap()); v[v.len() / 2] };
        let (x, y) = (mid(&mut tb), mid(&mut tr));
        println!("| {name} | {x:.1} µs | {y:.1} µs | {:.2} |", x / y);
    };
    // Only the step itself is timed.
    fn took<T>(f: impl FnOnce() -> T) -> f64 {
        let t = Instant::now();
        black_box(f());
        t.elapsed().as_nanos() as f64 / 1000.0
    }
    row("Initiator::new", 10, &mut || took(|| blood::new(1, &a, &s1)), &mut || took(fresh));
    row("Responder::respond", 10, &mut || took(|| blood::respond(&offer, &b, &none, &s2)), &mut || took(|| rust::respond(&offer, &b, &none, &s2)));
    row("Initiator::finish", 10, &mut || took(|| blood::finish(&init, &a, &response, &none, &s3)), &mut || { let i = fresh(); took(|| rust::finish(i, &a, &response, &none, &s3)) });
    row("Responder::complete", 10, &mut || took(|| blood::complete(&wait, &finish)), &mut || { let w = waiting(); took(|| rust::complete(w, &finish)) });
    let (mut x, mut y) = (sa.clone(), rust::finish(fresh(), &a, &response, &none, &s3).0.unwrap().1);
    row("Session::seal, 1 MiB", 3, &mut || took(|| blood::seal(&mut x, &big)), &mut || took(|| rust::seal(&mut y, &big)));
    row("Offer::from_qr", 50, &mut { let t = blood::offer(3, &offer).unwrap(); move || took(|| blood::offer(2, &t)) }, &mut { let t = rust::offer(3, &offer).unwrap(); move || took(|| rust::offer(2, &t)) });
}
