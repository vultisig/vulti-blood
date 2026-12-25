//! The parity tests of the share seam. The Blood ones fail when its
//! library is not built.

use vb_kit::Rng;
use vb_share::{a_note, b, key, open, own, random_note, MODULE};
use vc_kit::{Arg, Case, Secret};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_core::PublicKey;

#[test]
fn vectors() {
    MODULE.check_vectors();
}

#[test]
fn random_cases() {
    MODULE.check_random();
}

#[test]
fn too_little_room_is_said_so() {
    let note = a_note("bank.example", "alice", "Mac");
    let seal = Case::seeded("note_seal", b"s", vec![b(own(1, false)), b(&note)]);
    let sealed = MODULE.answer(&MODULE.direct(), &seal).unwrap()[1..].to_vec();
    let cases = [
        Case::seeded("seal", b"s", vec![b(own(1, false)), b(b"plain")]),
        open("open", 1, b"plain", b"s"),
        seal,
        Case::new("note_open", vec![Arg::Dev(key(1)), b(own(1, false)), b(sealed)]),
        Case::new("digest", vec![b([0; 4])]),
    ];
    MODULE.check_room(&cases, &[]);
}

/// What one side seals from the system's random bytes the other opens: plain
/// packages and notes.
#[test]
fn each_side_opens_what_the_other_seals() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let mut r = Rng::new(2);
    let mut opened = [0; 2];
    for i in 0..300u32 {
        let k = (i % 40) as u8;
        let n = random_note(&mut r);
        let note = {
            let mut f = vb_kit::Frame::new();
            f.str(&n.site).str(&n.username).str(&n.kind).str(&n.by).u64(n.at);
            f.into_vec()
        };
        let len = r.below(2000) as usize;
        for (seal, plain) in [("seal", r.bytes(len)), ("note_seal", note)] {
            let open = if seal == "seal" { "open" } else { "note_open" };
            for (way, (from, to)) in [(&blood, &rust), (&rust, &blood)].into_iter().enumerate() {
                let c = Case::new(seal, vec![b(own(k, i % 2 == 0)), b(&plain)]);
                let s = MODULE.answer(from, &c).unwrap();
                assert_ne!(MODULE.answer(from, &c).unwrap(), s, "case {i}: the same bytes twice");
                let c = Case::new(open, vec![Arg::Dev(key(k)), b(own(k, i % 3 == 0)), b(&s[1..])]);
                assert_eq!(MODULE.answer(to, &c).unwrap(), [&[0], &plain[..]].concat(), "case {i}");
                opened[way] += 1;
            }
        }
    }
    println!("interoperability, share: Rust opened {} of Blood's, Blood {} of Rust's", opened[0], opened[1]);
}

/// A note is read from bytes (`from_slice`): one with a text that is no UTF-8
/// is read when that text is in a member no version knows; else it is refused.
#[test]
fn notes_that_are_not_utf8() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let mut r = Rng::new(5);
    let (mut read, mut refused, mut differ) = (0, 0, 0);
    for i in 0..5_000u32 {
        let mut note = br#"{"t":"vulti/unsynced","v":1,"site":"bank.com","username":"al","kind":"add","at":5,"by":"Mac"}"#.to_vec();
        vb_kit::ill_formed(&mut r, &mut note);
        let c = open("note_open", (i % 40) as u8, &note, b"s");
        let want = MODULE.answer(&rust, &c).unwrap();
        if want[0] == 0 { read += 1 } else { refused += 1 }
        differ += (MODULE.answer(&blood, &c).unwrap() != want) as u32;
        assert!(blood.take_trap().is_none());
    }
    println!("ill-formed notes, share: {read} read, {refused} refused, {differ} differ");
    assert!(read > 1000 && refused > 1000);
    assert_eq!(differ, 0);
}

