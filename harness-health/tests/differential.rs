//! The Blood library against the reference on fresh random cases:
//! `VB_DIFF_VAULTS` vaults (default 3,000) and `VB_DIFF_CASES` smaller cases
//! (default 5,000), from seed `VB_DIFF_SEED` (default 1).

use vb_health::{gen, CSeam, Health, RustRef};
use vb_kit::{Rng, Tally};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect(name))
}

#[test]
fn blood_agrees_with_the_reference() {
    let Some(blood) = CSeam::blood() else { return };
    let seed = env("VB_DIFF_SEED", 1);
    let mut r = Rng::new(seed);
    let mut tally = Tally::new();
    let mut none = 0;
    // What the reference found, all vaults together: the header's eight
    // counts, to see that every one of them was put to the test.
    let mut found = [0u64; 8];
    let mut run = |i: usize, c: &vb_health::Call| {
        let want = RustRef.run(c);
        none += want.is_none() as usize;
        if let (true, Some(w)) = (c.op == "analyze_with_usage", &want) {
            for (n, b) in found.iter_mut().zip(w[w.len() - 32..].chunks(4)) {
                *n += u32::from_le_bytes(b.try_into().unwrap()) as u64;
            }
        }
        let got = blood.run(c);
        tally.case(
            c.op,
            i,
            want.as_deref(),
            got.as_deref(),
            blood.take_trap().as_ref(),
        );
    };
    let vaults = env("VB_DIFF_VAULTS", 3_000) as usize;
    for i in 0..vaults {
        // Each vault through every operation that takes one.
        let c = gen::vault_case(&mut r, "analyze_with_usage", 5_000, 2_600);
        run(i, &c);
        run(
            i,
            &vb_health::Call::new("analyze", c.args[..2].to_vec(), c.now),
        );
        run(
            i,
            &vb_health::Call::new("breach_prefixes", c.args[..1].to_vec(), 0),
        );
    }
    for (i, c) in gen::long_replies().iter().enumerate() {
        run(i, c);
    }
    for i in 0..env("VB_DIFF_CASES", 5_000) as usize {
        run(i, &gen::entry_case(&mut r));
        run(i, &gen::small_case(&mut r, 2_600));
        run(i, &gen::changed_case(&mut r));
    }
    println!("Blood against the reference, seed {seed}, {vaults} vaults ({none} cases with no result):\n{}", tally.report());
    println!("  reused, weak, no code, old, breached, unused, checked, at risk: {found:?}");
    assert!(found.iter().all(|n| *n > 0));
    tally.assert_clean();
}
