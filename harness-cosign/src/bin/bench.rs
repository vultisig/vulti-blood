//! Median time of each step, Blood against Rust, called through the same
//! byte-level wrappers (so both read and write JSON too).
use std::time::Instant;
use vco_cosign::*;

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
    let s: Vec<Vec<u8>> = shares(&mut r, 384).iter().map(|s| {
        let mut v: serde_json::Value = serde_json::from_slice(s).unwrap();
        v["pq"] = serde_json::from_slice(&rust::group(256, 10, &[3; 32], &[]).unwrap()).unwrap();
        serde_json::to_vec(&v).unwrap()
    }).collect();
    let (q, seed, x) = (public(&s[0]), [5u8; 32], r.bytes(512));
    let parts: Vec<Vec<u8>> = s[..2].iter().map(|s| rust::enroll_part(s, &[1, 2], 6, &seed).unwrap()).collect();
    let all = [&b"["[..], &parts.join(&b','), b"]"].concat();
    let key = rust::group(256, 6, &[7; 32], &[]).unwrap();
    let ctx = host::add(host::Key::Software([7; 32]));
    let blob = rust::seal_part(&parts[0], &key, &x).0.unwrap();
    let proof = rust::prove_holds(&s[0], b"c", &x).0.unwrap();
    row("enroll_part", &|| blood::enroll_part(&s[0], &[1, 2], 6, &seed).is_ok(), &|| rust::enroll_part(&s[0], &[1, 2], 6, &seed).is_ok());
    row("enroll_finish", &|| blood::enroll_finish(6, &q, &all).is_ok(), &|| rust::enroll_finish(6, &q, &all).is_ok());
    row("with_cosigner", &|| blood::with_cosigner(&q, 6).is_ok(), &|| rust::with_cosigner(&q, 6).is_ok());
    row("seal_part", &|| blood::seal_part(&parts[0], &key, &x).0.is_ok(), &|| rust::seal_part(&parts[0], &key, &x).0.is_ok());
    row("open_part (with the key)", &|| blood::open_part(ctx, &key, &blob).is_ok(), &|| rust::open_part(ctx, &key, &blob).is_ok());
    row("prove_holds", &|| blood::prove_holds(&s[0], b"c", &x).0.is_ok(), &|| rust::prove_holds(&s[0], b"c", &x).0.is_ok());
    row("verify_holds", &|| blood::verify_holds(&q, &proof, b"c") == 1, &|| rust::verify_holds(&q, &proof, b"c") == 1);
}
