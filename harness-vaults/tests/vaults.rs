//! The parity tests of the vaults seam. The Blood ones are skipped with a
//! note when its library is not built, unless VB_REQUIRE_BLOOD=1.

use vb_kit::Rng;
use vb_vaults::{b, derive, dev, release, MODULE};
use vc_kit::{Arg, Case, Seam, Secret};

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
    let key = Arg::Key([9; 32]);
    let blood = MODULE.blood();
    let Some(blood) = &blood else { return };
    let seal = Case::seeded("seal", b"s", vec![key.clone(), b([b'a'; 64]), b(b"state")]);
    let blob = MODULE.answer(blood, &seal).unwrap()[1..].to_vec();
    let cases = [
        Case::new("normalize", vec![b("main")]),
        seal,
        Case::new("open", vec![key, b([b'a'; 64]), b(blob)]),
        Case::seeded("decoy", b"s", vec![]),
        Case::new("qr", vec![b("OFFER"), b("main")]),
        Case::new("qr_route", vec![b("OFFER"), b("main"), b("host:1")]),
        Case::new("split_qr", vec![b("OFFER.6D61696E.ME")]),
    ];
    MODULE.check_room(&cases, &["open", "decoy"]);
}

/// Each character there is, alone and beside a capital sigma, whose lower
/// case depends on what stands around it.
#[test]
fn every_character_is_normalised_as_rust_does() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let (mut n, mut wrong) = (0, Vec::new());
    for c in (0..=0x10FFFF).filter_map(char::from_u32) {
        for s in [format!("{c}"), format!("x{c}y"), format!("a{c}Σ"), format!("{c}Σ"), format!("aΣ{c}"), format!("aΣ{c}b")] {
            let case = Case::new("normalize", vec![b(s)]);
            n += 1;
            if MODULE.answer(&blood, &case) != MODULE.answer(&rust, &case) {
                wrong.push(c);
            }
        }
    }
    assert!(blood.take_trap().is_none());
    println!("every character: {n} names, {} differ", wrong.len());
    assert!(wrong.is_empty(), "{:?}", &wrong[..wrong.len().min(20)]);
}

/// What one side seals from the system's random bytes the other opens, each
/// with the slot it derived itself.
#[test]
fn each_side_opens_what_the_other_seals() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let mut r = Rng::new(2);
    let mut opened = [0; 2];
    for i in 0..300u32 {
        let n = r.below(9000) as usize;
        let plain = r.bytes(n);
        let name = if i % 5 == 0 { Arg::N(0) } else { b(format!("Vault {i}")) };
        for (way, (from, to)) in [(&blood, &rust), (&rust, &blood)].into_iter().enumerate() {
            let c = Case::new("seal", vec![dev((i % 40) as u8), name.clone(), b(&plain)]);
            let s = MODULE.answer(from, &c).unwrap();
            assert_ne!(MODULE.answer(from, &c).unwrap(), s, "case {i}: the same bytes twice");
            let c = Case::new("open", vec![dev((i % 40) as u8), name.clone(), b(&s[1..])]);
            assert_eq!(MODULE.answer(to, &c).unwrap(), [&[0], &plain[..]].concat(), "case {i}");
            opened[way] += 1;
        }
    }
    println!("interoperability, vaults: Rust opened {} of Blood's, Blood {} of Rust's", opened[0], opened[1]);
}

/// Decoys from the system's bytes have the lengths of real slots.
#[test]
fn decoys_have_the_shape_of_slots() {
    let Some(blood) = MODULE.blood() else { return };
    let mut sizes = std::collections::BTreeSet::new();
    let mut tags = std::collections::HashSet::new();
    for _ in 0..500 {
        let d = MODULE.answer(&blood, &Case::new("decoy", vec![])).unwrap();
        let blob = d.len() - 65;
        assert_eq!((blob - 40) % 4096, 0);
        assert!((1..=32).contains(&((blob - 40) / 4096)));
        sizes.insert(blob);
        assert!(tags.insert(d[1..65].to_vec()));
    }
    assert!(sizes.len() > 10);
}

/// Plaintexts no version writes, under the slot's own key: a length that is
/// not there, or says more than there is.
#[test]
fn a_damaged_state_is_refused_alike() {
    let Some(blood) = MODULE.blood() else { return };
    let rust = MODULE.direct();
    let Seam::Blood { crypto, .. } = &blood else { unreachable!() };
    let (tag, key) = derive(&blood, &dev(0), &b("main")).unwrap();
    let mut seen = std::collections::BTreeSet::new();
    let long = [&9u32.to_be_bytes()[..], &[1; 12]].concat();
    let plains = [&[][..], &[0], &[0; 3], &[0; 4], &[0, 0, 0, 1], &[0, 0, 0, 1, 7], &[255; 4], &[255; 9], &long];
    for p in plains {
        let mut blob = vec![0u8; p.len() + 40];
        let words = [key, tag.as_ptr() as u64, 64, p.as_ptr() as u64, p.len() as u64, blob.as_mut_ptr() as u64, blob.len() as u64];
        assert_eq!(crypto.call("vc_xchacha_seal", &words), blob.len() as i64);
        let c = Case::new("open", vec![dev(0), b("main"), b(&blob)]);
        let want = MODULE.answer(&rust, &c);
        assert_eq!(MODULE.answer(&blood, &c), want);
        assert!(blood.take_trap().is_none());
        seen.insert(want.unwrap()[0]);
    }
    release(&blood, key);
    assert_eq!(seen.into_iter().collect::<Vec<_>>(), [0, 1]);
}

/// The vault's state and its slot's key, once the caller has wiped its own
/// buffers and released the key: neither Blood nor Rust has a copy.
#[test]
#[cfg(target_os = "macos")]
fn no_secret_is_left_in_memory() {
    let Some(blood) = MODULE.blood() else { return };
    let out = std::path::Path::new(env!("CARGO_TARGET_TMPDIR"));
    let state = vc_kit::secret(400, 1).into_bytes();
    let key: [u8; 32] = vc_kit::secret(32, 2).into_bytes().try_into().unwrap();
    let secrets = || [("state", Secret::Known(state.clone())), ("key", Secret::Known(key.to_vec()))];
    let mut left = Vec::new();
    let seal = Case::seeded("seal", b"wipe", vec![Arg::Key(key), b([b'a'; 64]), b(&state)]);
    left.extend(MODULE.leaks(out, "seal", &seal, &secrets()));
    let blob = MODULE.answer(&blood, &seal).unwrap()[1..].to_vec();
    let open = Case::new("open", vec![Arg::Key(key), b([b'a'; 64]), b(&blob)]);
    left.extend(MODULE.leaks(out, "open", &open, &secrets()));
    let refused = Case::new("open", vec![Arg::Key(key), b([b'b'; 64]), b(&blob)]);
    left.extend(MODULE.leaks(out, "open-refused", &refused, &secrets()));
    assert!(left.is_empty(), "left in memory:\n{}", left.join("\n"));
}
