//! Speed of the two sides on the same work, one thread.
//!
//!     harness/vault/build-blood.sh bench
//!     cd harness/vault
//!     VV_BLOOD_LIB_DIR=$PWD/../../target/m-vault/blood-bench \\
//!         cargo run --offline --release --bin bench --features bench [part of a name]...
//!
//! The library is one of its own (bench/seam_bench.blood in the package makes
//! functions inline elsewhere). What an operation works on is made before the
//! clock starts, on both sides; each has a small loop, over eight inputs in
//! turn. Each row: batches of a few milliseconds, one of Blood then the same
//! calls from the same random bytes of Rust, 25 times; the fastest batch and the median of each. The Rust is
//! built as Vulti's release profile builds it: link-time optimisation on,
//! everything else cargo's own.
use p256::elliptic_curve::PrimeField;
use std::cell::Cell;
use std::hint::black_box;
use std::time::Instant;
use vulti_core::vault::{self, Entry, VaultPublic};
use vv_vault::*;

type P = *const u8;
extern "C" {
    fn vv_bench(op: i64, n: u64, reps: u64, s: P, sl: usize, a: P, al: usize, b: P, bl: usize, c: P, cl: usize, d: P, dl: usize) -> i64;
}

thread_local! {
    static CLOCK: Cell<(Option<Instant>, f64)> = const { Cell::new((None, 0.0)) };
}

#[no_mangle]
extern "C" fn vv_host_tick(start: i32) -> i32 {
    CLOCK.with(|c| {
        let now = Instant::now();
        c.set(match c.get().0 {
            _ if start == 1 => (Some(now), 0.0),
            Some(from) => (None, (now - from).as_secs_f64()),
            None => (None, f64::NAN),
        });
    });
    0
}

/// One operation `reps` times inside Blood: seconds.
fn blood_does(op: i64, reps: u64, s: &[u8], args: &[&[u8]]) -> f64 {
    let arg = |i: usize| args.get(i).copied().unwrap_or(&[]);
    let (a, b, c, d) = (arg(0), arg(1), arg(2), arg(3));
    let r = unsafe {
        vv_bench(op, 0, reps, s.as_ptr(), s.len(), a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), d.as_ptr(), d.len())
    };
    assert_eq!((r, unsafe { blood::blood_last_trap_code() }), (1, 0), "operation {op}");
    CLOCK.with(|c| c.get().1)
}

struct Bench {
    only: Vec<String>,
    worst: f64,
}

impl Bench {
    fn row(&mut self, name: &str, mut blood: impl FnMut(u64) -> f64, mut rust: impl FnMut(usize, &mut Rng)) {
        if !self.only.is_empty() && !self.only.iter().any(|o| name.contains(o.as_str())) {
            return;
        }
        // Both sides do the same work: as many calls, from the same random
        // bytes, new for each batch (how often ML-DSA tries again hangs on
        // them).
        let mut both = |reps: u64, batch: u64| {
            let (mut rb, mut rr) = (Rng::raw(batch), Rng::raw(batch));
            let tb = up::with(&mut rb, || blood(reps));
            let t = Instant::now();
            for i in 0..reps {
                rust(i as usize & 7, &mut rr);
            }
            (tb, t.elapsed().as_secs_f64())
        };
        both(1, 0);
        let mut n = 8;
        while both(n, 0).0 < 0.002 && n < 1 << 24 {
            n *= 2;
        }
        let (mut b, mut r): (Vec<f64>, Vec<f64>) = (1..26)
            .map(|batch| {
                let (b, r) = both(n, batch);
                (b * 1e6 / n as f64, r * 1e6 / n as f64)
            })
            .unzip();
        b.sort_by(f64::total_cmp);
        r.sort_by(f64::total_cmp);
        let ratio = b[0] / r[0];
        self.worst = self.worst.max(ratio);
        println!("| {name} | {:.3} | {:.3} | {ratio:.2} | {:.3} | {:.3} | {:.2} |", b[0], r[0], b[12], r[12], b[12] / r[12]);
    }
}

/// `f` for each of the eight inputs.
fn eight<T>(f: impl FnMut(usize) -> T) -> Vec<T> {
    (0..8).map(f).collect()
}

