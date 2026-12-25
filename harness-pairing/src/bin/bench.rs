//! Each public operation, Blood against Rust, on the same inputs: the median
//! of VPR_RUNS runs (default 31), both sides timed one after the other in
//! each. The Blood side takes its state from bytes at each call, which is
//! the harness's work and not the module's; so is the copying around the
//! smallest operations, on both sides. That alone is timed too, and taken off
//! in the ratio.
//!
//!     bench                          the table
//!     bench <blood|rust> <step> <n>  one operation over and over, for a profiler
use std::hint::black_box;
use std::time::Instant;
use vpr_pairing::*;

/// Only `f` is timed, in microseconds.
fn took<T>(f: impl FnOnce() -> T) -> f64 {
    let t = Instant::now();
    black_box(f());
    t.elapsed().as_nanos() as f64 / 1000.0
}

type Step<'a> = Box<dyn FnMut() -> f64 + 'a>;

fn main() {
    let runs: usize = std::env::var("VPR_RUNS").map_or(31, |v| v.parse().unwrap());
    let mut r = Rng::new(9);
    let (a, b) = (Who::new(&mut r), Who::new(&mut r));
    let (s1, s2, s3) = (r.bytes(400), r.bytes(400), r.bytes(400));
    let (pa, pb) = (allowed(Some(&[a.pin()])), allowed(Some(&[b.pin()])));
    let init = blood::new(1, &a, &s1).0.unwrap();
    let offer = init[..OFFER].to_vec();
    let (response, wait) = two(&blood::respond(&offer, &b, &pa, &s2).0.unwrap());
    let (finish, sa) = two(&blood::finish(&init, &a, &response, &pb, &s3).0.unwrap());
    let sb = blood::complete(&wait, &finish).unwrap();
    let fresh = || rust::new(1, &a, &s1).0.unwrap();
    let waiting = || rust::respond(&offer, &b, &pa, &s2).0.unwrap().1;
    let big = vec![7u8; 1 << 20];
    let small = vec![7u8; 1000];
    let (sealed, sealed_small) = (blood::seal(&mut sa.clone(), &big).unwrap(), blood::seal(&mut sa.clone(), &small).unwrap());
    let qr = blood::offer(3, &offer).unwrap();
    let linked = blood::offer(5, &qr).unwrap();
    let (rs, rr) = (std::cell::RefCell::new(rust::finish(fresh(), &a, &response, &pb, &s3).0.unwrap().1), std::cell::RefCell::new(rust::complete(waiting(), &finish).unwrap()));
    let roster: Vec<u8> = (1..=4u8).flat_map(|i| [vec![i], Who::new(&mut Rng::new(i as u64)).pin()].concat()).collect();
    let vault = forge::public(&forge::scalar(&mut r));
    let one = |f| -> &str { f };
    let zero = || -> Step { Box::new(|| 0.0) };
    // A session is taken from its bytes; the count stays where it was.
    let session = |op: u8, state: &Vec<u8>, m: &Vec<u8>| -> f64 {
        let mut s = state.clone();
        took(|| if op == 0 { blood::seal(&mut s, m) } else { blood::open(&mut s, m) })
    };
    let mut steps: Vec<(&str, usize, Step, Step, Step, Step)> = vec![
        (one("SoftwareIdentity::generate"), 200, Box::new(|| took(|| blood::generate(&s2))), Box::new(|| took(|| rust::generate(&s2))), zero(), zero()),
        (one("Pin::from_identity"), 10, Box::new(|| took(|| blood::identity(1, &a, &[]))), Box::new(|| took(|| rust::identity(1, &a, &[]))), zero(), zero()),
        (one("Initiator::new"), 10, Box::new(|| took(|| blood::new(1, &a, &s1))), Box::new(|| took(fresh)), zero(), zero()),
        (one("Responder::respond"), 5, Box::new(|| took(|| blood::respond(&offer, &b, &pa, &s2))), Box::new(|| took(|| rust::respond(&offer, &b, &pa, &s2))), zero(), zero()),
        (one("Initiator::finish"), 5, Box::new(|| took(|| blood::finish(&init, &a, &response, &pb, &s3))), Box::new(|| { let i = fresh(); took(|| rust::finish(i, &a, &response, &pb, &s3)) }), Box::new(|| took(|| blood::load(1, &init))), zero()),
        (one("Responder::complete"), 10, Box::new(|| took(|| blood::complete(&wait, &finish))), Box::new(|| { let w = waiting(); took(|| rust::complete(w, &finish)) }), Box::new(|| took(|| blood::load(2, &wait))), zero()),
        (one("Session::seal, 1 kB"), 50, Box::new(|| session(0, &sa, &small)), Box::new(|| took(|| rust::seal(&mut rs.borrow_mut(), &small))), Box::new(|| took(|| blood::load(3, &sa))), zero()),
        (one("Session::open, 1 kB"), 50, Box::new(|| session(1, &sb, &sealed_small)), Box::new(|| { *rr.borrow_mut() = rust::complete(waiting(), &finish).unwrap(); took(|| rust::open(&mut rr.borrow_mut(), &sealed_small)) }), Box::new(|| took(|| blood::load(3, &sb))), zero()),
        (one("Session::seal, 1 MiB"), 2, Box::new(|| session(0, &sa, &big)), Box::new(|| took(|| rust::seal(&mut rs.borrow_mut(), &big))), Box::new(|| took(|| blood::load(3, &sa))), zero()),
        (one("Session::open, 1 MiB"), 2, Box::new(|| session(1, &sb, &sealed)), Box::new(|| { *rr.borrow_mut() = rust::complete(waiting(), &finish).unwrap(); took(|| rust::open(&mut rr.borrow_mut(), &sealed)) }), Box::new(|| took(|| blood::load(3, &sb))), zero()),
        (one("Offer::from_bytes, to_bytes"), 50, Box::new(|| took(|| blood::offer(1, &offer))), Box::new(|| took(|| rust::offer(1, &offer))), zero(), zero()),
        (one("Offer::from_qr, to_bytes"), 50, Box::new(|| took(|| blood::offer(2, &linked))), Box::new(|| took(|| rust::offer(2, &linked))), zero(), zero()),
        (one("Offer::from_bytes, to_qr"), 50, Box::new(|| took(|| blood::offer(3, &offer))), Box::new(|| took(|| rust::offer(3, &offer))), zero(), zero()),
        (one("Offer::from_bytes, Debug"), 50, Box::new(|| took(|| blood::offer(4, &offer))), Box::new(|| took(|| rust::offer(4, &offer))), zero(), zero()),
        (one("qr_link"), 500, Box::new(|| took(|| blood::offer(5, &qr))), Box::new(|| took(|| rust::offer(5, &qr))), Box::new(|| took(|| blood::offer(7, &qr))), Box::new(|| took(|| rust::offer(7, &qr)))),
        (one("unlink_qr"), 500, Box::new(|| took(|| blood::offer(6, &linked))), Box::new(|| took(|| rust::offer(6, &linked))), Box::new(|| took(|| blood::offer(7, &linked))), Box::new(|| took(|| rust::offer(7, &linked)))),
        (one("Roster::id_of"), 20, Box::new(|| took(|| blood::roster(1, &roster, &roster[1..34]))), Box::new(|| took(|| rust::roster(1, &roster, &roster[1..34]))), Box::new(|| took(|| blood::roster(4, &roster, &[1]))), Box::new(|| took(|| rust::roster(4, &roster, &[1])))),
        (one("Roster::peers_of"), 20, Box::new(|| took(|| blood::roster(2, &roster, &[1]))), Box::new(|| took(|| rust::roster(2, &roster, &[1]))), Box::new(|| took(|| blood::roster(4, &roster, &[1]))), Box::new(|| took(|| rust::roster(4, &roster, &[1])))),
        (one("Roster::fingerprint"), 20, Box::new(|| took(|| blood::roster(3, &roster, &vault))), Box::new(|| took(|| rust::roster(3, &roster, &vault))), Box::new(|| took(|| blood::roster(4, &roster, &[1]))), Box::new(|| took(|| rust::roster(4, &roster, &[1])))),
        (one("Purpose from JSON and to it"), 500, Box::new(|| took(|| blood::purpose(b"\"Unlock\""))), Box::new(|| took(|| rust::purpose(b"\"Unlock\""))), Box::new(|| took(|| blood::offer(7, b"\"Unlock\""))), Box::new(|| took(|| rust::offer(7, b"\"Unlock\"")))),
    ];
    if let [_, side, name, n] = &std::env::args().collect::<Vec<_>>()[..] {
        let s = steps.iter_mut().find(|s| s.0.starts_with(name.as_str())).expect("no such step");
        let f = if side == "blood" { &mut s.2 } else { &mut s.3 };
        (0..n.parse().unwrap()).for_each(|_| { f(); });
        return;
    }
    println!("Microseconds.\n\n| Step | Blood | Rust | harness, Blood | harness, Rust | Blood / Rust, without the harness |\n|---|---|---|---|---|---|");
    for (name, n, blood, rust, bare_b, bare_r) in &mut steps {
        let mut t = [vec![], vec![], vec![], vec![]];
        for _ in 0..runs {
            for (v, f) in t.iter_mut().zip([&mut *blood, &mut *rust, &mut *bare_b, &mut *bare_r]) {
                v.push((0..*n).map(|_| f()).sum::<f64>() / *n as f64);
            }
        }
        let [x, y, bx, by] = t.map(|mut v| { v.sort_by(|a, b| a.partial_cmp(b).unwrap()); v[v.len() / 2] });
        let bare = |v: f64| if v > 0.0 { format!("{v:.2}") } else { String::new() };
        println!("| {name} | {x:.2} | {y:.2} | {} | {} | {:.2} |", bare(bx), bare(by), (x - bx) / (y - by));
    }
}
