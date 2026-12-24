//! The hardened estimate against the one before it (336499a): no password of
//! ASCII up to the 256 characters scored is rated higher than it was.
//! `VB_DIFF_CASES` passwords (default 5,000), seed `VB_DIFF_SEED` (default 1).

use vb_health::{gen, reference};
use vb_kit::Rng;

#[test]
fn no_password_is_rated_higher_than_before() {
    let env = |name: &str, default| {
        std::env::var(name).map_or(default, |s: String| s.parse().expect(name))
    };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1));
    let (mut n, mut lower) = (0, 0);
    for i in 0..env("VB_DIFF_CASES", 5_000) {
        let p = gen::password(&mut r, 256);
        if !p.is_ascii() || p.len() > 256 {
            continue;
        }
        let now = reference::estimate_bits(&p, &[]) as f64 / reference::BIT as f64;
        let was = reference::before::estimate_bits(&p);
        // Each piece is rounded up by a 2^-20th of a bit.
        assert!(now <= was + 1e-3, "password {i}: {now} bits, {was} before");
        n += 1;
        lower += (now < was - 1e-3) as u32;
    }
    println!("{n} passwords, {lower} rated lower than before, none higher");
}