fn main() {
    let mut bench = Bench { only: std::env::args().skip(1).collect(), worst: 0.0 };
    let mut rng = Rng::for_case(1, 1);
    let r = &mut rng;
    let setup = Setup::new(r);
    let v = Vault::create(setup.group(), &setup.k, r);
    let (u, vj, s, group) = (&v.session, v.json(), v.secret(), up::ec(&v.group));
    let timed = |op: i64, reps: u64, args: &[&[u8]]| blood_does(op, reps, &s, args);
    let login = |i: usize| {
        let mut e = Entry {
            id: format!("a1b2c3d{i}"),
            host: format!("{}example.com", "www.".repeat(i % 3)),
            username: format!("someone{}@example.com", "x".repeat(i)),
            password: "a password of some letters"[..18 + i].into(),
            updated_at: 1_700_000_000 + i as u64,
            created_at: 1_600_000_000,
            ..Entry::default()
        };
        e.totp = Some(vulti_core::totp::Totp::from_secret(["JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJA"][i % 2], "Example", "someone").unwrap());
        e
    };
    let logins = eight(login);
    let long = eight(|i| Entry { notes: format!("line {i} of notes \"quoted\"\n").repeat(1900 + i), ..login(i) });
    let cards = eight(|i| Entry {
        totp: None,
        item: serde_json::from_value(serde_json::json!({"kind": "card", "title": "Card", "fields": {"number": "4111111111111111", "cvv": format!("12{i}"), "pin": "1234"}})).unwrap(),
        ..login(i)
    });
    let lj = entries(&logins);
    println!("| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |\n|---|---|---|---|---|---|---|");

    let hosts = eight(|i| logins[i].host.clone());
    let alt = eight(|i| ["login.example.com", "example.org", "https://www.example.net/in", "example.com", "shop.example.co.uk"][i % 2..4 + i % 2].iter().map(|s| s.to_string()).collect::<Vec<_>>());
    let ab = pieces(alt.iter().map(pieces));
    bench.row("clean_alt_hosts, 4", |k| timed(1, k, &[&pieces(&hosts), &ab]), |i, _| drop(black_box(vault::clean_alt_hosts(&hosts[i], &alt[i]))));
    let notes = eight(|i| "one line\nanother line\n\n".repeat(1 + i % 3));
    let lines = eight(|i| if i % 2 == 0 { format!("a new line {i}") } else { "another line".into() });
    bench.row("with_note_line", |k| timed(2, k, &[&pieces(&notes), &pieces(&lines)]), |i, _| drop(black_box(vault::with_note_line(&notes[i], &lines[i]))));
    let labels = eight(|i| ["Home", " My own label ", "work", "Zoë's things", "other", "a b", "", "Finance"][i].to_string());
    bench.row("clean_label", |k| timed(3, k, &[&pieces(&labels)]), |i, _| drop(black_box(vault::clean_label(&labels[i]))));
    let menus = eight(|i| (0..200).map(|x| format!("{} {}", ["Label", "Bank", "Team"][x % 3], x * (i + 1) % 60)).collect::<Vec<_>>());
    bench.row("label_menu, 200 in use", |k| timed(4, k, &[&pieces(menus.iter().map(pieces))]), |i, _| drop(black_box(vault::label_menu(menus[i].iter().map(String::as_str)))));
    let before = eight(|i| {
        let mut e = login(i);
        e.password = format!("the one before {i}");
        e.password_history = serde_json::from_value(serde_json::json!((0..3 + i).map(|i| serde_json::json!({"password": format!("old password {i}"), "replaced_at": i})).collect::<Vec<_>>())).unwrap();
        e
    });
    bench.row("carry_password_history (and a clone)", |k| timed(5, k, &[&lj, &entries(&before)]), |i, _| {
        let mut x = logins[i].clone();
        x.carry_password_history(&before[i], 9);
        drop(black_box(x));
    });

    // Eight vaults, for what takes only a vault.
    let vaults = eight(|_| Vault::create(setup.group(), &setup.k, r));
    let vb = pieces(vaults.iter().map(Vault::json));
    let ks8 = eight(|i| setup.k + p256::Scalar::from(i as u64));
    let kb = pieces(ks8.iter().map(|k| k.to_repr().to_vec()));
    bench.row("VaultPublic::create", |n| timed(20, n, &[&group, &kb]), |i, g| drop(black_box(VaultPublic::create(&v.group, &ks8[i], g).unwrap())));
    bench.row("challenge", |n| timed(11, n, &[&vb]), |i, _| {
        black_box(vaults[i].public.challenge().unwrap());
    });
    let shares = &setup.shares[0].public;
    let pairs = [(0usize, 1usize), (0, 2), (1, 2), (1, 0), (2, 0), (2, 1), (0, 1), (1, 2)];
    let partials = eight(|i| [setup.partial(pairs[i].0, &v.public, r), setup.partial(pairs[i].1, &v.public, r)]);
    let ks = eight(|i| [pairs[i].0, pairs[i].1].map(|j| (setup.shares[j].id, setup.shares[j].pq.unwrap())));
    let ksb = pieces(ks.iter().map(|k| k.iter().flat_map(|(id, k)| [&[*id][..], &k.to_repr()].concat()).collect::<Vec<u8>>()));
    let pb = pieces(partials.iter().map(|p| serde_json::to_vec(p).unwrap()));
    let sj = serde_json::to_vec(shares).unwrap();
    bench.row("unlock", |n| timed(21, n, &[&vj, &sj, &pb, &ksb]), |i, _| drop(black_box(v.public.unlock(shares, &partials[i], &ks[i]).unwrap())));
    let three = pieces(setup.shares.iter().map(|s| serde_json::to_vec(s).unwrap()));
    let wrapped = hex::decode(&v.public.wrapped_m).unwrap();
    bench.row("restore", |n| timed(22, n, &[&three, &pieces([&wrapped])]), |i, g| {
        let (a, b) = [(0, 1), (1, 2), (0, 2)][i % 3];
        drop(black_box(VaultPublic::restore(&setup.shares[a], &setup.shares[b], &wrapped, g).unwrap()))
    });
    bench.row("seal_entry, locked", |n| timed(13, n, &[&vb, &lj]), |i, g| drop(black_box(vaults[i].public.seal_entry(&logins[i], g))));
    for (name, e) in [("a login", &logins), ("50 KB of notes", &long)] {
        let ej = entries(e);
        let sealed = eight(|i| u.seal_entry(&v.public, &e[i], r).unwrap());
        bench.row(&format!("seal_entry, {name}"), |n| timed(32, n, &[&vj, &ej]), |i, g| drop(black_box(u.seal_entry(&v.public, &e[i], g))));
        bench.row(&format!("open_record, {name}"), |n| timed(30, n, &[&pieces(&sealed)]), |i, _| drop(black_box(u.open_record(&sealed[i]).unwrap())));
    }
    for (name, all) in [("logins", &logins), ("cards", &cards)] {
        let lists = eight(|i| (0..100).map(|x| all[(x + i) % 8].clone()).collect::<Vec<_>>());
        let b = pieces(lists.iter().map(|l| entries(l)));
        bench.row(&format!("code_pieces, 100 {name}"), |n| timed(34, n, &[&b]), |i, _| drop(black_box(u.code_pieces(&lists[i], 2).unwrap())));
        if name == "logins" {
            bench.row("cosigner_pieces, 100 logins", |n| timed(35, n, &[&b]), |i, _| drop(black_box(u.cosigner_pieces(&lists[i], 7).unwrap())));
        }
    }
    let decoy = u.create_decoy(&v.group, r).unwrap();
    let dj = serde_json::to_vec(&decoy).unwrap();
    bench.row("create_decoy", |n| timed(36, n, &[&group]), |_, g| drop(black_box(u.create_decoy(&v.group, g))));
    bench.row("open_decoy", |n| timed(37, n, &[&dj]), |_, _| drop(black_box(u.open_decoy(&decoy).unwrap())));
    for size in [32usize, 1024, 65536] {
        let texts = eight(|i| vec![i as u8; size - i]);
        let sealed = eight(|i| u.seal_local(b"label", &texts[i], r));
        bench.row(&format!("seal_local, {size} bytes"), |n| timed(38, n, &[b"label", &pieces(&texts)]), |i, g| drop(black_box(u.seal_local(b"label", &texts[i], g))));
        bench.row(&format!("open_local, {size} bytes"), |n| timed(39, n, &[b"label", &pieces(&sealed)]), |i, _| drop(black_box(u.open_local(b"label", &sealed[i]).unwrap())));
    }
    let requests = eight(|i| vec![i as u8; 7 + 9 * i]);
    let proofs = eight(|i| u.cosign_proof(&requests[i]).to_vec());
    bench.row("cosign_proof", |n| timed(40, n, &[&pieces(&requests)]), |i, _| {
        black_box(u.cosign_proof(&requests[i]));
    });
    bench.row("cosign_proof_ok", |n| timed(41, n, &[&pieces(&requests), &pieces(&proofs)]), |i, _| {
        black_box(u.cosign_proof_ok(&requests[i], &proofs[i]));
    });
    // `sign_retirement` is private to the core: the same crates, its keys made
    // before, as the session holds them.
    let ec: p384::ecdsa::SigningKey = p384::ecdsa::SigningKey::from_slice(&v.keys.0[176..224]).unwrap();
    let pq = vulti_core::pq_identity::PqIdentity::from_seed(v.keys.0[224..256].try_into().unwrap());
    bench.row("sign_retirement", |n| timed(42, n, &[&pieces(&requests)]), |i, g| {
        use p384::ecdsa::signature::Signer;
        let a: p384::ecdsa::Signature = ec.sign(&requests[i]);
        black_box((a, pq.sign_in(b"vulti/retire/v3", &requests[i], g).unwrap()));
    });
    println!("\nThe slowest against Rust: {:.2}", bench.worst);
}
