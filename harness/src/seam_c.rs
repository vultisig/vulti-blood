//! The C side of the seam (seam/usage.h): the Rust reference exported
//! under the header's symbols, and [`CSeam`], which calls a library
//! through those symbols. Today both ends are this crate; the Blood
//! library exports the same symbols, so `CSeam` is also how it is called.

use crate::usage::{RustRef, Usage};

pub const VB_NONE: i32 = -1;
pub const VB_TOO_SMALL: i32 = -2;

/// A caller's buffer as text. Null with no length is empty; anything that
/// is not UTF-8 is `None`.
///
/// # Safety
/// `p` points to `len` readable bytes, or is null with `len` 0.
unsafe fn text<'a>(p: *const u8, len: usize) -> Option<&'a str> {
    if len == 0 {
        return Some("");
    }
    if p.is_null() {
        return None;
    }
    std::str::from_utf8(std::slice::from_raw_parts(p, len)).ok()
}

/// Writes a result into the caller's buffer.
///
/// # Safety
/// `out` points to `cap` writable bytes, or is null with `cap` 0.
unsafe fn put(r: Option<String>, out: *mut u8, cap: usize) -> i32 {
    let Some(s) = r else { return VB_NONE };
    // A length the i32 result cannot carry has no buffer large enough.
    if s.len() > cap || s.len() > i32::MAX as usize {
        return VB_TOO_SMALL;
    }
    if !s.is_empty() {
        std::ptr::copy_nonoverlapping(s.as_ptr(), out, s.len());
    }
    s.len() as i32
}

/// # Safety
/// Each pointer and its length describe a valid buffer (seam/usage.h).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_usage_add(
    prev: *const u8,
    prev_len: usize,
    own: *const u8,
    own_len: usize,
    now: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(prev), Some(own)) = (text(prev, prev_len), text(own, own_len)) else {
        return VB_NONE;
    };
    put(RustRef.add(prev, own, now), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer (seam/usage.h).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_usage_entry(
    records: *const u8,
    records_len: usize,
    id: *const u8,
    id_len: usize,
    now: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(records), Some(id)) = (text(records, records_len), text(id, id_len)) else {
        return VB_NONE;
    };
    put(RustRef.entry(records, id, now), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer (seam/usage.h).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_usage_summary(
    records: *const u8,
    records_len: usize,
    now: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let Some(records) = text(records, records_len) else {
        return VB_NONE;
    };
    put(RustRef.summary(records, now), out, out_cap)
}

/// The seam called through its C symbols, whichever library they resolve
/// to.
pub struct CSeam;

/// The output buffer's first size; it doubles on `VB_TOO_SMALL`.
const FIRST_CAP: usize = 64 * 1024;
/// Past this a library that keeps asking for more is wrong.
const MAX_CAP: usize = 1 << 30;

thread_local! {
    /// The output buffer, kept between calls at the size it grew to: a
    /// result past the first size costs its retries once, not every call
    /// (a retry runs the whole operation again, which is not the seam's
    /// own cost and would spoil the timings).
    static OUT: std::cell::RefCell<Vec<u8>> = std::cell::RefCell::new(vec![0u8; FIRST_CAP]);
}

fn call(f: impl Fn(*mut u8, usize) -> i32) -> Option<String> {
    OUT.with(|out| {
        let mut buf = out.borrow_mut();
        loop {
            let cap = buf.len();
            let n = f(buf.as_mut_ptr(), cap);
            if n >= 0 {
                return String::from_utf8(buf[..n as usize].to_vec()).ok();
            }
            if n != VB_TOO_SMALL || cap >= MAX_CAP {
                return None;
            }
            buf.resize(cap * 2, 0);
        }
    })
}

impl Usage for CSeam {
    fn add(&self, prev: &str, own: &str, now: u64) -> Option<String> {
        call(|out, cap| unsafe {
            vb_usage_add(prev.as_ptr(), prev.len(), own.as_ptr(), own.len(), now, out, cap)
        })
    }

    fn entry(&self, records: &str, id: &str, now: u64) -> Option<String> {
        call(|out, cap| unsafe {
            vb_usage_entry(records.as_ptr(), records.len(), id.as_ptr(), id.len(), now, out, cap)
        })
    }

    fn summary(&self, records: &str, now: u64) -> Option<String> {
        call(|out, cap| unsafe {
            vb_usage_summary(records.as_ptr(), records.len(), now, out, cap)
        })
    }
}
