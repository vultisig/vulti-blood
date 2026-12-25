//! Speed of the two sides on the same work, one thread, median of 15 runs.
//!
//! The hybrid seal, the wrap and the threshold unlock are the SAME Rust on
//! both sides, so what is compared is vault.rs's own part and what of it is
//! JSON, HMAC, SHA-256, XChaCha20 and signing. To Blood everything crosses as
//! bytes (vaults and entries as JSON, a session as its m, its keys made
//! before): that is in its column. "seal3 alone" is the shared part.
use std::hint::black_box;
use std::time::Instant;
use vulti_core::vault::Entry;
use vv_vault::*;

fn time(per: u32, mut f: impl FnMut()) -> f64 {
    let mut all: Vec<f64> = (0..16)
        .map(|_| {
            let t = Instant::now();
            for _ in 0..per {
                f();
            }
            t.elapsed().as_secs_f64() * 1e6 / per as f64
        })
        .skip(1)
        .collect();
    all.sort_by(f64::total_cmp);
    all[7]
}

fn line(what: &str, per: u32, blood: impl FnMut(), rust: impl FnMut()) {
    let (b, r) = (time(per, blood), time(per, rust));
    println!("| {what} | {b:.1} | {r:.1} | {:.2} |", b / r);
}

fn main() {
    let mut rng = Rng::for_case(1, 1);
    let r = &mut rng;
    let setup = Setup::new(r);
    let v = Vault::create(setup.group(), &setup.k, r);
    let (u, vj, s, group) = (&v.session, v.json(), v.secret(), up::ec(&v.group));
    let mut e = Entry { id: "a".into(), host: "x.com".into(), username: "jo".into(), password: "a password".into(), updated_at: 9, ..Entry::default() };
    e.totp = Some(vulti_core::totp::Totp::from_secret("JBSWY3DPEHPK3PXP", "X", "jo").unwrap());
    let mut long = e.clone();
    long.notes = "a line of notes \"quoted\"\n".repeat(2000);
    println!("| Work | Blood µs | Rust µs | Blood / Rust |\n|---|---|---|---|");
    let seal3 = time(100, || drop(black_box(v.forge(&[0; 300], b"aad", &mut Rng::raw(1)))));
    let sealed = v.forge(&[0; 300], b"aad", r);
    let open3 = time(100, || drop(black_box(vulti_core::seal3::open(&v.keys.secret(), &sealed, b"aad"))));
    println!("| seal3 alone: seal, open | | {seal3:.1}, {open3:.1} | |");
    let with = |op: i64, n: u64, args: &[&[u8]]| {
        let _ = up::with(&mut Rng::raw(1), || black_box(blood::with(op, n, &s, &[], &[], args)));
    };
    for (name, e) in [("a login", &e), ("a login with 50 KB of notes", &long)] {
        let ej = json(e);
        let sealed = u.seal_entry(&v.public, e, r).unwrap();
        line(&format!("seal_entry, {name}"), 50, || with(32, 0, &[&vj, &ej]), || drop(black_box(u.seal_entry(&v.public, e, &mut Rng::raw(1)))));
        line(&format!("open_record, {name}"), 50, || with(30, 0, &[&sealed]), || drop(black_box(json(&u.open_record(&sealed).unwrap().0))));
    }
    let all = entries(&vec![e.clone(); 100]);
    let list = vec![e.clone(); 100];
    line("code_pieces, 100 logins", 20, || with(34, 2, &[&all]), || drop(black_box(entries(&u.code_pieces(&list, 2).unwrap()))));
    line("seal_local, 1 KB", 1000, || with(38, 0, &[b"label", &[7; 1024]]), || drop(black_box(u.seal_local(b"label", &[7; 1024], &mut Rng::raw(1)))));
    line("cosign_proof", 1000, || with(40, 0, &[b"request"]), || {
        black_box(u.cosign_proof(b"request"));
    });
    line("create_decoy", 20, || with(36, 0, &[&group]), || drop(black_box(u.create_decoy(&v.group, &mut Rng::raw(1)))));
    let menu: Vec<String> = (0..2000).map(|i| format!("Label {i}")).collect();
    let mb = pieces(&menu);
    line("label_menu of 2,000", 20, || drop(black_box(blood::call(4, 0, &[&mb]))), || {
        drop(black_box(pieces(vulti_core::vault::label_menu(menu.iter().map(String::as_str)))))
    });
}
