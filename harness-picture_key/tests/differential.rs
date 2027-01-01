//! The Blood library against the reference on fresh random cases, bit for
//! bit at every stage: `VB_DIFF_CASES` rounds (default 40; each is a
//! picture marked, damaged and read, with the stages of its reading, and
//! 12 sets of the small pieces) from seed `VB_DIFF_SEED` (default 1).

use vb_kit::Rng;
use vb_picture_key::api::{Blood, Case, Direct, Seam};
use vb_picture_key::compare::{either_zero, Tally};
use vb_picture_key::gen::{self, Kind};
use vb_picture_key::picture::hidden::{self, image::Gray, BOOST, DEFAULT};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect(name))
}

fn check(blood: &Blood, t: &mut Tally, name: &str, c: &Case) {
    let want = Direct.run(c);
    t.case(c.name(), name, want.bytes(), &either_zero(c, &want, blood.run(c)), blood.lib.take_trap());
}

#[test]
fn blood_agrees_with_the_reference_on_random_pictures() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 40), env("VB_DIFF_SEED", 1));
    let mut t = Tally::default();
    for i in 0..n {
        let r = &mut Rng::new(seed.wrapping_mul(1_000_003).wrapping_add(i));
        for (name, c) in gen::random_picture(r) {
            check(&blood, &mut t, &format!("{i}: {name}"), &c);
        }
        for _ in 0..12 {
            for c in gen::pieces(r) {
                check(&blood, &mut t, &i.to_string(), &c);
            }
        }
    }
    println!("{n} random pictures, seed {seed}:\n{}", t.report());
    t.assert_clean();
}

/// The whole of hiding, `VB_HIDE_CASES` times (default 3).
#[test]
fn hiding_agrees() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut t = Tally::default();
    let r = &mut Rng::new(env("VB_DIFF_SEED", 1) + 500);
    for i in 0..env("VB_HIDE_CASES", 3) {
        let kind = if r.chance(1, 3) { Kind::Photo } else { Kind::Gallery(r.below(48) as usize) };
        let (w, h) = (r.range(200, 900) as usize, r.range(200, 900) as usize);
        let c = gen::hide_case(kind, w, h, i);
        check(&blood, &mut t, &format!("{kind:?} {w}x{h}"), &c);
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// The lattices of pictures as large as the app's, which are looked for twice:
/// in the whole, shrunk, and in the middle as it is. The second search works
/// where the first one did.
#[test]
fn lattices_agree_on_large_pictures() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut t = Tally::default();
    for (i, (w, h)) in [(2048, 1536), (1536, 2048), (2048, 700), (1100, 1100)].into_iter().enumerate() {
        let px = gen::picture(Kind::Photo, w, h, i as u64);
        let marked = hidden::embed(&px, w, h, &gen::key(i as u64), &DEFAULT, &BOOST[4]);
        let g = Gray::from_rgba(&marked, w, h);
        check(&blood, &mut t, &format!("{w}x{h}"), &Case::new("lattices", vec![gen::image(&g)], vec![32]));
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// Each arithmetic function the port calls, on `VB_MATH_CASES` random
/// arguments (default 300,000) after the edges.
#[test]
fn arithmetic_agrees() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut t = Tally::default();
    for (name, c) in gen::math_cases(&mut Rng::new(77), env("VB_MATH_CASES", 300_000) as usize) {
        check(&blood, &mut t, &name, &c);
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// round, floor, ceil, sqrt and the conversions on every one of the 2^32
/// f32. Minutes: run with `--release -- --ignored`.
#[test]
#[ignore]
fn arithmetic_agrees_on_every_f32() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut t = Tally::default();
    let step = 1u64 << 20;
    for at in (0..1u64 << 32).step_by(step as usize) {
        let xs: Vec<u8> = (at..at + step).flat_map(|x| x.to_le_bytes()).collect();
        for f in 0..7 {
            check(&blood, &mut t, &format!("f {f} from {at:#x}"), &Case::new("math", vec![xs.clone()], vec![f]));
        }
    }
    println!("all f32:\n{}", t.report());
    t.assert_clean();
}

/// The Rust's optimiser makes one `__sincos_stret` of the `cos` and the
/// `sin` of an angle (fft.rs, `Plan::new`), where Blood calls the two. As
/// f64 they differ in the last place for some angles; rounded to f32, as
/// the plan keeps them, they are the same for every plan up to 2^20 points
/// (a read's largest is 2^12).
#[cfg(target_os = "macos")]
#[test]
fn sincos_makes_the_same_plans_as_cos_and_sin() {
    #[repr(C)]
    struct Two(f64, f64);
    extern "C" {
        fn __sincos_stret(x: f64) -> Two;
        fn cos(x: f64) -> f64;
        fn sin(x: f64) -> f64;
    }
    let (mut n, mut wide, mut kept) = (0, 0, 0);
    for k in 1..=20 {
        let len = 1u64 << k;
        for i in 0..len / 2 {
            let a = std::hint::black_box(-2.0 * std::f64::consts::PI * i as f64 / len as f64);
            let Two(s, c) = unsafe { __sincos_stret(a) };
            let (s2, c2) = unsafe { (sin(a), cos(a)) };
            n += 1;
            wide += ((s.to_bits(), c.to_bits()) != (s2.to_bits(), c2.to_bits())) as u32;
            kept += (((s as f32).to_bits(), (c as f32).to_bits()) != ((s2 as f32).to_bits(), (c2 as f32).to_bits())) as u32;
        }
    }
    println!("{n} angles: {wide} differ as f64, {kept} as f32");
    assert_eq!(kept, 0);
}
