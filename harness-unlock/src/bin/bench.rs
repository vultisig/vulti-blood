//! Median time of each step, Blood against Rust, called through the same
//! byte-level wrappers (so both read and write JSON too). SETS different keys
//! and random streams, a new one each call, the same for both.
use std::time::Instant;
use vun_unlock::*;

const SETS: usize = 20;

struct Set { k: Vec<u8>, e: Vec<u8>, x: Vec<u8>, p: Vec<u8>, q: Vec<u8> }

fn row(name: &str, sets: &[Set], b: &dyn Fn(&Set) -> bool, q: &dyn Fn(&Set) -> bool) {
    let time = |f: &dyn Fn(&Set) -> bool| { let t = Instant::now(); for x in sets { assert!(f(std::hint::black_box(x))) } t.elapsed().as_secs_f64() * 1e6 / SETS as f64 };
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
        let n = if c == 384 { 48 } else { 32 };
        let sets: Vec<Set> = (0..SETS).map(|_| {
            let s = shares(&mut r, c);
            let mut d = r.bytes(n);
            if c == 25519 { d[31] &= 0x0f } else { d[0] &= 0x7f }
            let e = rust::group(c, 8, &rust::group(c, 6, &d, &[]).unwrap(), &[]).unwrap();
            let x = r.bytes(512);
            let p: Vec<Vec<u8>> = s[..2].iter().map(|s| rust::partial(c, s, &e, &x).0.unwrap()).collect();
            Set { q: public(&s[0]), k: s[0].clone(), e, x, p: [&b"["[..], &p.join(&b','), b"]"].concat() }
        }).collect();
        row(&format!("{c} partial_unlock"), &sets, &|x| blood::partial(c, &x.k, &x.e, &x.x).0.is_ok(), &|x| rust::partial(c, &x.k, &x.e, &x.x).0.is_ok());
        row(&format!("{c} combine"), &sets, &|x| blood::combine(c, &x.q, &x.e, &x.p).is_ok(), &|x| rust::combine(c, &x.q, &x.e, &x.p).is_ok());
        let one: Vec<Set> = sets.into_iter().map(|x| { let v: Vec<serde_json::Value> = serde_json::from_slice(&x.p).unwrap(); Set { p: serde_json::to_vec(&v[0]).unwrap(), ..x } }).collect();
        row(&format!("{c} partial read, written"), &one, &|x| blood::json(c, &x.p).is_ok(), &|x| rust::json(c, &x.p).is_ok());
    }
}
