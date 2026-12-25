//! The Blood library against the reference on fresh random cases, bit for
//! bit: `VB_DIFF_CASES` of them (default 300: the cases are large) from
//! seed `VB_DIFF_SEED` (default 1).

use std::collections::BTreeMap;
use vb_kit::{f32s_of, float_diff, with_nans_of, Frame, Tally};
use vb_picture_gallery::api::{Blood, Case, Direct, Seam};
use vb_picture_gallery::gen;
use vb_picture_gallery::picture::hidden::{gallery, image::Gray};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect(name))
}

/// The scene or function a case is about, for the tally.
fn label(c: &Case) -> String {
    match c.name() {
        "gallery" => format!("gallery {:02}", c.nums[0] % 12),
        "render" if c.nums[0] < 12 => format!("render {:02}", c.nums[0]),
        "print_photo" if c.nums[0] < 2 => format!("print_photo {}", ["inkjet", "laser"][c.nums[0] as usize]),
        "suite" => format!("suite {}", c.nums[0]),
        op => op.to_string(),
    }
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 300), env("VB_DIFF_SEED", 1));
    let (mut t, mut results, mut nans) = (Tally::new(), 0, 0);
    // Per operation, for the images that differ: values that differ, and
    // by how much at most.
    let mut far: BTreeMap<String, (usize, u32, f32)> = BTreeMap::new();
    for (i, case) in gen::random_cases(seed, n as usize).iter().enumerate() {
        let (want, got) = (Direct.run(case), blood.run(case));
        results += want.bytes().is_some() as usize;
        let op = label(case);
        let (like, n) = with_nans_of(want.bytes(), got.bytes());
        nans += n;
        t.case(&op, i, want.bytes(), like.as_deref(), blood.lib.take_trap().as_ref());
        if want != got {
            if let (Some(a), Some(b)) = (want.bytes().and_then(f32s_of), got.bytes().and_then(f32s_of)) {
                let d = float_diff(&a, &b);
                let e = far.entry(op).or_default();
                *e = (e.0 + d.differing, e.1.max(d.max_ulp), e.2.max(d.max_abs));
            }
        }
    }
    println!(
        "Blood against the reference, {n} random cases, seed {seed} ({results} with a result), \
         {nans} NaNs of other bits passed over:\n{}{far:?}",
        t.report()
    );
    t.assert_clean();
}

/// Whole pictures, and the whole suite of damages on one. With `VB_LARGE=1`
/// (minutes) every gallery picture at 1024 x 768 and at the app's own size,
/// 2048 x 1536, and the suite at that size; without it the first of each
/// scene, smaller.
#[test]
fn the_apps_sizes_agree() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let large = env("VB_LARGE", 0) == 1;
    let (n, sizes): (u64, &[(u64, u64)]) = if large { (48, &[(1024, 768), (2048, 1536)]) } else { (12, &[(512, 384)]) };
    let mut t = Tally::new();
    for (w, h) in sizes {
        for i in 0..n {
            let c = Case::new("gallery", vec![], vec![i, *w, *h]);
            let (want, got) = (Direct.run(&c), blood.run(&c));
            assert!(want.bytes().is_some());
            t.case(&format!("gallery {w}x{h}"), i as usize, want.bytes(), got.bytes(), blood.lib.take_trap().as_ref());
        }
    }
    let (w, h) = *sizes.last().unwrap();
    let (w, h) = (w as usize, h as usize);
    let pic = Gray::from_rgba(&gallery::gallery(1, w, h), w, h);
    let mut img = Frame::new();
    img.u32(w as u32).u32(h as u32);
    for v in &pic.px {
        img.f32(*v);
    }
    for i in 0..8 {
        let c = Case::new("suite", vec![img.as_slice().to_vec()], vec![i]);
        let (want, got) = (Direct.run(&c), blood.run(&c));
        assert!(want.bytes().is_some());
        t.case(&format!("suite {w}x{h}"), i as usize, want.bytes(), got.bytes(), blood.lib.take_trap().as_ref());
    }
    println!("whole pictures:\n{}", t.report());
    t.assert_clean();
}
