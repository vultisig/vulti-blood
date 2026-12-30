//! Speed of blood/sshroot against vulti-core, one thread:
//!     harness/sshroot/build-blood.sh bench
//!     cd harness/sshroot
//!     VR_BLOOD_LIB_DIR=$PWD/../../target/m-sshroot/blood-bench \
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
/// Each argument but the share is eight pieces.
fn timed(op: u32, reps: u64, share: &[u8], args: [&[u8]; 7]) -> f64 {
    let [k, d, key, r, c, z, o] = args;
    let r = unsafe {
        vr_bench(
            op, reps, share.as_ptr(), share.len(), k.as_ptr(), k.len(), d.as_ptr(), d.len(), key.as_ptr(), key.len(), r.as_ptr(), r.len(),
            c.as_ptr(), c.len(), z.as_ptr(), z.len(), o.as_ptr(), o.len(),
        )
    };
    assert_eq!(blood::code(r), 1, "operation {op}");
    CLOCK.with(|c| c.get().1)
}

/// Each after its length (4 bytes, big-endian).
fn pieces<T: AsRef<[u8]>>(all: impl IntoIterator<Item = T>) -> Vec<u8> {
    let mut out = vec![];
    for p in all {
        out.extend((p.as_ref().len() as u32).to_be_bytes());
        out.extend(p.as_ref());
    }
    out
}

fn eight<T>(f: impl FnMut(usize) -> T) -> Vec<T> {
    (0..8).map(f).collect()
}

struct Bench {
    only: Vec<String>,
    worst: f64,
}

