//! The Rust reference behind the C symbols of seam/csv.h, and its caller.

use crate::{blood::Op, reference, Answer, Csv};

/// # Safety
/// As seam/csv.h: `entries` valid for `entries_len` bytes, `out` for
/// `out_cap`, not overlapping.
#[no_mangle]
pub unsafe extern "C" fn vb_csv_logins_csv(
    entries: *const u8,
    entries_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    run(0, entries, entries_len, out, out_cap)
}

/// # Safety
/// As [`vb_csv_logins_csv`].
#[no_mangle]
pub unsafe extern "C" fn vb_csv_export_logins(
    entries: *const u8,
    entries_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    run(1, entries, entries_len, out, out_cap)
}

unsafe fn run(op: usize, entries: *const u8, len: usize, out: *mut u8, cap: usize) -> i32 {
    let Some(entries) = vb_kit::slice(entries, len) else {
        return vb_kit::VB_NONE;
    };
    vb_kit::write_out(reference(op, entries).as_deref(), out, cap)
}

pub const EXPORTS: [Op; 2] = [vb_csv_logins_csv, vb_csv_export_logins];

/// The reference through its own C exports.
pub struct CSeam;

impl Csv for CSeam {
    fn name(&self) -> &str {
        "reference through C"
    }
    fn call(&self, op: usize, e: &[u8]) -> Answer {
        let f = EXPORTS[op];
        let out = vb_kit::call_out(|out, cap| unsafe { f(e.as_ptr(), e.len(), out, cap) });
        (out.into_bytes(), None)
    }
}
