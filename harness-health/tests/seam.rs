//! The header's return codes, on both sides.

use vb_health::CSeam;
use vb_kit::{VB_NONE, VB_TOO_SMALL};

fn check(s: &CSeam) {
    let f = s.symbols().breach_prefix;
    let mut out = [0xAAu8; 8];
    let p = b"password";
    unsafe {
        assert_eq!(f(p.as_ptr(), p.len(), out.as_mut_ptr(), 4), VB_TOO_SMALL);
        assert_eq!(out, [0xAA; 8], "nothing written");
        assert_eq!(
            f(p.as_ptr(), p.len(), out.as_mut_ptr(), 5),
            5,
            "an exact fit"
        );
        assert_eq!(&out, b"5BAA6\xAA\xAA\xAA");
        assert_eq!(
            f(std::ptr::null(), 0, out.as_mut_ptr(), 5),
            5,
            "null and 0 is empty"
        );
        assert_eq!(&out[..5], b"DA39A");
        // No result wins over too small.
        assert_eq!(f(b"\xFF".as_ptr(), 1, out.as_mut_ptr(), 0), VB_NONE);
    }
    assert!(s.take_trap().is_none());
}

#[test]
fn return_codes() {
    check(&CSeam::reference());
    if let Some(b) = CSeam::blood() {
        check(&b);
    }
}
