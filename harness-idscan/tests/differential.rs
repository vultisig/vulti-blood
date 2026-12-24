//! The Blood library against the Rust reference on fresh random cases:
//! `VB_DIFF_CASES` (default 5,000) from `VB_DIFF_SEED` (default 1).
//!
//! The reference can panic (seam/idscan.h). There the Blood library must
//! trap, and nowhere else.

use vb_idscan::{gen, BloodSeam, CSeam, Idscan, RustRef};
use vb_kit::{Out, Tally};

fn env_u64(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect(name))
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let (n, seed) = (env_u64("VB_DIFF_CASES", 5_000) as usize, env_u64("VB_DIFF_SEED", 1));
    let cases = gen::random_cases(seed, n);
    // The reference's panics are counted: keep them off the output. (The
    // one test of this file, so no other's panic is hidden.)
    let hook = std::panic::take_hook();
    std::panic::set_hook(Box::new(|_| {}));
    let wants: Vec<Out> = cases.iter().map(|c| RustRef.run(c)).collect();
    let seams: Vec<Out> = cases.iter().map(|c| CSeam.run(c)).collect();
    std::panic::set_hook(hook);
    assert!(wants == seams, "the reference differs from its own C exports");

    let mut t = Tally::new();
    let (mut items, mut panics, mut both, mut wrong) = ([0; 3], 0, 0, Vec::new());
    for (i, (c, want)) in cases.iter().zip(&wants).enumerate() {
        let got = blood.run(c);
        let trap = blood.lib.take_trap();
        if want.is_trap() {
            panics += 1;
            both += trap.is_some() as usize;
            if trap.is_none() {
                wrong.push(i + 1);
            }
            continue;
        }
        items[i % 3] += want.bytes().is_some() as usize;
        t.case(c.op, i + 1, want.bytes(), got.bytes(), trap.as_ref());
    }
    println!(
        "Blood library against the reference, {n} random cases, seed {seed}\n\
         (items found: {} mrz, {} aamva, {} printed):\n{}  \
         the reference panicked on {panics}; the Blood library trapped on {both} of those",
        items[0], items[1], items[2], t.report()
    );
    t.assert_clean();
    assert!(wrong.is_empty(), "the reference panicked and Blood did not: cases {wrong:?}");
}
