//! The Blood library against the Rust reference on fresh random cases,
//! beyond the fixed vectors: `VB_DIFF_CASES` of them (default 5,000) from
//! seed `VB_DIFF_SEED` (default 1), about a third with damaged input.
//!
//! Skipped when the library is not built, unless `VB_REQUIRE_BLOOD=1`.
//!
//! The reference can panic: it adds to numbers it read without a check,
//! and this build checks overflow. Such a case has no right answer to
//! compare with, so it is left out of the comparison and counted; what
//! the Blood library did with it (a trap or a result) is counted too.

use std::panic::{catch_unwind, AssertUnwindSafe};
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
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let n = env_u64("VB_DIFF_CASES", 5_000) as usize;
    let seed = env_u64("VB_DIFF_SEED", 1);
    let cases = gen::random_cases(seed, n);

    // The reference's panics are expected here and counted; keep their
    // messages off the output. This file has the one test, so no other
    // thread's panic is hidden.
    // `VB_DIFF_SHOW_PANICS=1` shows them.
    let hook = std::panic::take_hook();
    if std::env::var("VB_DIFF_SHOW_PANICS").as_deref() != Ok("1") {
        std::panic::set_hook(Box::new(|_| {}));
    }
    let wants: Vec<Option<Option<String>>> = cases
        .iter()
        .map(|c| {
            catch_unwind(AssertUnwindSafe(|| gen::run(&RustRef, c.op, &c.args)))
                .ok()
                .map(|r| r.expect("a generated case runs"))
        })
        .collect();
    std::panic::set_hook(hook);

    let mut tally = Tally::default();
    let (mut panicked, mut panicked_and_trapped, mut with_result) = (0, 0, 0);
    for (i, (c, want)) in cases.iter().zip(&wants).enumerate() {
        let got = gen::run(&blood, c.op, &c.args).expect("a generated case runs");
        let trap = blood.take_trap();
        match want {
            Some(want) => {
                with_result += want.is_some() as usize;
                tally.case(&format!("seed {seed} case {}", i + 1), c.op, want, &got, trap)
            }
            None => {
                panicked += 1;
                panicked_and_trapped += trap.is_some() as usize;
            }
        }
    }
    println!(
        "Blood library against the Rust reference, {n} random cases, seed {seed} \
         ({with_result} with a result):\n{}  the reference panicked on {panicked} \
         (left out; the Blood library trapped on {panicked_and_trapped} of them)",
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
