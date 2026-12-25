//! Speed of the two sides on the same work, one thread.
//!
//! What an operation works on is made before the clock starts, on both sides
//! (seam_bench.blood), so a row is the operation's own time: no crossing, no
//! JSON but its own. Each row: batches of a few milliseconds, one of Blood
//! then one of Rust, 25 times; the fastest batch and the median of each.
//! `unlock` and `restore` also cross into Rust for unlock.rs in Blood's
//! column, as JSON: that part is not Blood's.
//!
//!   bench [part of a name]...
use p256::elliptic_curve::PrimeField;
use std::hint::black_box;
use std::time::Instant;
use vulti_core::vault::{self, Entry, VaultPublic};
use vv_vault::*;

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
    let only: Vec<String> = std::env::args().skip(1).collect();
    let mut bench = Bench { only, worst: 0.0 };
    let mut rng = Rng::for_case(1, 1);
    let r = &mut rng;
    let setup = Setup::new(r);
    let v = Vault::create(setup.group(), &setup.k, r);
    let (u, vj, s, group) = (&v.session, v.json(), v.secret(), up::ec(&v.group));
    let mut e = Entry { id: "a1b2c3d4".into(), host: "example.com".into(), username: "someone@example.com".into(), password: "a password of 24 letters".into(), updated_at: 1_700_000_000, created_at: 1_600_000_000, ..Entry::default() };
    e.totp = Some(vulti_core::totp::Totp::from_secret("JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", "Example", "someone").unwrap());
    let mut long = e.clone();
    long.notes = "a line of notes \"quoted\"\n".repeat(2000);
    let mut card = e.clone();
    card.totp = None;
    card.item = serde_json::from_str(r#"{"kind":"card","title":"Card","fields":{"number":"4111111111111111","cvv":"123","pin":"1234"}}"#).unwrap();
    let timed = |op: i64, n: u64, reps: u64, args: &[&[u8]]| up::with(&mut Rng::raw(1), || blood::timed(op, n, reps, &s, args));
    println!("| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |\n|---|---|---|---|---|---|---|");
    let mut g = Rng::raw(1);

    let menu: Vec<String> = (0..200).map(|i| format!("Label {}", i % 60)).collect();
    let mb = pieces(&menu);
    let alt: Vec<String> = ["login.example.com", "example.org", "https://www.example.net/in", "example.com"].map(String::from).to_vec();
    let ab = pieces(&alt);
    let notes = "one line\nanother line\n\n";
    bench.row("clean_alt_hosts, 4", |k| timed(1, 0, k, &[b"example.com", &ab]), || drop(black_box(vault::clean_alt_hosts("example.com", &alt))));
    bench.row("with_note_line", |k| timed(2, 0, k, &[notes.as_bytes(), b"a new line"]), || drop(black_box(vault::with_note_line(notes, "a new line"))));
    bench.row("clean_label", |k| timed(3, 0, k, &[b" My own label "]), || drop(black_box(vault::clean_label(" My own label "))));
    bench.row("label_menu, 200 in use", |k| timed(4, 0, k, &[&mb]), || drop(black_box(vault::label_menu(menu.iter().map(String::as_str)))));
    let mut before = e.clone();
    before.password = "the one before".into();
    before.password_history = serde_json::from_value(serde_json::json!((0..10).map(|i| serde_json::json!({"password": format!("old password {i}"), "replaced_at": i})).collect::<Vec<_>>())).unwrap();
    let (ej, bj) = (json(&e), json(&before));
    bench.row("carry_password_history (and a clone)", |k| timed(5, 9, k, &[&ej, &bj]), || {
        let mut x = e.clone();
        x.carry_password_history(&before, 9);
        drop(black_box(x));
    });

    let k: [u8; 32] = setup.k.to_repr().into();
    bench.row("VaultPublic::create", |n| timed(20, 0, n, &[&group, &k]), || drop(black_box(VaultPublic::create(&v.group, &setup.k, &mut g).unwrap())));
    bench.row("challenge", |n| timed(11, 0, n, &[&vj]), || {
        black_box(v.public.challenge().unwrap());
    });
    let shares = &setup.shares[0].public;
    let partials = [setup.partial(0, &v.public, r), setup.partial(1, &v.public, r)];
    let ks: Vec<_> = setup.shares[..2].iter().map(|s| (s.id, s.pq.unwrap())).collect();
    let kb: Vec<u8> = ks.iter().flat_map(|(id, k)| [&[*id][..], &k.to_repr()].concat()).collect();
    let (sj, pj) = (serde_json::to_vec(shares).unwrap(), serde_json::to_vec(&partials).unwrap());
    bench.row("unlock", |n| timed(21, 0, n, &[&vj, &sj, &pj, &kb]), || drop(black_box(v.public.unlock(shares, &partials, &ks).unwrap())));
    let (one, two) = (serde_json::to_vec(&setup.shares[0]).unwrap(), serde_json::to_vec(&setup.shares[1]).unwrap());
    let wrapped = hex::decode(&v.public.wrapped_m).unwrap();
    bench.row("restore", |n| timed(22, 0, n, &[&one, &two, &wrapped]), || {
        drop(black_box(VaultPublic::restore(&setup.shares[0], &setup.shares[1], &wrapped, &mut g).unwrap()))
    });
    bench.row("seal_entry, locked", |n| timed(13, 0, n, &[&vj, &ej]), || drop(black_box(v.public.seal_entry(&e, &mut g))));
    for (name, e) in [("a login", &e), ("50 KB of notes", &long)] {
        let ej = json(e);
        let sealed = u.seal_entry(&v.public, e, r).unwrap();
        bench.row(&format!("seal_entry, {name}"), |n| timed(32, 0, n, &[&vj, &ej]), || drop(black_box(u.seal_entry(&v.public, e, &mut g))));
        bench.row(&format!("open_record, {name}"), |n| timed(30, 0, n, &[&sealed]), || drop(black_box(u.open_record(&sealed).unwrap())));
    }
    for (name, one) in [("logins", &e), ("cards", &card)] {
        let list = vec![one.clone(); 100];
        let all = entries(&list);
        bench.row(&format!("code_pieces, 100 {name}"), |n| timed(34, 2, n, &[&all]), || drop(black_box(u.code_pieces(&list, 2).unwrap())));
    }
    let list = vec![e.clone(); 100];
    let all = entries(&list);
    bench.row("cosigner_pieces, 100 logins", |n| timed(35, 7, n, &[&all]), || drop(black_box(u.cosigner_pieces(&list, 7).unwrap())));
    let decoy = u.create_decoy(&v.group, r).unwrap();
    let dj = serde_json::to_vec(&decoy).unwrap();
    bench.row("create_decoy", |n| timed(36, 0, n, &[&group]), || drop(black_box(u.create_decoy(&v.group, &mut g))));
    bench.row("open_decoy", |n| timed(37, 0, n, &[&dj]), || drop(black_box(u.open_decoy(&decoy).unwrap())));
    for size in [32usize, 1024, 65536] {
        let text = vec![7u8; size];
        let sealed = u.seal_local(b"label", &text, r);
        bench.row(&format!("seal_local, {size} bytes"), |n| timed(38, 0, n, &[b"label", &text]), || drop(black_box(u.seal_local(b"label", &text, &mut g))));
        bench.row(&format!("open_local, {size} bytes"), |n| timed(39, 0, n, &[b"label", &sealed]), || drop(black_box(u.open_local(b"label", &sealed).unwrap())));
    }
    let proof = u.cosign_proof(b"request");
    bench.row("cosign_proof", |n| timed(40, 0, n, &[b"request"]), || {
        black_box(u.cosign_proof(black_box(b"request")));
    });
    bench.row("cosign_proof_ok", |n| timed(41, 0, n, &[b"request", &proof]), || {
        black_box(u.cosign_proof_ok(black_box(b"request"), &proof));
    });
    // `sign_retirement` is private to the core: the same crates, its keys made
    // before, as the session holds them.
    let ec: p384::ecdsa::SigningKey = p384::ecdsa::SigningKey::from_slice(&v.keys.0[176..224]).unwrap();
    let pq = vulti_core::pq_identity::PqIdentity::from_seed(v.keys.0[224..256].try_into().unwrap());
    bench.row("sign_retirement", |n| timed(42, 0, n, &[b"a message"]), || {
        use p384::ecdsa::signature::Signer;
        let a: p384::ecdsa::Signature = ec.sign(b"a message");
        black_box((a, pq.sign_in(b"vulti/retire/v3", b"a message", &mut g).unwrap()));
    });
    println!("\nThe slowest against Rust: {:.2}", bench.worst);
}
