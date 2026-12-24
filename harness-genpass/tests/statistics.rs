//! Every word, number and special character comes up, about equally
//! often, over 200,000 passwords on each side. A sanity check of the
//! mapping, not of a random source: the bytes are splitmix64's.

use std::collections::HashMap;
use vb_genpass::{BloodSeam, Case, Genpass, RustRef, Style};
use vb_kit::Rng;

const DRAWS: usize = 200_000;

/// Counts of the first word, the digits and the special character.
type Counts = (HashMap<String, usize>, HashMap<String, usize>, HashMap<String, usize>);

fn draw(u: &dyn Genpass) -> Counts {
    let mut rng = Rng::new(0x57A7);
    let mut c = Counts::default();
    for _ in 0..DRAWS {
        let case = Case::Generate { style: Style { words: 2, digits: 1, special: 1 }, random: rng.bytes(64) };
        let out = u.run(&case).expect("64 bytes are enough");
        let p = std::str::from_utf8(&out[4..]).unwrap();
        let n = p.len();
        let first = 1 + p[1..].find(|c: char| c.is_ascii_uppercase()).unwrap();
        *c.0.entry(p[..first].to_owned()).or_default() += 1;
        *c.1.entry(p[n - 4..n - 1].to_owned()).or_default() += 1;
        *c.2.entry(p[n - 1..].to_owned()).or_default() += 1;
    }
    c
}

/// Every one of `kinds` seen, and chi-square within six standard
/// deviations of its mean for a uniform choice.
fn uniform(what: &str, m: &HashMap<String, usize>, kinds: usize) {
    let want = DRAWS as f64 / kinds as f64;
    let chi: f64 = m.values().map(|n| (*n as f64 - want).powi(2) / want).sum();
    let df = (kinds - 1) as f64;
    let (lo, hi) = (m.values().min().unwrap(), m.values().max().unwrap());
    println!("  {what}: {} of {kinds} seen, {lo}..={hi} times each (expected {want:.1}), chi-square {chi:.1} for {df} degrees", m.len());
    assert_eq!(m.len(), kinds, "{what}");
    assert!((chi - df).abs() < 6.0 * (2.0 * df).sqrt(), "{what}: chi-square {chi}");
}

fn check(name: &str, u: &dyn Genpass) -> Counts {
    let c = draw(u);
    println!("{name}, {DRAWS} passwords:");
    uniform("words", &c.0, 2048);
    uniform("digits", &c.1, 1000);
    uniform("special characters", &c.2, 8);
    c
}

#[test]
fn every_choice_is_reachable_and_even() {
    let rust = check("Rust", &RustRef);
    let Some(b) = BloodSeam::load_or_skip() else { return };
    let blood = check("Blood", &b);
    assert_eq!(b.lib.traps(), 0);
    assert!(rust == blood, "the same bytes gave other choices");
}
