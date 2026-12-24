//! The Blood library against the Rust reference on fresh random cases,
//! beyond the fixed vectors: `VB_DIFF_CASES` of them (default 5,000) from
//! seed `VB_DIFF_SEED` (default 1): about a third of the notes damaged,
//! some frames damaged, and times and numbers at the ends of their
//! ranges.
//!
//! Skipped when the library is not built, unless `VB_REQUIRE_BLOOD=1`.
//!
//! The reference must not panic (it once did, on a sum past its type):
//! a panic fails the test.

use vb_harness::blood::{BloodSeam, Tally};
use vb_harness::gen;
use vb_harness::usage::RustRef;

fn env_u64(name: &str, default: u64) -> u64 {
    match std::env::var(name) {
        Ok(s) => s
            .parse()
            .unwrap_or_else(|_| panic!("{name}={s} is not a number")),
        Err(_) => default,
    }
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let n = env_u64("VB_DIFF_CASES", 5_000) as usize;
    let seed = env_u64("VB_DIFF_SEED", 1);
    // The cases too large for the vectors file come first, every run.
    let mut cases = gen::heavy_cases();
    let heavy = cases.len();
    cases.extend(gen::random_cases(seed, n));
    // The reference first, library or not: this build checks overflow,
    // so every case is also a test of the reference's arithmetic.
    let wants: Vec<Option<Vec<u8>>> = cases.iter().map(|c| c.run(&RustRef)).collect();
    let with_result = wants.iter().filter(|w| w.is_some()).count();
    println!("the Rust reference: {heavy} large and {n} random cases, seed {seed}, no panic ({with_result} with a result)");

    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let mut tally = Tally::default();
    for (i, (c, want)) in cases.iter().zip(&wants).enumerate() {
        let got = c.run(&blood);
        let trap = blood.take_trap();
        tally.case(&format!("seed {seed} case {}", i + 1), c.op, want, &got, trap);
    }
    println!(
        "Blood library against the Rust reference, {heavy} large and {n} random cases, seed {seed} \
         ({with_result} with a result):\n{}",
        tally.report()
    );
    if !blood.reports_traps() {
        println!("  the library has no blood_last_trap_code: a trap would pass as an empty result");
    }
    assert!(
        tally.mismatches() == 0,
        "Blood: {} of {} random cases differ (seed {seed})\n{}",
        tally.mismatches(),
        tally.cases(),
        tally.report()
    );
}
