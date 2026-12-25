//! Median time of each step, Blood against Rust, called through the same
//! byte-level wrappers (so both read and write JSON too). SETS different keys
//! and random streams, a new one each call, the same for both.
use std::time::Instant;
use vco_cosign::*;

const SETS: usize = 20;

fn row(name: &str, sets: &[Set], b: &dyn Fn(&Set) -> bool, q: &dyn Fn(&Set) -> bool) {
    let time = |f: &dyn Fn(&Set) -> bool| { let t = Instant::now(); for x in sets { assert!(f(std::hint::black_box(x))) } t.elapsed().as_secs_f64() * 1e6 / SETS as f64 };
    let (mut x, mut y): (Vec<f64>, Vec<f64>) = (0..31).map(|_| (time(b), time(q))).unzip();
    x.sort_by(f64::total_cmp);
    y.sort_by(f64::total_cmp);
    println!("{name:<26} {:>10.1} {:>10.1} {:>7.2}", x[15], y[15], x[15] / y[15]);
}

struct Set { s: Vec<u8>, q: Vec<u8>, with: Vec<u8>, seed: [u8; 32], x: Vec<u8>, part: Vec<u8>, all: Vec<u8>, key: Vec<u8>, ctx: u64, blob: Vec<u8>, proof: Vec<u8> }

fn set(r: &mut Rng) -> Set {
    let below = |r: &mut Rng| { let mut v = r.bytes(32); v[0] &= 0x7f; v };
    let s: Vec<Vec<u8>> = shares(r, 384).iter().map(|s| {
        let mut v: serde_json::Value = serde_json::from_slice(s).unwrap();
        v["pq"] = serde_json::from_slice(&rust::group(256, 10, &below(r), &[]).unwrap()).unwrap();
        serde_json::to_vec(&v).unwrap()
    }).collect();
    let (q, seed, mut x) = (public(&s[0]), r.bytes(32).try_into().unwrap(), r.bytes(512));
    x[0] &= 0x7f;
    let parts: Vec<Vec<u8>> = s[..2].iter().map(|s| rust::enroll_part(s, &[1, 2], 6, &seed).unwrap()).collect();
    let device = below(r);
    let key = rust::group(256, 6, &device, &[]).unwrap();
    Set {
        all: [&b"["[..], &parts.join(&b','), b"]"].concat(), ctx: host::add(host::Key::Software(device.try_into().unwrap())),
        blob: rust::seal_part(&parts[0], &key, &x).0.unwrap(), proof: rust::prove_holds(&s[0], b"c", &x).0.unwrap(),
        with: rust::with_cosigner(&q, 6).unwrap(), s: s[0].clone(), part: parts[0].clone(), q, seed, x, key,
    }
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
    let sets: Vec<Set> = (0..SETS).map(|_| set(&mut r)).collect();
    macro_rules! step {
        ($name:literal, |$x:ident, $side:ident| $e:expr) => {
            row($name, &sets, &|$x: &Set| { use blood as $side; $e }, &|$x: &Set| { use rust as $side; $e })
        };
    }
    step!("enroll_part", |x, side| side::enroll_part(&x.s, &[1, 2], 6, &x.seed).is_ok());
    step!("enroll_finish", |x, side| side::enroll_finish(6, &x.q, &x.all).is_ok());
    step!("with_cosigner", |x, side| side::with_cosigner(&x.q, 6).is_ok());
    step!("without_cosigner", |x, side| side::without_cosigner(&x.with, 6).is_ok());
    step!("next_id", |x, side| side::next_id(&x.with) == 7);
    step!("seal_part", |x, side| side::seal_part(&x.part, &x.key, &x.x).0.is_ok());
    step!("open_part (with the key)", |x, side| side::open_part(x.ctx, &x.key, &x.blob).is_ok());
    step!("prove_holds", |x, side| side::prove_holds(&x.s, b"c", &x.x).0.is_ok());
    step!("verify_holds", |x, side| side::verify_holds(&x.q, &x.proof, b"c") == 1);
}
