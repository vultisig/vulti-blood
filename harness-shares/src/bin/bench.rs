//! Median time of each step, Blood against Rust, called through the same
//! byte-level wrappers (so both read and write JSON too). Two of three.
use std::time::Instant;
use vsh_shares::*;

fn main() {
    println!("{:<26} {:>10} {:>10} {:>7}", "step", "Blood us", "Rust us", "ratio");
    for c in [384i64, 256, 25519] {
        let mut r = Rng::new(9);
        let one = 1 + if c == 384 { 48 } else { 32 };
        let m = [1u8, 2, 3];
        let s = r.bytes(64 * 8);
        let d: Vec<Vec<u8>> = m.iter().map(|i| rust::dkg_deal(c, *i, 2, b"x", &r.bytes(64 * 8), &m).0.unwrap()).collect();
        let j = [&b"["[..], &d.iter().map(|d| d[3 * one..].to_vec()).collect::<Vec<_>>().join(&b','), b"]"].concat();
        let mine: Vec<u8> = d.iter().zip(m).flat_map(|(d, i)| [&[i][..], &d[1..one]].concat()).collect();
        let k = rust::dkg_finalize(c, 1, 2, None, &m, b"x", &j, &mine).unwrap();
        let steps: [(&str, Box<dyn Fn()>, Box<dyn Fn()>); 4] = [
            ("dkg_deal", Box::new(|| { blood::dkg_deal(c, 1, 2, b"x", &s, &m).0.unwrap(); }), Box::new(|| { rust::dkg_deal(c, 1, 2, b"x", &s, &m).0.unwrap(); })),
            ("dkg_finalize", Box::new(|| { blood::dkg_finalize(c, 1, 2, None, &m, b"x", &j, &mine).unwrap(); }), Box::new(|| { rust::dkg_finalize(c, 1, 2, None, &m, b"x", &j, &mine).unwrap(); })),
            ("reshare_deal", Box::new(|| { blood::reshare_deal(c, &k, &[1, 2], 2, &s, &m).0.unwrap(); }), Box::new(|| { rust::reshare_deal(c, &k, &[1, 2], 2, &s, &m).0.unwrap(); })),
            ("KeyShare read, written", Box::new(|| { blood::json(c, 3, &k).unwrap(); }), Box::new(|| { rust::json(c, 3, &k).unwrap(); })),
        ];
        for (name, b, q) in &steps {
            let time = |f: &dyn Fn()| { let t = Instant::now(); for _ in 0..20 { f() } t.elapsed().as_secs_f64() * 5e4 };
            let (mut x, mut y): (Vec<f64>, Vec<f64>) = (0..31).map(|_| (time(b), time(q))).unzip();
            x.sort_by(f64::total_cmp);
            y.sort_by(f64::total_cmp);
            println!("{:<26} {:>10.1} {:>10.1} {:>7.2}", format!("{c} {name}"), x[15], y[15], x[15] / y[15]);
        }
    }
}
