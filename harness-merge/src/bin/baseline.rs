//! Timings: the Rust reference and the Blood library, both through the C
//! seam. `cargo run --release -p vb-merge --bin baseline`.

use vb_kit::{debug_build, time, Rng, Timing};
use vb_merge::blood::Blood;
use vb_merge::gen::{domains_of, run, Case};
use vb_merge::reference::write;
use vb_merge::seam_c::CSeam;
use vb_merge::Merge;
use vulti_core::merge::{compact, stamped};
use vulti_core::passkey::Passkey;
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::{Entry, PastPassword};

const CALLS: usize = 200;
const RUNS: usize = 60;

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
    if debug_build() {
        println!("a debug build: these timings mean nothing");
    }
    let mut r = Rng::new(11);
    let base = stamped(&login(&mut r, "3f2a90", 300), None);
    let apart: Vec<Vec<u8>> = versions(&mut r, &base).iter().map(write).collect();
    let long = stamped(&login(&mut r, "3f2a90", 20_000), None);
    let long_apart: Vec<Vec<u8>> = versions(&mut r, &long).iter().map(write).collect();
    // From an older build and of one second: every field ties, so each is
    // settled by comparing the versions' JSON.
    let ties: Vec<Vec<u8>> = versions(&mut r, &base)
        .into_iter()
        .map(|mut e| {
            e.stamps.clear();
            e.updated_at = 1_700_000_000;
            write(&e)
        })
        .collect();
    let twice: Vec<Vec<u8>> = ["b", "a"]
        .iter()
        .map(|id| write(&Entry { id: id.to_string(), password: "same".into(), ..login(&mut r, id, 300) }))
        .collect();
    let mut twice = Case::new("combine", twice);
    twice.domains = domains_of(&twice.docs);

    let cases = [
        ("entry: one login read and written", Case::new("entry", vec![apart[0].clone()])),
        ("versions: 6 of a login, edits apart", Case::new("versions", apart)),
        ("versions: 6 with 20 KB of notes", Case::new("versions", long_apart)),
        ("versions: 6 without change times, all ties", Case::new("versions", ties)),
        ("combine: a login added twice", twice),
    ];
    let blood = Blood::load_or_skip();
    let per_call = |t: Timing| {
        let us = |ns: u64| ns as f64 / CALLS as f64 / 1_000.0;
        (us(t.median_ns), us(t.fastest_ns))
    };
    let clock = |m: &dyn Merge, c: &Case| {
        per_call(time(5, RUNS, || {
            for _ in 0..CALLS {
                std::hint::black_box(run(m, c));
            }
        }))
    };
    println!("microseconds a call, median (fastest) of {RUNS} runs of {CALLS} calls\n");
    println!("| case | input bytes | Rust | Blood | ratio of medians (of fastest) |\n|---|---|---|---|---|");
    for (name, c) in &cases {
        let bytes: usize = c.docs.iter().map(Vec::len).sum();
        let want = run(&CSeam, c);
        assert!(want.is_some());
        let (rm, rf) = clock(&CSeam, c);
        let Some(b) = &blood else {
            println!("| {name} | {bytes} | {rm:.2} ({rf:.2}) | not built | |");
            continue;
        };
        assert!(run(b, c) == want && b.take_trap().is_none(), "{name}: a different answer");
        let (bm, bf) = clock(b, c);
        println!(
            "| {name} | {bytes} | {rm:.2} ({rf:.2}) | {bm:.2} ({bf:.2}) | {:.2} ({:.2}) |",
            bm / rm,
            bf / rf
        );
    }
}
