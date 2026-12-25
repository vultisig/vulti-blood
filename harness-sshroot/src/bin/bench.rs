//! Speed of blood/sshroot against vulti-core, one thread:
//!     harness-sshroot/build-blood.sh bench
//!     cd harness-sshroot
//!     VR_BLOOD_LIB_DIR=$PWD/../target/m-sshroot/blood-bench \
//!         cargo run --offline --release --bin bench --features bench [part of a name]...
//!
//! It has a library of its own: with bench/seam_bench.blood in the package,
//! functions have a second caller, are inlined elsewhere, and other copies of
//! secrets stay on the stack than in the one the tests use.
//!
//! What an operation works on is made before the clock starts, on both sides
//! (bench/seam_bench.blood), so a row is the operation's own time. Each row:
//! batches of a few milliseconds, one of Blood then one of Rust, 25 times;
//! the fastest batch and the median of each.
use std::collections::BTreeMap;
use std::hint::black_box;
use std::time::Instant;
use vr_sshroot::cases::*;
use vr_sshroot::run::Rng;
use vr_sshroot::*;
use vulti_core::frost;
use vulti_core::ssh::{self, Signable};

extern "C" {
    fn vr_bench(
        op: u32, reps: u64, s: *const u8, sl: usize, k: *const u8, kl: usize, d: *const u8, dl: usize, key: *const u8, keyl: usize,
        r: *const u8, rl: usize, c: *const u8, cl: usize, z: *const u8, zl: usize, o: *const u8, ol: usize,
    ) -> i64;
}

thread_local! {
    static CLOCK: std::cell::Cell<(Option<std::time::Instant>, f64)> = const { std::cell::Cell::new((None, 0.0)) };
}

#[no_mangle]
extern "C" fn vr_host_tick(start: i32) -> i32 {
    CLOCK.with(|c| {
        let now = std::time::Instant::now();
        c.set(match c.get().0 {
            _ if start == 1 => (Some(now), 0.0),
            Some(from) => (None, (now - from).as_secs_f64()),
            None => (None, f64::NAN),
        });
    });
    0
}

/// One operation `reps` times inside Blood (bench/seam_bench.blood): seconds.
#[allow(clippy::too_many_arguments)]
fn timed(
    op: u32, reps: u64, share: Option<&Share>, key_id: &[u8], data: &[u8], key: &[u8], random: &[u8; 64], commitments: &[Part],
    shares: &[Part], other: &[u8],
) -> f64 {
    let (s, c, z) = (share.map(blood::pack_share).unwrap_or_default(), blood::pack_parts(commitments), blood::pack_parts(shares));
    let r = unsafe {
        vr_bench(
            op, reps, s.as_ptr(), s.len(), key_id.as_ptr(), key_id.len(), data.as_ptr(), data.len(), key.as_ptr(), key.len(),
            random.as_ptr(), 64, c.as_ptr(), c.len(), z.as_ptr(), z.len(), other.as_ptr(), other.len(),
        )
    };
    assert_eq!(blood::code(r), 1, "operation {op}");
    CLOCK.with(|c| c.get().1)
}

struct Bench {
    only: Vec<String>,
    worst: f64,
}

impl Bench {
    fn row(&mut self, name: &str, mut blood: impl FnMut(u64) -> f64, mut rust: impl FnMut()) {
        if !self.only.is_empty() && !self.only.iter().any(|o| name.contains(o.as_str())) {
            return;
        }
        let mut rust = |reps: u64| {
            let t = Instant::now();
            for _ in 0..reps {
                rust();
            }
            t.elapsed().as_secs_f64()
        };
        let reps = |one: &mut dyn FnMut(u64) -> f64| {
            one(1);
            let mut n = 1;
            while one(n) < 0.002 && n < 1 << 24 {
                n *= 2;
            }
            n
        };
        let (nb, nr) = (reps(&mut blood), reps(&mut rust));
        let (mut b, mut r): (Vec<f64>, Vec<f64>) =
            (0..25).map(|_| (blood(nb) * 1e6 / nb as f64, rust(nr) * 1e6 / nr as f64)).unzip();
        b.sort_by(f64::total_cmp);
        r.sort_by(f64::total_cmp);
        let ratio = b[0] / r[0];
        self.worst = self.worst.max(ratio);
        println!("| {name} | {:.3} | {:.3} | {ratio:.2} | {:.3} | {:.3} | {:.2} |", b[0], r[0], b[12], r[12], b[12] / r[12]);
    }
}

