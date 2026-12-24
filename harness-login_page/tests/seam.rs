//! The seam's own rules (seam/login_page.h), on both sides: an exact fit
//! succeeds, one byte less is VB_TOO_SMALL with nothing written, VB_NONE
//! wins, and an empty input may be a null pointer.

use vb_login_page::{blood::TwoFn, seam_c, BloodSeam};

fn rules(f: TwoFn, name: &str) {
    let call = |a: &[u8], b: &[u8], out: &mut [u8]| unsafe {
        f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), out.as_mut_ptr(), out.len())
    };
    let (url, site) = (&b"https://a.com/x"[..], &b"b.com"[..]);
    let mut out = [9u8; 16];
    assert_eq!(call(url, site, &mut out), 16, "{name}");
    assert_eq!(&out, b"\x01https://a.com/x", "{name}");
    let mut out = [9u8; 15];
    assert_eq!(call(url, site, &mut out), -2, "{name}");
    assert_eq!(out, [9u8; 15], "{name}");
    assert_eq!(call(b"nonsense", site, &mut [9u8; 1]), 1, "{name}");
    assert_eq!(call(b"nonsense", site, &mut []), -2, "{name}");
    assert_eq!(call(b"\xff", site, &mut []), -1, "{name}");
    let mut out = [9u8; 4];
    let n = unsafe { f(std::ptr::null(), 0, std::ptr::null(), 0, out.as_mut_ptr(), 4) };
    assert_eq!((n, out), (1, [0, 9, 9, 9]), "{name}");
}

#[test]
fn the_reference_keeps_the_rules() {
    rules(seam_c::vb_login_page_normalize, "Rust");
}

#[test]
fn blood_keeps_the_rules() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    blood.lib.enter_thread();
    rules(blood.normalize, "Blood");
    assert_eq!(blood.lib.take_trap(), None);
}
