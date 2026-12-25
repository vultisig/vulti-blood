//! The parity tests of the totp seam. The Blood ones fail when
//! its library is not built.

use vb_kit::{Rng, Tally};
use vb_totp::gen::{self, Case};
use vb_totp::{CSeam, Ops, RustRef};

fn vectors() -> Vec<(Case, Option<Vec<u8>>)> {
    let text = std::fs::read_to_string(vb_kit::repo_root().join("vectors/totp.txt")).unwrap();
    let v: Vec<_> = text.lines().map(|l| Case::from_line(l).expect("a vectors line")).collect();
    assert!(v.len() >= 500);
    v
}

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().expect(name))
}

#[test]
fn vectors_are_the_generators() {
    let now: Vec<Case> = gen::cases();
    let kept: Vec<Case> = vectors().into_iter().map(|(c, _)| c).collect();
    assert!(now == kept, "vectors/totp.txt is stale: run the vectors binary");
}

#[test]
fn reference_reproduces_the_vectors() {
    let seam = CSeam::reference();
    let mut t = Tally::new();
    for (i, (c, want)) in vectors().iter().enumerate() {
        t.case(c.op(), i, want.as_deref(), c.run(&RustRef).as_deref(), None);
        t.case(c.op(), i, want.as_deref(), c.run(&seam).as_deref(), None);
    }
    t.assert_clean();
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = CSeam::blood() else { return };
    let mut t = Tally::new();
    for (i, (c, want)) in vectors().iter().enumerate() {
        let got = c.run(&blood);
        t.case(c.op(), i, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
    }
    println!("Blood on vectors/totp.txt: {} cases\n{}", t.cases(), t.report());
    t.assert_clean();
}

#[test]
fn blood_matches_on_random_cases() {
    let Some(blood) = CSeam::blood() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5000), env("VB_DIFF_SEED", 0xD1FF));
    let mut r = Rng::new(seed);
    let mut t = Tally::new();
    let mut none = 0;
    for i in 0..n as usize {
        let c = gen::random(&mut r);
        let want = c.run(&RustRef);
        none += want.is_none() as usize;
        let got = c.run(&blood);
        t.case(c.op(), i, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
    }
    println!("Differential, seed {seed}: {n} cases ({none} with no result)\n{}", t.report());
    t.assert_clean();
}

/// VB_TOO_SMALL one byte short, and the exact fit, on both sides.
#[test]
fn a_buffer_too_small_is_said_so() {
    type Op = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
    let uri = b"otpauth://totp/a?secret=MY";
    let want = RustRef.parse_otpauth(uri).unwrap();
    let check = |f: Op| {
        let mut out = vec![0xAAu8; want.len()];
        let n = unsafe { f(uri.as_ptr(), uri.len(), out.as_mut_ptr(), want.len() - 1) };
        assert_eq!(n, vb_kit::VB_TOO_SMALL);
        assert!(out.iter().all(|&b| b == 0xAA), "nothing is written");
        let n = unsafe { f(uri.as_ptr(), uri.len(), out.as_mut_ptr(), want.len()) };
        assert_eq!((n as usize, &out), (want.len(), &want));
    };
    check(vb_totp::seam_c::vb_totp_parse_otpauth);
    if let Some(lib) = vb_kit::Lib::load_or_skip("totp") {
        lib.enter_thread();
        check(unsafe { lib.sym("vb_totp_parse_otpauth") }.unwrap());
        assert!(lib.take_trap().is_none());
    }
}

/// Codes just as they are written, which Blood reads a shorter way, and the
/// same with one thing about them changed: a byte, a number, a cut. Read by
/// both and told by what they make.
#[test]
fn blood_reads_written_and_damaged_codes() {
    let Some(blood) = CSeam::blood() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 0xD1FF));
    let mut t = Tally::new();
    let pick = |r: &mut Rng, list: &[&str]| list[r.bytes(1)[0] as usize % list.len()].to_string();
    for i in 0..env("VB_DIFF_CASES", 5000) as usize {
        let mut json = format!(
            r#"{{"secret":"{}","issuer":"{}","account":"{}","digits":{},"period":{},"algorithm":"{}"{}{}{}}}"#,
            pick(&mut r, &["GEZDGNBV", "GEZDGNBVGY3TQOJQ", "", "M", "gezd gnbv", "1"]),
            pick(&mut r, &["", "Bank", "B\u{e4}nk", "a\\\"b", "a:b"]),
            pick(&mut r, &["", "me@example.com", "\\u0041"]),
            pick(&mut r, &["6", "7", "8", "0", "06", "255", "256", "6.0", "-0", "1e0"]),
            pick(&mut r, &["30", "60", "0", "4294967295", "4294967296", "99999999999999999999", "030"]),
            pick(&mut r, &["Sha1", "Sha256", "Sha512", "Sha51", "sha1", "Sha1 "]),
            pick(&mut r, &["", "", r#","piece":0"#, r#","piece":2"#, r#","piece":255"#, r#","piece":256"#, r#","piece":"#, r#","piece":01"#]),
            pick(&mut r, &["", "", r#","alone":true"#, r#","alone":false"#, r#","fixed":true"#]),
            pick(&mut r, &["", "", r#","fixed":true"#, r#","fixed":tru"#, r#","x":1"#, r#","digits":7"#]),
        )
        .into_bytes();
        let b = r.bytes(6);
        let at = u16::from_le_bytes([b[0], b[1]]) as usize % json.len();
        match b[2] % 8 {
            0 => json[at] = b[3],
            1 => json[at] ^= 1 << (b[3] % 7),
            2 => drop(json.remove(at)),
            3 => json.insert(at, b" \"\\0,}"[b[3] as usize % 6]),
            4 => json.truncate(at),
            5 => json.push(b" }x\0"[b[3] as usize % 4]),
            _ => {}
        }
        let key = [7u8; 32];
        for c in [Case::CodeAt(json.clone(), 1_790_000_000), Case::PieceFor(json.clone(), 3, key.to_vec())] {
            t.case(c.op(), i, c.run(&RustRef).as_deref(), c.run(&blood).as_deref(), blood.take_trap().as_ref());
        }
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// The start of a link, which Blood looks at eight bytes at a time: every
/// character of it changed to every other of ASCII, both cases of each, and
/// links cut short there.
#[test]
fn blood_knows_a_link_by_every_character_of_its_start() {
    let Some(blood) = CSeam::blood() else { return };
    let mut t = Tally::new();
    let mut read = 0;
    for link in ["otpauth://totp/a:b?secret=GEZDGNBV", "OTPAUTH://TOTP/a:b?secret=GEZDGNBV"] {
        let mut all: Vec<String> = (0..=link.len()).map(|n| link[..n].to_string()).collect();
        for at in 0..16 {
            all.extend((0..128u8).map(|b| {
                let mut x = link.as_bytes().to_vec();
                x[at] = b;
                String::from_utf8(x).unwrap()
            }));
            all.push(format!("{}\u{e4}{}", &link[..at], &link[at + 1..]));
        }
        for (i, uri) in all.into_iter().enumerate() {
            let c = Case::ParseOtpauth(uri.into());
            let want = c.run(&RustRef);
            read += want.is_some() as usize;
            t.case(c.op(), i, want.as_deref(), c.run(&blood).as_deref(), blood.take_trap().as_ref());
        }
    }
    println!("{read} read\n{}", t.report());
    assert!(read > 0);
    t.assert_clean();
}
