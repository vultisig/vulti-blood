//! The Blood library against the Rust reference on fresh random cases:
//! `VB_DIFF_CASES` of them (default 5,000) from seed `VB_DIFF_SEED` (1).

use vb_kit::Tally;
use vb_merge::blood::Blood;
use vb_merge::gen::{random_cases, run};
use vb_merge::reference::RustRef;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect("a number"))
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5_000) as usize, env("VB_DIFF_SEED", 1));
    let mut t = Tally::new();
    let mut with = 0;
    for (i, c) in random_cases(seed, n).iter().enumerate() {
        let want = run(&RustRef, c);
        with += want.is_some() as usize;
        let got = run(&blood, c);
        t.case(&c.op, i + 1, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
    }
    println!(
        "Blood against the reference, {n} random cases, seed {seed} ({with} with a result, {} traps):\n{}",
        blood.traps(),
        t.report()
    );
    t.assert_clean();
}
