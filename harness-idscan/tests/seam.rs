//! The header's return codes, on the reference's exports and the Blood
//! library's.

use vb_idscan::{frame_lines, gen, seam_c, BloodSeam, Idscan, OneFn, RustRef};
use vb_kit::{VB_NONE, VB_TOO_SMALL};

fn codes(f: OneFn) {
    let lines = frame_lines(&gen::TD3);
    let want = RustRef.mrz(&lines).into_bytes().unwrap();
    let mut out = vec![0xAAu8; want.len()];
    let null = std::ptr::null_mut();
    unsafe {
        assert_eq!(f(lines.as_ptr(), lines.len(), out.as_mut_ptr(), out.len() - 1), VB_TOO_SMALL);
        assert!(out.iter().all(|&b| b == 0xAA), "nothing is written");
        assert_eq!(f(lines.as_ptr(), lines.len(), null, 0), VB_TOO_SMALL);
        // An exact fit is enough.
        assert_eq!(f(lines.as_ptr(), lines.len(), out.as_mut_ptr(), out.len()), want.len() as i32);
        assert_eq!(out, want);
        // No result is VB_NONE whatever the buffer.
        assert_eq!(f(std::ptr::null(), 0, null, 0), VB_NONE);
        let none = frame_lines(&["x"]);
        assert_eq!(f(none.as_ptr(), none.len(), null, 0), VB_NONE);
    }
}

#[test]
fn return_codes() {
    codes(seam_c::vb_idscan_mrz);
    if let Some(b) = BloodSeam::load_or_skip() {
        codes(b.mrz);
        assert_eq!(b.lib.take_trap(), None);
    }
}
