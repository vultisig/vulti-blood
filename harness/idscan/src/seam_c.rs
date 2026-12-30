//! The Rust reference under the header's symbols (seam/idscan.h).

use crate::reference;
use std::panic::{catch_unwind, AssertUnwindSafe};
use vb_kit::{slice, write_out, VB_NONE};

/// The result into the caller's buffer; 0 when the reference panicked.
unsafe fn put(f: impl FnOnce() -> Option<Vec<u8>>, out: *mut u8, cap: usize) -> i32 {
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(r) => write_out(r.as_deref(), out, cap),
        Err(_) => 0,
    }
}

/// # Safety
/// Each pointer and its length describe a valid buffer (seam/idscan.h).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_idscan_mrz(
    lines: *const u8,
    lines_len: usize,
    now: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let Some(lines) = slice(lines, lines_len) else {
        return VB_NONE;
    };
    put(|| reference::mrz(lines, now), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer (seam/idscan.h).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_idscan_aamva(
    text: *const u8,
    text_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let Some(text) = slice(text, text_len) else {
        return VB_NONE;
    };
    put(|| reference::aamva(text), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer (seam/idscan.h).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_idscan_printed(
    front: *const u8,
    front_len: usize,
    back: *const u8,
    back_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(front), Some(back)) = (slice(front, front_len), slice(back, back_len)) else {
        return VB_NONE;
    };
    put(|| reference::printed(front, back), out, out_cap)
}
