//! Blood beside Rust, each side looping inside itself: what the `speed`
//! binaries print (scripts/bench-lib.sh builds the library they load).
use crate::Lib;
use std::{hint::black_box, path::Path, time::Instant};

/// The library `VB_BENCH_LIB` names.
pub fn lib(module: &str) -> Lib {
    let p = std::env::var("VB_BENCH_LIB").expect("VB_BENCH_LIB: the library of scripts/bench-lib.sh");
    println!("{module}: {p}");
    println!("| Operation | Rust µs | Blood µs | Blood / Rust: median | fastest |\n|---|--:|--:|--:|--:|");
    Lib::load_from(module, Path::new(&p)).unwrap()
}

/// What a side gives for doing its operation so many times: a count of what
/// came out, which must be the other's, and the nanoseconds of the loop alone
/// (the clock starts when the inputs are read).
pub type Ran = (u64, u64);

/// The Rust side's loop.
#[inline(always)]
pub fn many(times: u64, f: impl Fn() -> u64) -> Ran {
    let t = Instant::now();
    let mut n = 0;
    for _ in 0..times {
        n += black_box(f());
    }
    (n, t.elapsed().as_nanos() as u64)
}

/// The Blood side's: `call` gets the 8 bytes its export writes the time to.
pub fn blood(call: impl FnOnce(*mut u8, usize) -> u64) -> Ran {
    let mut ns = [0u8; 8];
    let n = call(ns.as_mut_ptr(), 8);
    (n, u64::from_le_bytes(ns))
}

/// One row: rounds of a millisecond or more (or ten of
/// Blood's, where that is far slower), 31 of each side in turns (9 when
/// one takes over 20 ms); the first argument of the program picks rows.
pub fn row(name: &str, blood: &dyn Fn(u64) -> Ran, rust: &dyn Fn(u64) -> Ran) {
    if std::env::args().nth(1).is_some_and(|a| !name.contains(&a)) {
        return;
    }
    assert_eq!(blood(1).0, rust(1).0, "{name}");
    assert_eq!(blood(3).0, rust(3).0, "{name}");
    let time = |f: &dyn Fn(u64) -> Ran, times: u64| f(black_box(times)).1 as f64 / 1e3 / times as f64;
    time(blood, 2);
    let mut times = 1;
    while time(rust, times) * (times as f64) < 1000.0 && time(blood, times) * (times as f64) < 10_000.0
    {
        times *= 2;
    }
    let (mut b, mut r) = (vec![], vec![]);
    let rounds = if time(rust, times) * times as f64 > 20_000.0 { 9 } else { 31 };
    for _ in 0..rounds {
        b.push(time(blood, times));
        r.push(time(rust, times));
    }
    b.sort_by(f64::total_cmp);
    r.sort_by(f64::total_cmp);
    println!("| {name} | {:.3} | {:.3} | {:.2} | {:.2} |", r[rounds / 2], b[rounds / 2], b[rounds / 2] / r[rounds / 2], b[0] / r[0]);
}

/// [`many`] for a function that takes what it works on: made before the clock.
#[inline(always)]
pub fn many_of<T>(times: u64, ready: impl Fn() -> T, f: impl Fn(T) -> u64) -> Ran {
    let all: Vec<T> = (0..times).map(|_| ready()).collect();
    let t = Instant::now();
    let mut n = 0;
    for x in all {
        n += black_box(f(black_box(x)));
    }
    (n, t.elapsed().as_nanos() as u64)
}
