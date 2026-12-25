//! The Blood library against the reference on fresh random cases, bit for
//! bit: `VB_DIFF_CASES` of them (default 500: the cases are large) from
//! seed `VB_DIFF_SEED` (default 1).

use vb_kit::{with_nans_of, Tally};
use vb_picture::api::{Blood, Direct, Seam};
use vb_picture::compare::Drift;
use vb_picture::gen;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect(name))
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 500), env("VB_DIFF_SEED", 1));
    let (mut t, mut d, mut results, mut nans) = (Tally::new(), Drift::default(), 0, 0);
    for (i, case) in gen::random_cases(seed, n as usize).iter().enumerate() {
        let want = Direct.run(case);
        let got = blood.run(case);
        results += want.bytes().is_some() as usize;
        d.add(case.name(), want.bytes(), got.bytes());
        let (got, n) = with_nans_of(want.bytes(), got.bytes());
        nans += n;
        t.case(case.name(), i, want.bytes(), got.as_deref(), blood.lib.take_trap().as_ref());
    }
    println!(
        "Blood against the reference, {n} random cases, seed {seed} ({results} with a result), \
         {nans} NaNs of other bits passed over:\n{}{}",
        t.report(),
        d.report()
    );
    t.assert_clean();
}

/// Every twiddle factor of every plan the seam allows (lengths 1 to 16384)
/// goes into a one-row and a one-column transform.
#[test]
fn every_plan_length_agrees() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (mut t, mut d) = (Tally::new(), Drift::default());
    let mut r = vb_kit::Rng::new(5);
    for k in 0..=14 {
        for (w, h) in [(1usize << k, 1), (1, 1 << k)] {
            for inverse in [0, 1] {
                let a = gen::carray(&mut r, gen::Kind::Noise, w, h, false);
                let case = vb_picture::api::Case::new("fft2", vec![a], vec![inverse]);
                let (want, got) = (Direct.run(&case), blood.run(&case));
                d.add("fft2", want.bytes(), got.bytes());
                t.case("fft2", k, want.bytes(), got.bytes(), blood.lib.take_trap().as_ref());
            }
        }
    }
    println!("fft2 at every length:\n{}{}", t.report(), d.report());
    t.assert_clean();
}

/// Which NaN comes out when NaNs of other bits go in. Rust does not
/// promise it, so a difference there is printed and allowed; anything else
/// that differs is not. (The other tests' only NaN is the usual one.)
#[test]
fn nans_with_other_bits_stay_nans() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = vb_kit::Rng::new(9);
    let (mut d, mut cases) = (Drift::default(), 0);
    for case in gen::random_cases(9, 4000).iter_mut() {
        let floats = ["blur", "resize", "whiten", "sample", "crop", "fft2", "fft2_part", "xcorr"];
        if !floats.contains(&case.name()) {
            continue;
        }
        let from = if case.name() == "xcorr" { 0 } else { 8 };
        let mut some = false;
        for v in case.slices[0].get_mut(from..).unwrap_or(&mut []).chunks_exact_mut(4) {
            if f32::from_le_bytes([v[0], v[1], v[2], v[3]]).is_nan() {
                let sign = (r.below(2) as u32) << 31;
                let payload = r.below(1 << 22) as u32;
                v.copy_from_slice(&(sign | 0x7FC0_0000 | payload).to_le_bytes());
                some = true;
            }
        }
        if !some {
            continue;
        }
        cases += 1;
        let (want, got) = (Direct.run(case), blood.run(case));
        assert!(blood.lib.take_trap().is_none());
        assert_eq!(want.bytes().map(<[u8]>::len), got.bytes().map(<[u8]>::len));
        d.add(case.name(), want.bytes(), got.bytes());
    }
    println!("{cases} cases with odd NaNs in them:\n{}", d.report());
    assert_eq!(d.other(), 0);
}