/// Blood hands the hash short parts together, 4096 bytes at most: every way
/// that such a block can end, with the 22 bytes of the label and the 8 of each
/// length in it.
#[test]
fn a_digest_does_not_depend_on_how_its_parts_go_over() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let mut r = Rng::new(6);
    let (mut n, mut differ) = (0, 0);
    let edges = [0, 1, 4079, 4080, 4081, 4087, 4088, 4089, 4096, 9000];
    for first in (0..3).chain(4040..4100) {
        for second in edges {
            for third in [0, 5, 4088, 4089] {
                let mut f = vb_kit::Frame::new();
                f.u32(3);
                [first, second, third].iter().for_each(|k| {
                    f.bytes(&r.bytes(*k));
                });
                let c = Case::new("digest", vec![b(f.into_vec())]);
                n += 1;
                differ += (MODULE.answer(&blood, &c) != MODULE.answer(&rust, &c)) as u32;
                assert!(blood.take_trap().is_none());
            }
        }
    }
    println!("digests at the edges of a block: {n}, {differ} differ");
    assert_eq!(differ, 0);
}

/// What was sealed, and the key's answer, once the caller has wiped its own
/// buffers: neither Blood nor Rust has a copy.
#[test]
#[cfg(any(target_os = "macos", target_os = "linux"))]
fn no_secret_is_left_in_memory() {
    let out = std::path::Path::new(env!("CARGO_TARGET_TMPDIR"));
    // The key's answer for a sealed box is what its maker had, too.
    let x = |sealed: &[u8]| {
        let p = PublicKey::from_sec1_bytes(&sealed[..33]).unwrap();
        SoftwareDeviceKey::from_bytes(key(1)).unwrap().ecdh(&p).unwrap().to_vec()
    };
    let mut left = Vec::new();
    let plain = vc_kit::secret(300, 1).into_bytes();
    let seal = Case::seeded("seal", b"wipe", vec![b(own(1, false)), b(&plain)]);
    let sealed = MODULE.answer(&MODULE.direct(), &seal).unwrap()[1..].to_vec();
    let secrets = |x: Vec<u8>| [("package", Secret::Known(plain.clone())), ("answer", Secret::Known(x))];
    left.extend(MODULE.leaks(out, "seal", &seal, &secrets(x(&sealed))));
    left.extend(MODULE.leaks(out, "open", &open("open", 1, &plain, b"wipe"), &secrets(x(&sealed))));
    // The shared logins themselves.
    let digest = Case::new("digest", vec![b([&[1, 0, 0, 0][..], &300u32.to_le_bytes(), &plain].concat())]);
    left.extend(MODULE.leaks(out, "digest", &digest, &[("login", Secret::Known(plain.clone()))]));
    // Short enough to lie in a `str` itself, long, and with escapes.
    for (what, n, more) in [("short", 16, ""), ("long", 60, ""), ("escaped", 16, "\"\n\u{1}"), ("long-escaped", 60, "\\\t")] {
        let [site, user, by] = [2, 3, 4].map(|s| vc_kit::secret(n, s) + more);
        let secrets = || [&site, &user, &by].map(|s| Secret::Known(s.as_bytes()[..n].to_vec()));
        let named = || ["site", "username", "device"].into_iter().zip(secrets()).collect::<Vec<_>>();
        let seal = Case::seeded("note_seal", b"wipe", vec![b(own(1, false)), b(a_note(&site, &user, &by))]);
        left.extend(MODULE.leaks(out, &format!("note-seal-{what}"), &seal, &named()));
        let sealed = MODULE.answer(&MODULE.direct(), &seal).unwrap()[1..].to_vec();
        let open = Case::new("note_open", vec![Arg::Dev(key(1)), b(own(1, false)), b(sealed)]);
        left.extend(MODULE.leaks(out, &format!("note-open-{what}"), &open, &named()));
        // One of a later version, refused after it is opened.
        let later = format!(r#"{{"t":"vulti/unsynced","v":2,"site":"{}","username":"{}","kind":"","at":1,"by":"{}"}}"#, &site[..n], &user[..n], &by[..n]);
        left.extend(MODULE.leaks(out, &format!("note-refused-{what}"), &vb_share::open("note_open", 1, later.as_bytes(), b"s"), &named()));
    }
    assert!(left.is_empty(), "left in memory:\n{}", left.join("\n"));
}
