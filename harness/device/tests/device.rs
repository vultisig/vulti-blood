//! The parity tests of the device seam. The Blood ones fail when
//! its library is not built.

use vb_device::{b, frame, key, open, own, view, MODULE};
use vb_kit::Rng;
use vc_kit::{Arg, Case, Secret};

#[test]
fn vectors() {
    MODULE.check_vectors();
}

#[test]
fn random_cases() {
    MODULE.check_random();
}

const LOGIN: &str = r#"{"id":"a","host":"bank.com","username":"u","password":"p","notes":"","quick":true,"updated_at":9,"alt_hosts":["bank.org"]}"#;

#[test]
fn too_little_room_is_said_so() {
    let cases = [
        Case::seeded("seal", b"s", vec![b(own(1, false)), b(b"plain")]),
        open(1, b"plain", b"s"),
        view(&[LOGIN.into()], b""),
        Case::new("changed_since", vec![b(frame(&[LOGIN.into()])), Arg::N(1), b([0; 4])]),
    ];
    MODULE.check_room(&cases, &[]);
}

/// What one side seals from the system's random bytes the other opens.
#[test]
fn each_side_opens_what_the_other_seals() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let mut r = Rng::new(2);
    let mut opened = [0; 2];
    for i in 0..300u32 {
        let k = (i % 40) as u8;
        let len = r.below(3000) as usize;
        let plain = r.bytes(len);
        for (way, (from, to)) in [(&blood, &rust), (&rust, &blood)].into_iter().enumerate() {
            let c = Case::new("seal", vec![b(own(k, i % 2 == 0)), b(&plain)]);
            let s = MODULE.answer(from, &c).unwrap();
            assert_ne!(MODULE.answer(from, &c).unwrap(), s, "case {i}: the same bytes twice");
            let c = Case::new("open", vec![Arg::Dev(key(k)), b(own(k, i % 3 == 0)), b(&s[1..])]);
            assert_eq!(MODULE.answer(to, &c).unwrap(), [&[0], &plain[..]].concat(), "case {i}");
            opened[way] += 1;
        }
    }
    println!("interoperability, device: Rust opened {} of Blood's, Blood {} of Rust's", opened[0], opened[1]);
}

/// Entries are read from bytes (`from_slice`): one with a text that is no
/// UTF-8 is read when that text is in a member no version knows, and then
/// without it; else the list is refused.
#[test]
fn entries_that_are_not_utf8() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let mut r = Rng::new(5);
    let (mut read, mut refused, mut differ) = (0, 0, 0);
    for _ in 0..20_000 {
        let mut doc = LOGIN.as_bytes().to_vec();
        vb_kit::ill_formed(&mut r, &mut doc);
        let docs = [LOGIN.into(), doc];
        for c in [view(&docs, b""), Case::new("changed_since", vec![b(frame(&docs)), Arg::N(1), b([0; 4])])] {
            let want = MODULE.answer(&rust, &c);
            if want.is_some() { read += 1 } else { refused += 1 }
            differ += (MODULE.answer(&blood, &c) != want) as u32;
            assert!(blood.take_trap().is_none());
        }
    }
    println!("ill-formed entries, device: {read} read, {refused} refused, {differ} differ");
    assert!(read > 5000 && refused > 5000);
    assert_eq!(differ, 0);
}

/// A host the caller gave no domain for: no result, and no trap.
#[test]
fn a_domain_that_is_not_there() {
    let Some(blood) = MODULE.blood() else { return };
    let c = Case::new("quick_view", vec![b(frame(&[LOGIN.into(), LOGIN.into()])), b([0; 4])]);
    assert_eq!(MODULE.answer(&blood, &c), None);
    assert!(blood.take_trap().is_none());
}

