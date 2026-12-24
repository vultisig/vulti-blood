//! Every word, number and special character comes up, about equally
//! often, over 200,000 passwords on each side. A sanity check of the
//! mapping, not of a random source: the bytes are splitmix64's.

use std::collections::HashMap;
use vb_genpass::seam_c::Fns;
use vb_genpass::{BloodSeam, Case, Genpass, RustRef, Style};
use vb_kit::Rng;

const DRAWS: usize = 200_000;

/// Counts of the first word, the digits and the special character.
type Counts = (HashMap<String, usize>, HashMap<String, usize>, HashMap<String, usize>);

/// Counts over `DRAWS` passwords of two words, digits and a special
/// character, each written into the buffer by `make`.
fn draw(mut make: impl FnMut(&mut [u8; 84]) -> usize) -> Counts {
    let mut c = Counts::default();
    for _ in 0..DRAWS {
        let mut buf = [0; 84];
        let n = make(&mut buf);
        let p = std::str::from_utf8(&buf[..n]).unwrap();
        let n = p.len();
        let first = 1 + p[1..].find(|c: char| c.is_ascii_uppercase()).unwrap();
        *c.0.entry(p[..first].to_owned()).or_default() += 1;
        *c.1.entry(p[n - 4..n - 1].to_owned()).or_default() += 1;
        *c.2.entry(p[n - 1..].to_owned()).or_default() += 1;
    }
    c
}

/// Every one of `kinds` seen, and a chi-square no further off than chance
/// takes it for a uniform choice.
fn uniform(what: &str, m: &HashMap<String, usize>, kinds: usize) {
    let want = DRAWS as f64 / kinds as f64;
    let chi: f64 = m.values().map(|n| (*n as f64 - want).powi(2) / want).sum();
    let df = (kinds - 1) as f64;
    let (lo, hi) = (m.values().min().unwrap(), m.values().max().unwrap());
    println!("  {what}: {} of {kinds} seen, {lo}..={hi} times each (expected {want:.1}), chi-square {chi:.1} for {df} degrees", m.len());
    assert_eq!(m.len(), kinds, "{what}");
    // As a normal deviate (Wilson and Hilferty): fresh system bytes on
    // every run must not fail it by chance, and 6.5 is once in 10^10.
    let v = 2.0 / (9.0 * df);
    let z = ((chi / df).cbrt() - (1.0 - v)) / v.sqrt();
    assert!(z.abs() < 6.5, "{what}: chi-square {chi}, {z:.1} deviations");
}

fn check(name: &str, make: impl FnMut(&mut [u8; 84]) -> usize) -> Counts {
    let c = draw(make);
    println!("{name}, {DRAWS} passwords:");
    uniform("words", &c.0, 2048);
    uniform("digits", &c.1, 1000);
    uniform("special characters", &c.2, 8);
    c
}

/// Passwords of a fixed stream.
fn supplied(u: &dyn Genpass) -> impl FnMut(&mut [u8; 84]) -> usize + '_ {
    let mut rng = Rng::new(0x57A7);
    move |buf| {
        let case = Case::Generate { style: Style { words: 2, digits: 1, special: 1 }, random: rng.bytes(64) };
        let out = u.run(&case).expect("64 bytes are enough");
        buf[..out.len() - 4].copy_from_slice(&out[4..]);
        out.len() - 4
    }
}

/// Passwords of the system's own random bytes.
fn system(f: Fns) -> impl FnMut(&mut [u8; 84]) -> usize {
    move |buf| {
        let n = unsafe { (f.system)(2, 1, 1, buf.as_mut_ptr(), buf.len()) };
        assert!(n > 0, "no password: {n}");
        n as usize
    }
}

#[test]
fn every_choice_is_reachable_and_even() {
    let rust = check("Rust", supplied(&RustRef));
    let Some(b) = BloodSeam::load_or_skip() else { return };
    let blood = check("Blood", supplied(&b));
    assert_eq!(b.lib.traps(), 0);
    assert!(rust == blood, "the same bytes gave other choices");
}

#[test]
fn the_systems_random_source_is_even_too() {
    check("Rust, system source", system(Fns::RUST));
    let Some(b) = BloodSeam::load_or_skip() else { return };
    b.lib.enter_thread();
    check("Blood, system source", system(b.fns));
    assert_eq!(b.take_trap(), None);
}
