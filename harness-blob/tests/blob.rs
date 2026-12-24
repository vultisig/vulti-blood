//! The parity tests of the blob seam. The Blood ones are skipped with a note
//! when its library is not built, unless VB_REQUIRE_BLOOD=1.

use vb_blob::{sealed, MODULE};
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

#[test]
fn too_little_room_is_said_so() {
    let b = |x: &[u8]| Arg::B(x.to_vec());
    let open = sealed(b"plain", b"s");
    let cases = [
        Case::new("folder_path", vec![b(b"a/b")]),
        Case::new("id", vec![b(b"x")]),
        Case::seeded("seal", b"s", vec![b(b"plain")]),
        open,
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
    for i in 0..400 {
        let n = r.below(3000) as usize;
        let plain = r.bytes(n);
        for (way, (from, to)) in [(&blood, &rust), (&rust, &blood)].into_iter().enumerate() {
            let seal = Case::new("seal", vec![Arg::B(plain.clone())]);
            let s = MODULE.answer(from, &seal).unwrap();
            assert_ne!(MODULE.answer(from, &seal).unwrap(), s, "case {i}: the same bytes twice");
            let part = |a: usize, z: usize| Arg::B(s[a..z].to_vec());
            let c = Case::new("open", vec![Arg::N(n as u64), part(1, 65), part(65, 129), part(129, s.len())]);
            assert_eq!(MODULE.answer(to, &c).unwrap(), [&[0], &plain[..]].concat(), "case {i}");
            opened[way] += 1;
        }
    }
    println!("interoperability, blob: Rust opened {} of Blood's, Blood {} of Rust's", opened[0], opened[1]);
}

/// The largest file, and one byte more.
#[test]
fn the_largest_file() {
    let Some(blood) = MODULE.blood() else { return };
    let max = vulti_core::blob::MAX_FILE;
    let seal = Case::seeded("seal", b"large", vec![Arg::B(vec![3; max])]);
    let want = MODULE.answer(&MODULE.direct(), &seal).unwrap();
    assert!(MODULE.answer(&blood, &seal).unwrap() == want, "the largest file seals to other bytes");
    let part = |a: usize, z: usize| Arg::B(want[a..z].to_vec());
    let open = Case::new("open", vec![Arg::N(max as u64), part(1, 65), part(65, 129), part(129, want.len())]);
    assert_eq!(MODULE.answer(&blood, &open).unwrap().len(), 1 + max);
    let over = Case::seeded("seal", b"large", vec![Arg::B(vec![3; max + 1])]);
    assert_eq!(MODULE.answer(&blood, &over), Some(vec![6]));
    // A blob past the largest, under its own id.
    let blob = vec![0; max + 41];
    let id = vulti_core::blob::blob_id(&blob).into_bytes();
    let over = Case::new("open", vec![Arg::N(max as u64 + 1), Arg::B(id), Arg::B(vec![b'0'; 64]), Arg::B(blob)]);
    assert_eq!(MODULE.answer(&blood, &over), Some(vec![2]));
    assert_eq!(MODULE.answer(&MODULE.direct(), &over), Some(vec![2]));
}

/// The file, its key and the key's digits, once the caller has wiped its own
/// buffers: neither Blood nor Rust has a copy.
#[test]
#[cfg(target_os = "macos")]
fn no_secret_is_left_in_memory() {
    let out = std::path::Path::new(env!("CARGO_TARGET_TMPDIR"));
    let plain = vc_kit::secret(300, 1).into_bytes();
    let seal = Case::seeded("seal", b"wipe", vec![Arg::B(plain.clone())]);
    let mut left =
        MODULE.leaks(out, "seal", &seal, &[("file", Secret::Known(plain.clone())), ("digits", Secret::Out(65, 64)), ("key", Secret::HexOut(65, 64))]);
    let open = sealed(&plain, b"wipe");
    let digits = open.args[2].bytes().to_vec();
    let key = |d: &[u8]| d.chunks(2).map(|p| u8::from_str_radix(std::str::from_utf8(p).unwrap(), 16).unwrap()).collect::<Vec<_>>();
    let secrets = || [("file", Secret::Known(plain.clone())), ("digits", Secret::Known(digits.clone())), ("key", Secret::Known(key(&digits)))];
    left.extend(MODULE.leaks(out, "open", &open, &secrets()));
    let mut other = open.clone();
    other.args[0] = Arg::N(1);
    left.extend(MODULE.leaks(out, "open-refused", &other, &secrets()));
    assert!(left.is_empty(), "left in memory:\n{}", left.join("\n"));
}