/// An entry's secrets, those a package carries and those it leaves out, once
/// the caller has wiped its own buffers.
#[test]
#[cfg(any(target_os = "macos", target_os = "linux"))]
fn no_secret_is_left_in_memory() {
    let out = std::path::Path::new(env!("CARGO_TARGET_TMPDIR"));
    let mut left = Vec::new();
    let plain = vc_kit::secret(300, 1).into_bytes();
    let secrets = [("package", Secret::Known(plain.clone()))];
    left.extend(MODULE.leaks(out, "seal", &Case::seeded("seal", b"w", vec![b(own(1, false)), b(&plain)]), &secrets));
    left.extend(MODULE.leaks(out, "open", &open(1, &plain, b"w"), &secrets));

    let names = ["password", "notes", "code", "past", "field", "file key", "passkey", "private field"];
    // Short enough to lie in a `str` itself and long; with escapes, too.
    for (what, n, escape) in [("short", 16, ""), ("long", 60, ""), ("escaped", 16, "\\n\\u00e9\\\""), ("long-escaped", 60, "\\t\\ud83d\\uDE00")] {
        let s: Vec<String> = (0..names.len()).map(|i| vc_kit::secret(n, 10 + i as u64)).collect();
        let hex: String = s[6].bytes().map(|b| format!("{b:02x}")).collect();
        let w = |i: usize| format!("{escape}{}{escape}", s[i]);
        let login = format!(
            r#"{{"id":"a","host":"bank.com","username":"u","password":"{}","notes":"{}","quick":true,"updated_at":9,"alt_hosts":["bank.org"],
            "totp":{{"secret":"{}","issuer":"","account":"","digits":6,"period":30,"piece":1}},
            "password_history":[{{"password":"{}","replaced_at":1}}],
            "file":{{"label":"l","name":"n","mime":"","size":1,"blob":"b","key":"{}"}},
            "passkey":{{"rp_id":"bank.com","credential_id":"01","user_handle":"02","user_name":"u","private_key":"{hex}"}}}}"#,
            w(0), w(1), w(2), w(3), w(5)
        );
        let item = |kind: &str, field: &str| {
            format!(
                r#"{{"id":"b","host":"","username":"","password":"","notes":"{}","quick":false,"updated_at":9,
                "item":{{"kind":"{kind}","fields":{{"{field}":"{}","private_key":"{}"}}}}}}"#,
                w(1), w(4), w(7)
            )
        };
        let docs: Vec<Vec<u8>> = [login, item("card", "number"), item("wifi", "password"), item("note", "x"), item("ssh", "public_key")]
            .into_iter()
            .map(String::into_bytes)
            .collect();
        let known = || names.iter().zip(&s).map(|(n, s)| (n.replace(' ', "_"), s.clone())).collect::<Vec<_>>();
        let known = known();
        let mut secrets: Vec<(&str, Secret)> = known.iter().map(|(n, s)| (n.as_str(), Secret::Known(s.as_bytes().to_vec()))).collect();
        secrets.push(("passkey_digits", Secret::Known(hex.into_bytes())));
        left.extend(MODULE.leaks(out, &format!("view-{what}"), &view(&docs, b""), &secrets));
        let count = Case::new("changed_since", vec![b(frame(&docs)), Arg::N(1), b([0; 4])]);
        left.extend(MODULE.leaks(out, &format!("count-{what}"), &count, &secrets));
        // The last entry is refused after the rest have been read.
        let mut broken = docs.clone();
        broken.push(b"{}".to_vec());
        let mut c = view(&docs, b"");
        c.args[0] = b(frame(&broken));
        left.extend(MODULE.leaks(out, &format!("refused-{what}"), &c, &secrets));
        // A host without a domain, found out after the first was copied.
        let c = Case::new("quick_view", vec![b(frame(&[docs[1].clone(), docs[0].clone()])), b([0; 4])]);
        left.extend(MODULE.leaks(out, &format!("no-domain-{what}"), &c, &secrets));
    }
    // Many items with short texts, titles and field names among them: a text
    // of up to 23 bytes that Blood clones lies in the value itself, and a value
    // that is moved leaves it behind.
    let s: Vec<String> = (0..4).map(|i| vc_kit::secret(16, 30 + i as u64)).collect();
    let docs: Vec<Vec<u8>> = (0..60)
        .map(|i| {
            let (kind, field) = [("wifi", "password"), ("card", "number"), ("identity", "name")][i % 3];
            format!(
                r#"{{"id":"{i}","host":"","username":"","password":"{}","notes":"","quick":false,"updated_at":9,
                "item":{{"kind":"{kind}","title":"{}","fields":{{"{field}":"{}","{}":"1"}}}}}}"#,
                s[0], s[1], s[2], s[3]
            )
            .into_bytes()
        })
        .collect();
    let secrets: Vec<(&str, Secret)> =
        ["password", "title", "field", "field_name"].into_iter().zip(&s).map(|(n, s)| (n, Secret::Known(s.as_bytes().to_vec()))).collect();
    left.extend(MODULE.leaks(out, "view-many-items", &view(&docs, b""), &secrets));
    assert!(left.is_empty(), "left in memory:\n{}", left.join("\n"));
}
