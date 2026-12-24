//! The parity tests of the totp seam. The Blood ones are skipped with a
//! note when its library is not built, unless VB_REQUIRE_BLOOD=1.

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

/// The one known difference, kept here so that it is measured and not
/// remembered: half a surrogate pair written as an escape inside an
/// *unknown* member's value. serde_json skips such a value without looking
/// at its escapes; std.json refuses the document. Nothing Vulti writes has
/// one (serde_json never writes a surrogate escape).
#[test]
fn known_difference_lone_surrogate_in_an_unknown_member() {
    let Some(blood) = CSeam::blood() else { return };
    let t = br#"{"secret":"MY","issuer":"","account":"","digits":6,"period":30,"x":"\ud800"}"#;
    assert_eq!(RustRef.is_owner_marker(t), Some(vec![0]));
    assert_eq!(blood.is_owner_marker(t), None);
    assert!(blood.take_trap().is_none());
}
