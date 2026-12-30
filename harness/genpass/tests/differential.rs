//! Blood against the reference on fresh random cases: `VB_DIFF_CASES`
//! (default 5,000) from seed `VB_DIFF_SEED` (default 1).

use vb_genpass::{gen, BloodSeam, Case, Genpass, RustRef};
use vb_kit::Tally;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().unwrap_or_else(|_| panic!("{name}={s} is not a number")))
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(b) = BloodSeam::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5_000), env("VB_DIFF_SEED", 1));
    let mut t = Tally::new();
    let (mut made, mut refused_draws, mut none) = (0, 0, 0);
    for (i, c) in gen::random_cases(seed, n as usize).iter().enumerate() {
        let want = RustRef.run(c);
        if let Case::Generate { style: s, .. } = c {
            match &want {
                Some(w) => {
                    made += 1;
                    let used = u32::from_le_bytes(w[..4].try_into().unwrap()) as u64;
                    refused_draws += (used / 4 > s.words + s.digits + s.special) as usize;
                }
                None => none += 1,
            }
        }
        let got = b.run(c);
        t.case(c.op(), i + 1, want.as_deref(), got.as_deref(), b.take_trap().as_ref());
    }
    println!(
        "Blood against the reference, seed {seed}: {} cases, {} mismatches, {} traps\n  passwords: {made} made ({refused_draws} with refused draws), {none} with no result\n{}",
        t.cases(), t.mismatches(), b.lib.traps(), t.report()
    );
    t.assert_clean();
}