fn main() {
    let mut bench = Bench { only: std::env::args().skip(1).collect(), worst: 0.0 };
    let mut rng = Rng::new(7);
    let root = deal(&mut rng, 2, &[1, 2, 3]);
    let (a, b) = (root.share(1), root.share(2));
    let key_id = rng.bytes(16);
    let k = &key_id[..];
    let public = rust::public_key(&root.public, k).unwrap();
    let raw: [u8; 32] = public.try_into().unwrap();
    let blob = rust::ed25519_blob(&raw).unwrap();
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
    let sign = |op: u32, reps: u64, s: &Share, random: &[u8; 64]| timed(op, reps, Some(s), k, &data, &blob, random, &c, &z, &ca);
    let plain = |op: u32, reps: u64, a: &[u8], b: &[u8]| timed(op, reps, None, &[], a, b, &[0; 64], &[], &[], &[]);
    let m = Signable::parse(&data, &blob).unwrap();
    println!("| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |\n|---|---|---|---|---|---|---|");
    bench.row("public_key", |n| sign(20, n, &a, &ra), || {
        black_box(frost::public_key(&p, k).unwrap());
    });
    bench.row("commit", |n| sign(21, n, &a, &ra), || drop(black_box(stream::with(&ra, || frost::commit(&sa, k).map(|c| c.1)))));
    bench.row("commit and sign_share", |n| sign(22, n, &a, &ra), || {
        let n = stream::with(&ra, || frost::commit(&sa, k)).0.unwrap().0;
        drop(black_box(frost::sign_share(&sa, k, &m, &cm, n).unwrap()));
    });
    bench.row("cosign", |n| sign(23, n, &b, &rb), || drop(black_box(stream::with(&rb, || frost::cosign(&sb, k, &m, 1, &ca).unwrap().share))));
    bench.row("aggregate", |n| sign(24, n, &a, &ra), || {
        black_box(frost::aggregate(&p, k, &m, &cm, &zm).unwrap());
    });
    bench.row("Signable::parse, a host-bound sign-in", |n| plain(1, n, &data, &blob), || drop(black_box(Signable::parse(&data, &blob).unwrap())));
    bench.row("authorized_key", |n| plain(2, n, &blob, b"me@laptop"), || drop(black_box(ssh::authorized_key(&blob, "me@laptop").unwrap())));
    let line = ssh::authorized_key(&blob, "me@laptop").unwrap();
    bench.row("authorized_key_blob", |n| plain(3, n, line.as_bytes(), b""), || drop(black_box(ssh::authorized_key_blob(&line).unwrap())));
    bench.row("fingerprint", |n| plain(4, n, &blob, b""), || drop(black_box(ssh::fingerprint(&blob))));
    let ec = p256_point(&mut rng);
    bench.row("ecdsa_p256_blob (checks the point)", |n| plain(5, n, &ec, b""), || drop(black_box(ssh::ecdsa_p256_blob(&ec).unwrap())));
    let der = [&[0x30, 0x44, 2, 0x20][..], &[7; 32], &[2, 0x20], &[9; 32]].concat();
    bench.row("ecdsa_p256_signature", |n| plain(6, n, &der, b""), || drop(black_box(ssh::ecdsa_p256_signature(&der).unwrap())));
    bench.row("ed25519_blob", |n| plain(10, n, &raw, b""), || drop(black_box(ssh::ed25519_blob(black_box(&raw)))));
    let body = {
        let mut v = vec![13u8];
        for s in [&blob, &data] {
            v.extend((s.len() as u32).to_be_bytes());
            v.extend_from_slice(s);
        }
        v.extend([0; 4]);
        v
    };
    bench.row("agent_request", |n| plain(7, n, &body, b""), || drop(black_box(ssh::agent_request(black_box(&body)))));
    let keys = vec![(blob.clone(), "me@laptop".to_string()); 10];
    bench.row("agent_identities, 10 keys", |n| plain(8, n, &blob, b"me@laptop"), || drop(black_box(ssh::agent_identities(&keys))));
    bench.row("agent_signature", |n| plain(9, n, &blob, b""), || drop(black_box(ssh::agent_signature(black_box(&blob)))));
    println!("\nThe slowest against Rust: {:.2}", bench.worst);
}
