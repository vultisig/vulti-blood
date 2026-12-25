//! Speed of blood/sshroot against vulti-core, same machine, same calls:
//!     cargo run --offline --release --bin bench
//! Each line is the median of 9 runs of the stated count.
//!
//! Both sides start from the same records (`Share`, `Pub`). Rust reads a
//! share through JSON, which its app does once and not per call, so for the
//! signing operations the Rust side here gets shares made before.
use std::collections::BTreeMap;
use std::time::Instant;
use vr_sshroot::cases::*;
use vr_sshroot::run::Rng;
use vr_sshroot::*;
use vulti_core::frost;
use vulti_core::ssh::Signable;

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

/// Microseconds per call.
fn time(n: u32, f: &mut dyn FnMut()) -> f64 {
    median(
        (0..9)
            .map(|_| {
                let t = Instant::now();
                for _ in 0..n {
                    f();
                }
                t.elapsed().as_secs_f64() * 1e6 / n as f64
            })
            .collect(),
    )
}

fn row(name: &str, n: u32, mut b: impl FnMut(), mut r: impl FnMut()) {
    let (tb, tr) = (time(n, &mut b), time(n, &mut r));
    println!("| {name} | {tb:.2} | {tr:.2} | {:.1}x |", tb / tr);
}

fn main() {
    let mut rng = Rng::new(7);
    let root = deal(&mut rng, 2, &[1, 2, 3]);
    let (a, b) = (root.share(1), root.share(2));
    let key_id = rng.bytes(16);
    let k = &key_id[..];
    let public = rust::public_key(&root.public, k).unwrap();
    let blob = rust::ed25519_blob(&public.try_into().unwrap()).unwrap();
    let data = {
        let mut l = Login::new(b"git", "ssh-ed25519", &blob);
        l.host = Some(blob.clone());
        l.method = HOST_BOUND.to_vec();
        l.bytes()
    };
    let (ra, rb): ([u8; 64], [u8; 64]) = (rng.array(), rng.array());
    let ca = rust::commit(&a, k, &ra).unwrap();
    let cb = rust::commit(&b, k, &rb).unwrap();
    let c = vec![(1u8, ca.clone()), (2u8, cb)];
    let z = vec![
        (1u8, rust::sign_share(&a, k, k, &ra, &data, &blob, &c).unwrap()),
        (2u8, rust::sign_share(&b, k, k, &rb, &data, &blob, &c).unwrap()),
    ];
    let map = |p: &[Part]| p.iter().cloned().collect::<BTreeMap<_, _>>();
    let (cm, zm) = (map(&c), map(&z));
    let (sa, sb, p) = (rust::share(&a).unwrap(), rust::share(&b).unwrap(), rust::public(&root.public).unwrap());
    println!("| operation | Blood µs | Rust µs | Blood / Rust |\n|---|---|---|---|");
    row("public_key", 200, || drop(blood::public_key(&root.public, k)), || drop(frost::public_key(&p, k)));
    row("commit", 200, || drop(blood::commit(&a, k, &ra)), || drop(stream::with(&ra, || frost::commit(&sa, k).map(|c| c.1))));
    row(
        "commit and sign_share",
        60,
        || drop(blood::sign_share(&a, k, k, &ra, &data, &blob, &c)),
        || {
            let m = Signable::parse(&data, &blob).unwrap();
            let n = stream::with(&ra, || frost::commit(&sa, k)).0.unwrap().0;
            drop(frost::sign_share(&sa, k, &m, &cm, n))
        },
    );
    row(
        "cosign",
        60,
        || drop(blood::cosign(&b, k, &data, &blob, 1, &ca, &rb)),
        || {
            let m = Signable::parse(&data, &blob).unwrap();
            drop(stream::with(&rb, || frost::cosign(&sb, k, &m, 1, &ca).map(|c| c.share)))
        },
    );
    row(
        "aggregate",
        60,
        || drop(blood::aggregate(&root.public, k, &data, &blob, &c, &z)),
        || {
            let m = Signable::parse(&data, &blob).unwrap();
            drop(frost::aggregate(&p, k, &m, &cm, &zm))
        },
    );
    row("Signable.parse, a host-bound sign-in", 50000, || drop(blood::signable(&data, &blob)), || drop(rust::signable(&data, &blob)));
    let line = String::from_utf8(rust::authorized_key(&blob, "me@laptop").unwrap()).unwrap();
    row("authorized_key", 50000, || drop(blood::authorized_key(&blob, "me@laptop")), || drop(rust::authorized_key(&blob, "me@laptop")));
    row("authorized_key_blob", 50000, || drop(blood::authorized_key_blob(&line)), || drop(rust::authorized_key_blob(&line)));
    row("fingerprint", 50000, || drop(blood::fingerprint(&blob)), || drop(rust::fingerprint(&blob)));
    let ec = p256_point(&mut rng);
    row("ecdsa_p256_blob (point check)", 5000, || drop(blood::ecdsa_blob(&ec)), || drop(rust::ecdsa_blob(&ec)));
}
