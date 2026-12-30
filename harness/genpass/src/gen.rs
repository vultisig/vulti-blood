//! Inputs: the fixed cases of the vectors file, and random ones.

use crate::{Case, Style};
use vb_kit::Rng;

/// Around the first value each draw refuses, and the ends.
const EDGES: [u32; 12] = [
    0, 1, 2047, 2048,
    0xffff_f7ff, 0xffff_f800, // a word: 2^32 - 2048
    0xffff_fed7, 0xffff_fed8, // the digits: 2^32 - 296
    0xffff_fff7, 0xffff_fff8, // the special character: 2^32 - 8
    0xffff_fffe, 0xffff_ffff,
];

pub const YEAR: f64 = 365.25 * 86_400.0;

fn le(xs: &[u32]) -> Vec<u8> {
    xs.iter().flat_map(|x| x.to_le_bytes()).collect()
}

fn style(words: u64, digits: u64, special: u64) -> Style {
    Style { words, digits, special }
}

/// `x` and the floats up to `n` either side of it (`x` positive).
fn around(x: f64, n: u64, out: &mut Vec<Case>) {
    let b = x.to_bits();
    out.extend((b - n..=b + n).map(Case::Duration));
}

/// The cases of vectors/genpass.tsv: the same on every run.
pub fn cases() -> Vec<Case> {
    let mut rng = Rng::new(0x6E9A_55ED);
    let mut v = Vec::new();
    let mut make = |s: Style, random: Vec<u8>| v.push(Case::Generate { style: s, random });

    // Every option combination, also the refused ones, over streams of
    // all zeros, all 0xff (nothing is ever accepted) and random bytes.
    for words in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 255, 256, 258, 1 << 32 | 3, u64::MAX] {
        for digits in [0, 1] {
            for special in [0, 1] {
                let s = style(words, digits, special);
                make(s, vec![0; 64]);
                make(s, vec![0xff; 256]);
                make(s, rng.bytes(64));
            }
        }
    }
    for (d, sp) in [(2, 0), (0, 2), (u64::MAX, 1), (1, 256), (1 << 32, 1 << 32)] {
        make(style(3, d, sp), rng.bytes(64));
    }
    // Every word of the list, five a password, in the list's order.
    for first in (0..2048u32).step_by(5) {
        make(style(5, 0, 0), le(&std::array::from_fn::<u32, 5, _>(|i| (first + i as u32) % 2048)));
    }
    // Every special character; digits with leading zeros and all ends.
    for i in 0..8 {
        make(style(2, 0, 1), le(&[7, 9, i]));
    }
    for d in [0, 1, 9, 10, 99, 100, 101, 999, 1000, 1001, 123_456_789] {
        make(style(2, 1, 0), le(&[7, 9, d]));
    }
    // Each edge value at each draw, enough after it to go on.
    for at in 0..4 {
        for e in EDGES {
            let mut x: Vec<u32> = (0..8).map(|_| rng.next_u64() as u32 >> 1).collect();
            x[at] = e;
            make(style(2, 1, 1), le(&x));
        }
    }
    // Runs of refused draws before each accepted one.
    for run in [1, 2, 5, 40] {
        let x: Vec<u32> = (0..5u32).flat_map(|i| std::iter::repeat_n(u32::MAX, run).chain([i * 777])).collect();
        make(style(3, 1, 1), le(&x));
    }
    // The longest password there is, and the last draw missing.
    let mut x = [7u32; 12];
    x[10] = 999;
    make(style(10, 1, 1), le(&x));
    make(style(10, 1, 1), le(&x[..11]));
    // Every length short of what the default needs, then just enough, one
    // over; and running out in the middle of a refusal.
    let s = rng.bytes(24);
    for n in 0..=24 {
        make(style(3, 1, 1), s[..n].to_vec());
    }
    for n in 16..=24 {
        let mut b = le(&[1, 2, 3, u32::MAX, 5, 6]);
        b.truncate(n);
        make(style(3, 1, 1), b);
    }

    for words in (0..=11).chain([92, 93, 94, 100, 254, 255, 256, u64::MAX]) {
        for digits in 0..=2 {
            for special in 0..=2 {
                let s = style(words, digits, special);
                v.extend([Case::Bits(s), Case::CrackTimes(s), Case::Strength(s)]);
            }
        }
    }

    for x in [0.0, -0.0, -1.0, f64::MIN_POSITIVE, 0.2, f64::MAX, f64::INFINITY, f64::NEG_INFINITY, f64::NAN, -f64::NAN, 1e30] {
        v.push(Case::Duration(x.to_bits()));
    }
    // The units' borders and the halves where they round.
    let units = [(1.0, 60), (60.0, 60), (3600.0, 24), (86_400.0, 31), (YEAR / 12.0, 12)];
    for (unit, n) in units {
        around(unit, 1, &mut v);
        for i in 1..=n {
            around(unit * (i as f64 + 0.5), 1, &mut v);
        }
    }
    // Years: about every power of ten and at two and three figures.
    for e in 0..=12 {
        let p = 10f64.powi(e);
        for m in [1.0, 1.04, 1.05, 1.06, 1.15, 1.25, 2.5, 4.79, 9.4, 9.5, 9.94, 9.95, 9.96, 9.99, 9.995] {
            around(m * p * YEAR, 1, &mut v);
        }
    }
    v
}

/// Fresh cases: seven in ten passwords, a third of those with refused or
/// missing draws; the rest the strength functions.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    (0..n).map(|_| random_case(&mut r)).collect()
}

fn random_case(r: &mut Rng) -> Case {
    let words = if r.chance(9, 10) { r.range(2, 11) } else { r.below(300) };
    let s = style(words, r.below(2), r.below(2));
    match r.below(10) {
        0..=6 => {
            let mut random = Vec::new();
            let plain = r.chance(2, 3);
            for _ in 0..r.range(if plain { 12 } else { 0 }, 24) {
                let x = match r.below(4) {
                    0 if !plain => *r.pick(&EDGES),
                    1 if !plain => u32::MAX - r.below(4096) as u32,
                    _ => r.next_u64() as u32,
                };
                random.extend_from_slice(&x.to_le_bytes());
            }
            if !plain {
                random.truncate(random.len() - r.below(4).min(random.len() as u64) as usize);
            }
            Case::Generate { style: s, random }
        }
        7 => match r.below(3) {
            0 => Case::Bits(s),
            1 => Case::CrackTimes(s),
            _ => Case::Strength(s),
        },
        8 => Case::Duration(r.next_u64()),
        // Log-uniform from 0.1 seconds to 10^13 years.
        _ => {
            let e = -1.0 + 21.5 * (r.next_u64() >> 11) as f64 / (1u64 << 53) as f64;
            Case::Duration(10f64.powf(e).to_bits())
        }
    }
}
