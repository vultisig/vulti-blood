//! The Blood library against the Rust reference on fresh random cases:
//! `VB_DIFF_CASES` of them (default 5,000) from seed `VB_DIFF_SEED`
//! (default 1).

use vb_kit::Tally;
use vb_login_page::{gen, BloodSeam, RustRef};

fn env_u64(name: &str, default: u64) -> u64 {
    match std::env::var(name) {
        Ok(s) => s.parse().unwrap_or_else(|_| panic!("{name}={s} is not a number")),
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
    let (mut tally, mut some, mut bad) = (Tally::new(), 0, 0);
    for (i, c) in gen::random_cases(seed, n).iter().enumerate() {
        let want = gen::run(&RustRef, c);
        some += want.as_ref().is_some_and(|w| w[0] == 1) as usize;
        bad += want.is_none() as usize;
        let got = gen::run(&blood, c);
        let trap = blood.lib.take_trap();
        if (want != got || trap.is_some()) && tally.mismatches() < 3 {
            println!("case {}: {:?}", i + 1, c.args.iter().map(|a| a.escape_ascii().to_string()).collect::<Vec<_>>());
        }
        tally.case(c.op, i + 1, want.as_deref(), got.as_deref(), trap.as_ref());
    }
    println!(
        "Blood against the Rust reference, {n} random cases, seed {seed} ({some} with an address, {bad} not UTF-8), {} traps:\n{}",
        blood.lib.traps(),
        tally.report()
    );
    tally.assert_clean();
}
