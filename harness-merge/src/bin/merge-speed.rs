//! Every operation of `merge` beside vulti-core's, on entries read once: see
//! vb_kit::speed. The secrets of what is made are wiped on both sides.
use std::hint::black_box;
use vb_kit::{speed::{blood, lib, many, row}, Rng};
use vb_merge::{frame_domains, frame_entries, gen::domains_of, reference::{parse, write}};
use vulti_core::merge::{combine, compact, merge_versions, normal, stamp, stamped};
use vulti_core::passkey::Passkey;
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::{Entry, PastPassword};
use zeroize::Zeroize;

type Op = unsafe extern "C" fn(i64, u64, *const u8, usize, *const u8, usize, *const u8, usize, *mut u8, usize) -> u64;

/// How much an entry holds; then it is wiped, as blood/merge's `Entry.wipe`.
fn done(mut e: Entry) -> u64 {
    let n = e.notes.len() + e.password_history.len() + e.stamps.len() + e.alt_hosts.len();
    e.password.zeroize();
    e.notes.zeroize();
    e.note_line.zeroize();
    if let Some(t) = &mut e.totp {
        t.secret.zeroize();
    }
    if let Some(i) = &mut e.item {
        i.fields.values_mut().for_each(Zeroize::zeroize);
    }
    if let Some(f) = &mut e.file {
        f.key.zeroize();
    }
    e.password_history.iter_mut().for_each(|p| p.password.zeroize());
    n as u64
}

/// A login with everything a login can have.
fn login(r: &mut Rng, id: &str, notes: usize) -> Entry {
    Entry {
        id: id.into(),
        host: "accounts.example.com".into(),
        username: "someone@example.com".into(),
        password: r.ascii(20),
        notes: r.ascii(notes),
        quick: true,
        created_at: 1_700_000_000,
        updated_at: 1_700_000_000,
        totp: Some(Totp {
            secret: "JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP".into(),
            issuer: "Example".into(),
            account: "someone@example.com".into(),
            digits: 6,
            period: 30,
            algorithm: Algorithm::Sha1,
            piece: 0,
            alone: false,
            fixed: false,
        }),
        passkey: Some(Passkey {
            rp_id: "example.com".into(),
            credential_id: r.bytes(16),
            user_handle: r.bytes(32),
            user_name: "someone@example.com".into(),
            user_display_name: "Someone".into(),
            private_key: r.bytes(32),
            created_at: 1_700_000_000,
        }),
        password_history: (0..10)
            .map(|i| PastPassword { password: r.ascii(20), replaced_at: 1_600_000_000 - i })
            .collect(),
        login_url: Some("https://accounts.example.com/signin".into()),
        label: "work".into(),
        alt_hosts: vec!["example.org".into(), "example.net".into()],
        ..Entry::default()
    }
}

/// Six versions of `base`, each with an edit of its own.
fn versions(r: &mut Rng, base: &Entry) -> Vec<Entry> {
    let mut all: Vec<Entry> = (0..6u64)
        .map(|i| {
            let mut e = Entry { updated_at: base.updated_at + 100 * (i + 1), ..base.clone() };
            match i {
                0 => e.password = r.ascii(20),
                1 => e.notes.push_str("\nPIN 1234"),
                2 => e.label = "finance".into(),
                3 => e.username = "other@example.com".into(),
                4 => e.alt_hosts.push("example.io".into()),
                _ => e.quick = false,
            }
            compact(stamped(&e, Some(base)))
        })
        .collect();
    all.reverse();
    all
}

fn main() {
    let l = lib("merge");
    let f: Op = unsafe { l.sym("vbb_merge").unwrap() };
    let mut r = Rng::new(11);
    let small = |r: &mut Rng, id: &str| Entry {
        id: id.into(),
        host: "example.com".into(),
        username: "someone@example.com".into(),
        password: r.ascii(20),
        created_at: 1_700_000_000,
        updated_at: 1_700_000_000,
        ..Entry::default()
    };
    let mut sets: Vec<(&str, Vec<Entry>, bool)> = vec![];
    let plain = stamped(&small(&mut r, "3f2a90"), None);
    sets.push(("a plain login", versions(&mut r, &plain), false));
    let full = stamped(&login(&mut r, "3f2a90", 300), None);
    sets.push(("a full login", versions(&mut r, &full), false));
    let long = stamped(&login(&mut r, "3f2a90", 20_000), None);
    sets.push(("20 KB of notes", versions(&mut r, &long), false));
    let mut ties = versions(&mut r, &full);
    for e in &mut ties {
        e.stamps.clear();
        e.updated_at = 1_700_000_000;
    }
    sets.push(("all of one second", ties, false));
    for (what, notes) in [("two alike", 300), ("two alike, 20 KB of notes", 20_000)] {
        let two = ["b", "a"].map(|id| Entry { id: id.into(), password: "same".into(), ..login(&mut r, id, notes) });
        sets.push((what, two.to_vec(), true));
    }
    for (what, list, twice) in &sets {
        let docs: Vec<Vec<u8>> = list.iter().map(write).collect();
        // Both sides from the same texts.
        let list: Vec<Entry> = docs.iter().map(|d| parse(d).unwrap()).collect();
        let (frame, domains) = (frame_entries(&docs), frame_domains(&domains_of(&docs)));
        let call = |op, n| {
            blood(|ns, len| unsafe {
                f(op, n, frame.as_ptr(), frame.len(), docs[0].as_ptr(), docs[0].len(), domains.as_ptr(), domains.len(), ns, len)
            })
        };
        let e = &list[0];
        if *twice {
            row(&format!("combine, {what}"), &|n| call(9, n), &|n| many(n, || done(combine(black_box(&list)).unwrap())));
            continue;
        }
        row(&format!("merge_versions of 6, {what}"), &|n| call(8, n), &|n| many(n, || merge_versions(black_box(e), &list[1..]).map_or(1, done)));
        row(&format!("normal, {what}"), &|n| call(7, n), &|n| many(n, || done(normal(black_box(e)))));
        if *what == "all of one second" {
            continue;
        }
        row(&format!("read, {what}"), &|n| call(1, n), &|n| many(n, || done(parse(black_box(&docs[0])).unwrap())));
        row(&format!("written, {what}"), &|n| call(2, n), &|n| many(n, || write(black_box(e)).len() as u64));
        row(&format!("stamp, {what}"), &|n| call(3, n), &|n| many(n, || stamp(black_box(e), "password") % 1000));
        row(&format!("compact, {what}"), &|n| call(4, n), &|n| many(n, || done(compact(black_box(e).clone()))));
        row(&format!("stamped, new, {what}"), &|n| call(5, n), &|n| many(n, || done(stamped(black_box(e), None))));
        row(&format!("stamped, an edit, {what}"), &|n| call(6, n), &|n| many(n, || done(stamped(black_box(e), Some(&list[1])))));
    }
}
