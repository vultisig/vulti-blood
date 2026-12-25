//! Median time of each step, Blood against Rust, called through the same
//! byte-level wrappers (so both read and write JSON too). Two of three.
//! SETS different keys and random streams, a new one each call, the same
//! ones for both sides; the sides take turns, batch by batch.
use std::hint::black_box;
use std::time::Instant;
use vsh_shares::*;

const SETS: usize = 20;
const BATCHES: usize = 31;
const M: [u8; 3] = [1, 2, 3];

struct Set { s: Vec<u8>, j: Vec<u8>, mine: Vec<u8>, k: Vec<u8>, public: Vec<u8>, j2: Vec<u8>, mine2: Vec<u8> }

fn set(c: i64, r: &mut Rng) -> Set {
    let one = 1 + if c == 384 { 48 } else { 32 };
    let join = |d: &[Vec<u8>]| [&b"["[..], &d.iter().map(|d| d[3 * one..].to_vec()).collect::<Vec<_>>().join(&b','), b"]"].concat();
    let take = |d: &[Vec<u8>], at: usize| -> Vec<u8> { d.iter().zip(M).flat_map(|(d, i)| [&[i][..], &d[at * one + 1..(at + 1) * one]].concat()).collect() };
    let d: Vec<Vec<u8>> = M.iter().map(|i| rust::dkg_deal(c, *i, 2, b"x", &r.bytes(64 * 8), &M).0.unwrap()).collect();
    let j = join(&d);
    let k: Vec<Vec<u8>> = (0..2).map(|at| rust::dkg_finalize(c, M[at], 2, None, &M, b"x", &j, &take(&d, at)).unwrap()).collect();
    let d2: Vec<Vec<u8>> = k.iter().map(|k| rust::reshare_deal(c, k, &[1, 2], 2, &r.bytes(64 * 8), &M).0.unwrap()).collect();
    let v: serde_json::Value = serde_json::from_slice(&k[0]).unwrap();
    Set { s: r.bytes(64 * 8), mine: take(&d, 0), j, public: serde_json::to_vec(&v["public"]).unwrap(), j2: join(&d2), mine2: take(&d2, 0), k: k[0].clone() }
}

fn main() {
    println!("{:<30} {:>10} {:>10} {:>7}", "step", "Blood us", "Rust us", "ratio");
    for c in [384i64, 256, 25519] {
        let mut r = Rng::new(9 + c as u64);
        let sets: Vec<Set> = (0..SETS).map(|_| set(c, &mut r)).collect();
        macro_rules! step {
            ($name:literal, |$x:ident, $side:ident| $e:expr) => {{
                let blood = || { for x in &sets { let $x = black_box(x); use blood as $side; black_box(&$e.unwrap()); } };
                let core = || { for x in &sets { let $x = black_box(x); use rust as $side; black_box(&$e.unwrap()); } };
                let time = |f: &dyn Fn()| { let t = Instant::now(); f(); t.elapsed().as_secs_f64() * 1e6 / SETS as f64 };
                time(&blood); time(&core);
                let (mut x, mut y): (Vec<f64>, Vec<f64>) = (0..BATCHES).map(|_| (time(&blood), time(&core))).unzip();
                x.sort_by(f64::total_cmp);
                y.sort_by(f64::total_cmp);
                let (x, y) = (x[BATCHES / 2], y[BATCHES / 2]);
                println!("{:<30} {x:>10.1} {y:>10.1} {:>7.2}", format!("{c} {}", $name), x / y);
            }};
        }
        step!("dkg_deal", |x, side| side::dkg_deal(c, 1, 2, b"x", &x.s, &M).0);
        step!("dkg_finalize", |x, side| side::dkg_finalize(c, 1, 2, None, &M, b"x", &x.j, &x.mine));
        step!("reshare_deal", |x, side| side::reshare_deal(c, &x.k, &[1, 2], 2, &x.s, &M).0);
        step!("reshare_finalize", |x, side| side::reshare_finalize(c, 1, &x.public, &[1, 2], 2, &M, &x.j2, &x.mine2));
        step!("verification_share_at", |x, side| side::share_at(c, 1, &x.public, 7));
        step!("Dealings read, written", |x, side| side::json(c, 1, &x.j));
        step!("PublicShares read, written", |x, side| side::json(c, 2, &x.public));
        step!("KeyShare read, written", |x, side| side::json(c, 3, &x.k));
        step!("random_scalar", |x, side| side::random_scalar(c, &x.s).0);
    }
}
