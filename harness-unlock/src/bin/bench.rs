//! Median time of each step, Blood against Rust, called through the same
//! byte-level wrappers (so both read and write JSON too).
use std::time::Instant;
use vun_unlock::*;

fn row(name: &str, b: &dyn Fn() -> bool, q: &dyn Fn() -> bool) {
    let time = |f: &dyn Fn() -> bool| { let t = Instant::now(); for _ in 0..20 { assert!(f()) } t.elapsed().as_secs_f64() * 5e4 };
    let (mut x, mut y): (Vec<f64>, Vec<f64>) = (0..31).map(|_| (time(b), time(q))).unzip();
    x.sort_by(f64::total_cmp);
    y.sort_by(f64::total_cmp);
    println!("{name:<26} {:>10.1} {:>10.1} {:>7.2}", x[15], y[15], x[15] / y[15]);
}

fn shares(r: &mut Rng, c: i64) -> Vec<Vec<u8>> {
    let one = if c == 384 { 49 } else { 33 };
    let d: Vec<Vec<u8>> = (1..=3).map(|m| rust::dkg_deal(c, m, 2, b"x", &r.bytes(512), &[1, 2, 3]).0.unwrap()).collect();
    let j = [&b"["[..], &d.iter().map(|d| d[3 * one..].to_vec()).collect::<Vec<_>>().join(&b','), b"]"].concat();
    (0..3).map(|k| {
        let mine: Vec<u8> = d.iter().zip(1u8..).flat_map(|(d, i)| [&[i][..], &d[k * one + 1..(k + 1) * one]].concat()).collect();
        rust::dkg_finalize(c, k as u8 + 1, 2, None, &[1, 2, 3], b"x", &j, &mine).unwrap()
    }).collect()
}
fn public(s: &[u8]) -> Vec<u8> { let v: serde_json::Value = serde_json::from_slice(s).unwrap(); serde_json::to_vec(&v["public"]).unwrap() }

fn main() {
    println!("{:<26} {:>10} {:>10} {:>7}", "step", "Blood us", "Rust us", "ratio");
    let mut r = Rng::new(9);
    for c in [384i64, 256, 25519] {
        let s = shares(&mut r, c);
        let e = rust::group(c, 8, &rust::group(c, 6, &[1; 48][..if c == 384 { 48 } else { 32 }], &[]).unwrap(), &[]).unwrap();
        let x = r.bytes(512);
        let p: Vec<Vec<u8>> = s[..2].iter().map(|s| rust::partial(c, s, &e, &x).0.unwrap()).collect();
        let (p, q) = ([&b"["[..], &p.join(&b','), b"]"].concat(), public(&s[0]));
        row(&format!("{c} partial_unlock"), &|| blood::partial(c, &s[0], &e, &x).0.is_ok(), &|| rust::partial(c, &s[0], &e, &x).0.is_ok());
        row(&format!("{c} combine"), &|| blood::combine(c, &q, &e, &p).is_ok(), &|| rust::combine(c, &q, &e, &p).is_ok());
    }
}
