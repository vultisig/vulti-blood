//! The Rust reference behind the C symbol of seam/csv.h, and its caller.

use crate::{reference, Answer, Csv};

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
    let Some(entries) = vb_kit::slice(entries, entries_len) else {
        return vb_kit::VB_NONE;
    };
    vb_kit::write_out(reference(entries).as_deref(), out, out_cap)
}

/// The reference through its own C export.
pub struct CSeam;

impl Csv for CSeam {
    fn name(&self) -> &str {
        "reference through C"
    }
    fn logins_csv(&self, e: &[u8]) -> Answer {
        let out = vb_kit::call_out(|out, cap| unsafe {
            vb_csv_logins_csv(e.as_ptr(), e.len(), out, cap)
        });
        (out.into_bytes(), None)
    }
}