impl Bench {
    fn row(&mut self, name: &str, mut blood: impl FnMut(u64) -> f64, mut rust: impl FnMut(usize)) {
        if !self.only.is_empty() && !self.only.iter().any(|o| name.contains(o.as_str())) {
            return;
        }
        let mut rust = |reps: u64| {
            let t = Instant::now();
            for i in 0..reps {
                rust(i as usize & 7);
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

/// One signature's inputs.
struct Round {
    k: Vec<u8>,
    raw: [u8; 32],
    blob: Vec<u8>,
    data: Vec<u8>,
    ra: [u8; 64],
    rb: [u8; 64],
    c: Vec<Part>,
    z: Vec<Part>,
}

fn main() {
    let mut bench = Bench { only: std::env::args().skip(1).collect(), worst: 0.0 };
    let mut rng = Rng::new(7);
    let root = deal(&mut rng, 2, &[1, 2, 3]);
    let (a, b) = (root.share(1), root.share(2));
    let x = eight(|i| {
        let k = rng.bytes(16);
        let raw: [u8; 32] = rust::public_key(&root.public, &k).unwrap().try_into().unwrap();
        let blob = rust::ed25519_blob(&raw).unwrap();
        let mut l = Login::new(&b"git-user"[..3 + i % 6], "ssh-ed25519", &blob);
        l.host = Some(blob.clone());
        l.method = HOST_BOUND.to_vec();
        let data = l.bytes();
        let (ra, rb): ([u8; 64], [u8; 64]) = (rng.array(), rng.array());
        let c = vec![(1u8, rust::commit(&a, &k, &ra).unwrap()), (2u8, rust::commit(&b, &k, &rb).unwrap())];
        let z = vec![
            (1u8, rust::sign_share(&a, &k, &k, &ra, &data, &blob, &c).unwrap()),
            (2u8, rust::sign_share(&b, &k, &k, &rb, &data, &blob, &c).unwrap()),
        ];
        Round { k, raw, blob, data, ra, rb, c, z }
    });
    let map = |p: &[Part]| p.iter().cloned().collect::<BTreeMap<_, _>>();
    let (cm, zm) = (eight(|i| map(&x[i].c)), eight(|i| map(&x[i].z)));
    let (sa, sb, p) = (rust::share(&a).unwrap(), rust::share(&b).unwrap(), rust::public(&root.public).unwrap());
    let m = eight(|i| Signable::parse(&x[i].data, &x[i].blob).unwrap());
    let (ks, ds, bs) = (pieces(x.iter().map(|x| &x.k)), pieces(x.iter().map(|x| &x.data)), pieces(x.iter().map(|x| &x.blob)));
    let (ras, rbs) = (pieces(x.iter().map(|x| x.ra)), pieces(x.iter().map(|x| x.rb)));
    let (cs, zs) = (pieces(x.iter().map(|x| blood::pack_parts(&x.c))), pieces(x.iter().map(|x| blood::pack_parts(&x.z))));
    let os = pieces(x.iter().map(|x| &x.c[0].1));
    let sign = |op: u32, reps: u64, s: &Share, random: &[u8]| timed(op, reps, &blood::pack_share(s), [&ks, &ds, &bs, random, &cs, &zs, &os]);
    let plain = |op: u32, reps: u64, a: &[u8], b: &[u8]| timed(op, reps, &[], [&[], a, b, &[], &[], &[], &[]]);
    println!("| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |\n|---|---|---|---|---|---|---|");
    bench.row("public_key", |n| sign(20, n, &a, &ras), |i| {
        black_box(frost::public_key(&p, &x[i].k).unwrap());
    });
    bench.row("commit", |n| sign(21, n, &a, &ras), |i| drop(black_box(stream::with(&x[i].ra, || frost::commit(&sa, &x[i].k).map(|c| c.1)))));
    bench.row("commit and sign_share", |n| sign(22, n, &a, &ras), |i| {
        let n = stream::with(&x[i].ra, || frost::commit(&sa, &x[i].k)).0.unwrap().0;
        drop(black_box(frost::sign_share(&sa, &x[i].k, &m[i], &cm[i], n).unwrap()));
    });
    bench.row("cosign", |n| sign(23, n, &b, &rbs), |i| {
        drop(black_box(stream::with(&x[i].rb, || frost::cosign(&sb, &x[i].k, &m[i], 1, &x[i].c[0].1).unwrap().share)))
    });
    bench.row("aggregate", |n| sign(24, n, &a, &ras), |i| {
        black_box(frost::aggregate(&p, &x[i].k, &m[i], &cm[i], &zm[i]).unwrap());
    });
    let said = eight(|i| ["me@laptop", " spaces ", "", "Zoë's Mac", "a", "work laptop 2", "x@y", "key"][i].to_string());
    let lines = eight(|i| ssh::authorized_key(&x[i].blob, &said[i]).unwrap());
    bench.row("Signable::parse, a host-bound sign-in", |n| plain(1, n, &ds, &bs), |i| drop(black_box(Signable::parse(&x[i].data, &x[i].blob).unwrap())));
    bench.row("authorized_key", |n| plain(2, n, &bs, &pieces(&said)), |i| drop(black_box(ssh::authorized_key(&x[i].blob, &said[i]).unwrap())));
    bench.row("authorized_key_blob", |n| plain(3, n, &pieces(&lines), &[]), |i| drop(black_box(ssh::authorized_key_blob(&lines[i]).unwrap())));
    bench.row("fingerprint", |n| plain(4, n, &bs, &[]), |i| drop(black_box(ssh::fingerprint(&x[i].blob))));
    let ec = eight(|_| p256_point(&mut rng));
    bench.row("ecdsa_p256_blob (checks the point)", |n| plain(5, n, &pieces(&ec), &[]), |i| drop(black_box(ssh::ecdsa_p256_blob(&ec[i]).unwrap())));
    let der = eight(|i| [&[0x30, 0x44, 2, 0x20][..], &[7 + i as u8; 32], &[2, 0x20], &[9 + i as u8; 32]].concat());
    bench.row("ecdsa_p256_signature", |n| plain(6, n, &pieces(&der), &[]), |i| drop(black_box(ssh::ecdsa_p256_signature(&der[i]).unwrap())));
    bench.row("ed25519_blob", |n| plain(10, n, &pieces(x.iter().map(|x| x.raw)), &[]), |i| drop(black_box(ssh::ed25519_blob(&x[i].raw))));
    let bodies = eight(|i| [&[13u8][..], &pieces([&x[i].blob, &x[i].data]), &[0; 4]].concat());
    bench.row("agent_request", |n| plain(7, n, &pieces(&bodies), &[]), |i| drop(black_box(ssh::agent_request(&bodies[i]))));
    let keys = eight(|i| (0..10).map(|j| (x[(i + j) % 8].blob.clone(), said[(i + j) % 8].clone())).collect::<Vec<_>>());
    bench.row("agent_identities, 10 keys", |n| plain(8, n, &bs, &pieces(&said)), |i| drop(black_box(ssh::agent_identities(&keys[i]))));
    bench.row("agent_signature", |n| plain(9, n, &bs, &[]), |i| drop(black_box(ssh::agent_signature(&x[i].blob))));
    println!("\nThe slowest against Rust: {:.2}", bench.worst);
}
