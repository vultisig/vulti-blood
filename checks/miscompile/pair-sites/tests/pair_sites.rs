//! blood/picture_key/read.blood, `solve` (`Homog.fit_once`) and `find_lattice`, through the
//! library's own exports `homog` and `lattices`, against the Rust reference, bit for bit.
//! PAIR_HOMOG, PAIR_IMAGES: how many cases (100,000 and 300). PAIR_SEED: 1.
use vb_kit::Rng;
use vb_picture_key::api::{Blood, Case, Direct, Seam};
use vb_picture_key::compare::{either_zero, Tally};
use vb_picture_key::gen;
use vb_picture_key::picture::hidden::image::Gray;

fn env(name: &str, or: u64) -> u64 { std::env::var(name).map_or(or, |s| s.parse().expect(name)) }

/// How many the answer says it holds: 1 or 0 for `homog`, a count for `lattices`.
fn first(b: Option<&[u8]>) -> u32 { b.map_or(0, |b| u32::from_le_bytes(b[..4].try_into().unwrap())) }

fn check(blood: &Blood, t: &mut Tally, name: &str, c: &Case) -> u32 {
    let want = Direct.run(c);
    t.case(c.name(), name, want.bytes(), &either_zero(c, &want, blood.run(c)), blood.lib.take_trap());
    first(want.bytes())
}

fn f32s(v: &[f32]) -> Vec<u8> { v.iter().flat_map(|x| x.to_bits().to_le_bytes()).collect() }

/// `homog_case` of harness/picture_key/src/gen.rs, which is private there: points of a
/// perspective map, some off it, one time in eight all in a line, one in ten all one point.
fn homog_case(r: &mut Rng) -> Case {
    let n = r.range(1, 60) as usize;
    let line = r.chance(1, 8);
    let c: Vec<f32> = (0..8).map(|_| r.f32_unit() - 0.5).collect();
    let mut pts = Vec::new();
    for _ in 0..n {
        let u = (r.below(400) as f32 - 200.0).round();
        let v = if line { 2.0 * u } else { r.below(400) as f32 - 200.0 };
        let d = 1.0 + (c[6] * u + c[7] * v) / 1000.0;
        let miss = if r.chance(1, 6) { 40.0 * (r.f32_unit() - 0.5) } else { r.f32_unit() };
        let x = (500.0 + (4.0 + c[0]) * u + c[1] * v) / d + miss;
        let y = (400.0 + c[2] * u + (4.0 + c[3]) * v) / d - miss;
        pts.extend([u, v, x, y, 5.5 + 20.0 * r.f32_unit()]);
    }
    if r.chance(1, 10) {
        let p = pts[..5].to_vec();
        pts.chunks_exact_mut(5).for_each(|c| c.copy_from_slice(&p));
    }
    let probes: Vec<f32> = (0..16).map(|_| (r.f32_unit() - 0.5) * 1000.0).collect();
    Case::new("homog", vec![f32s(&pts), f32s(&probes)], vec![(r.f32_unit() * 12.0).to_bits() as u64])
}

#[test]
fn solving_agrees() {
    let blood = Blood::load_or_skip().unwrap();
    let (mut t, mut solved, mut n) = (Tally::default(), 0u64, 0u64);
    let r = &mut Rng::new(env("PAIR_SEED", 1));
    while n < env("PAIR_HOMOG", 100_000) {
        solved += check(&blood, &mut t, &n.to_string(), &homog_case(r)) as u64;
        n += 1;
    }
    println!("{n} homographies, {solved} solved\n{}", t.report());
    assert!(solved > n / 4, "too few solved to say anything");
    t.assert_clean();
}

/// A tile of noise repeated over a slanted lattice, with noise on top: pictures with many peaks,
/// so the loop over pairs of peaks has pairs to go over.
fn tiled(r: &mut Rng) -> (Vec<u8>, u64) {
    let n = *r.pick(&[8u64, 16, 32]);
    let (w, h) = (r.range(200, 420) as usize, r.range(200, 420) as usize);
    let cells = n as usize;
    let tile: Vec<f32> = (0..cells * cells).map(|_| if r.chance(1, 2) { 1.0 } else { -1.0 }).collect();
    let size = 1.5 + 2.5 * r.f32_unit();
    let (sn, cs) = (0.8 * (r.f32_unit() - 0.5)).sin_cos();
    let noise = r.f32_unit();
    let mut g = Gray::new(w, h, 0.0);
    for y in 0..h {
        for x in 0..w {
            let u = ((x as f32 * cs + y as f32 * sn) / size).floor() as i64;
            let v = ((y as f32 * cs - x as f32 * sn) / size).floor() as i64;
            let at = v.rem_euclid(cells as i64) as usize * cells + u.rem_euclid(cells as i64) as usize;
            g.px[y * w + x] = tile[at] + noise * (r.f32_unit() - 0.5);
        }
    }
    (gen::image(&g), n)
}

#[test]
fn lattices_agree() {
    let blood = Blood::load_or_skip().unwrap();
    let (mut t, mut found, mut several) = (Tally::default(), 0u64, 0u64);
    let r = &mut Rng::new(env("PAIR_SEED", 1) + 7);
    let n = env("PAIR_IMAGES", 300);
    for i in 0..n {
        let (img, cells) = tiled(r);
        check(&blood, &mut t, &i.to_string(), &Case::new("autocorr", vec![img.clone()], vec![cells]));
        let k = check(&blood, &mut t, &i.to_string(), &Case::new("lattices", vec![img], vec![cells]));
        found += (k > 0) as u64;
        several += (k > 1) as u64;
    }
    println!("{n} pictures, {found} with a lattice, {several} with more than one\n{}", t.report());
    assert!(several > n / 4, "too few with pairs of peaks to say anything");
    t.assert_clean();
}
