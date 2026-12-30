//! The Blood library against the Rust reference on fresh random cases:
//! `VB_DIFF_CASES` of them (default 5,000) from seed `VB_DIFF_SEED` (1).

use vb_kit::{Rng, Tally};
use vb_merge::blood::Blood;
use vb_merge::gen::{any_cases, entry, normalized_domains_of, random_sites, run, version_of};
use vb_merge::reference::{parse, write, RustRef};
use vb_merge::{frame_entries, Merge};
use vulti_core::vault::{Entry, PastPassword};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect("a number"))
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5_000) as usize, env("VB_DIFF_SEED", 1));
    let mut t = Tally::new();
    let mut with = 0;
    for (i, c) in any_cases(seed, n).iter().enumerate() {
        let want = run(&RustRef, c);
        with += want.is_some() as usize;
        let got = run(&blood, c);
        t.case(&c.op, i + 1, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
    }
    println!(
        "Blood against the reference, {n} random cases, seed {seed} ({with} with a result, {} traps):\n{}",
        blood.traps(),
        t.report()
    );
    t.assert_clean();
}

/// `normal` of every entry of the random cases, whole and damaged ones.
#[test]
fn blood_gives_the_same_normal_form() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5_000) as usize, env("VB_DIFF_SEED", 1));
    let mut t = Tally::new();
    let mut some = 0;
    for (i, doc) in any_cases(seed, n).iter().flat_map(|c| &c.docs).enumerate() {
        let want = parse(doc).map(|e| write(&vulti_core::merge::normal(&e)));
        some += want.is_some() as usize;
        t.case("normal", i + 1, want.as_deref(), blood.normal(doc).as_deref(), blood.take_trap().as_ref());
    }
    println!("{} ({some} with a result)", t.report());
    t.assert_clean();
}

/// Versions with more past passwords than Vulti keeps, as another's login can
/// have: up to 100 in all, and over, where Blood finds them another way.
#[test]
fn blood_agrees_on_long_histories() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1));
    let mut t = Tally::new();
    let byte = |r: &mut Rng| r.bytes(1)[0] as u64;
    for i in 0..(env("VB_DIFF_CASES", 5_000) / 5) as usize {
        let first = Entry { deleted: false, ..entry(&mut r, "a") };
        let mut all = vec![first.clone(), first.clone()];
        for _ in 0..byte(&mut r) % 3 {
            all.push(version_of(&mut r, &first));
        }
        for e in &mut all {
            let (many, names) = (byte(&mut r) % 80, 1 + byte(&mut r) % 60);
            e.password_history = (0..many)
                .map(|_| PastPassword { password: format!("p{}", byte(&mut r) % names), replaced_at: byte(&mut r) % 40 })
                .collect();
            if byte(&mut r) % 4 == 0 {
                e.password = format!("p{}", byte(&mut r) % names);
            }
        }
        let past: usize = all.iter().map(|e| e.password_history.len() + 1).sum();
        let frame = frame_entries(&all.iter().map(write).collect::<Vec<_>>());
        let label = if past > 100 { "over 100" } else { "up to 100" };
        t.case(label, i + 1, RustRef.versions(&frame).as_deref(), blood.versions(&frame).as_deref(), blood.take_trap().as_ref());
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// Two versions of one second that differ in one part of a code, a passkey,
/// an item, a file or a second factor: the greater part stays, whichever
/// comes first. Every part is told apart, and every two of them.
#[test]
fn blood_settles_ties_by_every_part() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let kinds: [(&str, &[(&str, &str, &str)]); 5] = [
        ("totp", &[("secret", r#""A""#, r#""B""#), ("issuer", r#""a""#, r#""b""#), ("account", r#""a""#, r#""b""#), ("digits", "6", "8"),
            ("period", "30", "60"), ("algorithm", r#""Sha1""#, r#""Sha512""#), ("piece", "1", "2"), ("alone", "false", "true"), ("fixed", "false", "true")]),
        ("passkey", &[("rp_id", r#""a""#, r#""b""#), ("credential_id", r#""01""#, r#""02""#), ("user_handle", r#""01""#, r#""0100""#), ("user_name", r#""a""#, r#""b""#),
            ("user_display_name", r#""a""#, r#""b""#), ("private_key", r#""01""#, r#""02""#), ("created_at", "1", "2")]),
        ("item", &[("kind", r#""a""#, r#""b""#), ("title", r#""a""#, r#""b""#), ("fields", r#"{"a":"1","b":"1"}"#, r#"{"a":"1","b":"2"}"#), ("folder", r#""a""#, r#""b""#)]),
        ("file", &[("label", r#""a""#, r#""b""#), ("name", r#""a""#, r#""b""#), ("mime", r#""a""#, r#""b""#), ("size", "1", "2"), ("blob", r#""a""#, r#""b""#),
            ("key", r#""a""#, r#""b""#), ("folder", r#""a""#, r#""b""#)]),
        ("second_factor", &[("method", r#""a""#, r#""b""#), ("detail", r#""a""#, r#""b""#)]),
    ];
    let mut t = Tally::new();
    for (kind, parts) in kinds {
        // The lesser or the greater of part `i`.
        let of = |greater: &dyn Fn(usize) -> bool| {
            let list: Vec<String> = parts.iter().enumerate().map(|(i, (n, a, b))| format!("\"{n}\":{}", if greater(i) { b } else { a })).collect();
            let head = r#""id":"a","host":"","username":"","password":"","notes":"","quick":false,"updated_at":5"#;
            format!("{{{head},\"{kind}\":{{{}}}}}", list.join(",")).into_bytes()
        };
        for i in 0..parts.len() {
            for j in 0..parts.len() {
                // One has the greater of `i`, the other of `j` (nothing where they are one).
                let (a, b) = (of(&|k| k == i), of(&|k| k == j && i != j));
                let frame = frame_entries(&[a, b]);
                let want = RustRef.versions(&frame);
                assert!(want.is_some(), "{kind}");
                t.case(kind, i * 16 + j, want.as_deref(), blood.versions(&frame).as_deref(), blood.take_trap().as_ref());
            }
        }
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// The domains may be what the public suffix list says, as everywhere here, or
/// what `normalize_host` gives.
#[test]
fn blood_takes_either_form_of_the_domains() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1));
    let (mut t, mut other) = (Tally::new(), 0);
    for i in 0..(env("VB_DIFF_CASES", 5_000) / 5) as usize {
        let mut c = random_sites(&mut r);
        let want = run(&RustRef, &c);
        let domains = normalized_domains_of(&c.docs);
        other += (domains != c.domains) as usize;
        c.domains = domains;
        t.case("combine", i + 1, want.as_deref(), run(&blood, &c).as_deref(), blood.take_trap().as_ref());
    }
    println!("{other} with other domains\n{}", t.report());
    assert!(other > 0);
    t.assert_clean();
}
