//! The arithmetic under the pictures. Rust calls the C library for it. The
//! gallery's functions are f64 ones rounded to f32; before, they were the
//! f32 ones, and for a sine and a cosine of one angle an optimised build on
//! Apple's systems made one call, `__sincosf_stret`, another function in the
//! last place. The first test is that fault, and that the f64 pair rounds to
//! the same as the two f64 calls.

use vb_kit::Tally;
use vb_picture_gallery::api::{Blood, Case, Direct, Seam};
use vb_picture_gallery::gen;

#[cfg(target_os = "macos")]
mod stret {
    use std::hint::black_box;

    #[repr(C)]
    #[derive(Clone, Copy)]
    struct F(f32, f32);
    #[repr(C)]
    #[derive(Clone, Copy)]
    struct D(f64, f64);
    extern "C" {
        fn __sincosf_stret(x: f32) -> F;
        fn __sincos_stret(x: f64) -> D;
        fn sinf(x: f32) -> f32;
        fn cosf(x: f32) -> f32;
        fn sin(x: f64) -> f64;
        fn cos(x: f64) -> f64;
    }

    /// Over the bit patterns from `lo` by `step`: how many, how many whose
    /// f32 sine or cosine differs, how many whose f64 ones do, and how many
    /// whose f64 ones differ once rounded to f32.
    fn sweep(lo: u64, step: u64) -> [u64; 4] {
        let same32 = |a: f32, b: f32| a.to_bits() == b.to_bits() || a.is_nan() && b.is_nan();
        let same64 = |a: f64, b: f64| a.to_bits() == b.to_bits() || a.is_nan() && b.is_nan();
        let mut n = [0; 4];
        let mut i = lo;
        while i < 1 << 32 {
            let x = black_box(f32::from_bits(i as u32));
            // Degrees as print_photo makes radians of them.
            let r = black_box((x as f64).to_radians());
            let (f, d) = unsafe { (__sincosf_stret(x), __sincos_stret(r)) };
            let (s, c) = unsafe { (sinf(x), cosf(x)) };
            let (ds, dc) = unsafe { (sin(r), cos(r)) };
            n[0] += 1;
            n[1] += !(same32(f.0, s) && same32(f.1, c)) as u64;
            n[2] += !(same64(d.0, ds) && same64(d.1, dc)) as u64;
            let (g, y) = unsafe { (__sincos_stret(x as f64), x as f64) };
            let (gs, gc) = unsafe { (sin(y), cos(y)) };
            n[3] += !(same32(g.0 as f32, gs as f32) && same32(g.1 as f32, gc as f32)) as u64;
            i += step;
        }
        n
    }

    /// Every 1009th f32; all of them with `VB_ALL_FLOATS=1` (minutes).
    #[test]
    fn one_call_for_both_is_another_function_for_f32() {
        let all = std::env::var("VB_ALL_FLOATS").as_deref() == Ok("1");
        let (threads, each) = if all { (8, 1) } else { (1, 1009) };
        let n = std::thread::scope(|s| {
            let t: Vec<_> = (0..threads).map(|k| s.spawn(move || sweep(k * each, threads * each))).collect();
            t.into_iter().map(|t| t.join().unwrap()).fold([0; 4], |a, b| [0, 1, 2, 3].map(|i| a[i] + b[i]))
        });
        println!(
            "{} values of x: __sincosf_stret(x) differs at {}, __sincos_stret(x degrees) at {}, \
             __sincos_stret(x) rounded to f32 at {}",
            n[0], n[1], n[2], n[3]
        );
        assert!(n[1] > 0, "then there was no fault");
        assert_eq!(n[3], 0, "then a build could still change a picture");
    }
}

/// `VB_MATH_CASES` lists (default 40) of 4,096 pairs for each function.
#[test]
fn blood_agrees_on_every_function() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let n: u64 = std::env::var("VB_MATH_CASES").map_or(40, |s| s.parse().unwrap());
    let r = &mut vb_kit::Rng::new(77);
    let mut t = Tally::new();
    for which in 0..gen::MATH.len() as u64 {
        for i in 0..n {
            let (xs, ys) = gen::math_lists(r, which, 4096, i);
            let c = Case::new("math", vec![xs, ys], vec![which]);
            let (want, got) = (Direct.run(&c), blood.run(&c));
            assert!(want.bytes().is_some());
            t.case(gen::MATH[which as usize], i as usize, want.bytes(), got.bytes(), blood.lib.take_trap().as_ref());
        }
    }
    println!("4,096 pairs a case:\n{}", t.report());
    t.assert_clean();
}
