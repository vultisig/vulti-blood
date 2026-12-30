//! The Rust reference behind the C symbols of seam/merge.h, and
//! [`CSeam`], which calls them as any C caller would.

use crate::reference::RustRef;
use crate::Merge;
use vb_kit::{call_out, slice, write_out, VB_NONE};

/// # Safety
/// As seam/merge.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vb_merge_entry(a: *const u8, an: usize, out: *mut u8, cap: usize) -> i32 {
    let Some(a) = slice(a, an) else { return VB_NONE };
    write_out(RustRef.entry(a).as_deref(), out, cap)
}

macro_rules! two {
    ($name:ident, $op:ident) => {
        /// # Safety
        /// As seam/merge.h says: valid pointers for their lengths.
        #[no_mangle]
        pub unsafe extern "C" fn $name(
            a: *const u8,
            an: usize,
            b: *const u8,
            bn: usize,
            out: *mut u8,
            cap: usize,
        ) -> i32 {
            let (Some(a), Some(b)) = (slice(a, an), slice(b, bn)) else {
                return VB_NONE;
            };
            write_out(RustRef.$op(a, b).as_deref(), out, cap)
        }
    };
}

two!(vb_merge_stamp, stamp);
two!(vb_merge_stamped, stamped);
two!(vb_merge_combine, combine);

/// # Safety
/// As seam/merge.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vb_merge_compact(
    a: *const u8,
    an: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    let Some(a) = slice(a, an) else { return VB_NONE };
    write_out(RustRef.compact(a).as_deref(), out, cap)
}

/// # Safety
/// As seam/merge.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vb_merge_versions(
    a: *const u8,
    an: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    let Some(a) = slice(a, an) else { return VB_NONE };
    write_out(RustRef.versions(a).as_deref(), out, cap)
}

// ------------------------------------------------------- the caller's side

pub type Fn1 = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
pub type Fn2 = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;

/// The reference through its own C exports.
pub struct CSeam;

fn one(f: Fn1, a: &[u8]) -> Option<Vec<u8>> {
    call_out(|p, cap| unsafe { f(a.as_ptr(), a.len(), p, cap) }).into_bytes()
}

fn two(f: Fn2, a: &[u8], b: &[u8]) -> Option<Vec<u8>> {
    call_out(|p, cap| unsafe { f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), p, cap) }).into_bytes()
}

impl Merge for CSeam {
    fn entry(&self, entry: &[u8]) -> Option<Vec<u8>> {
        one(vb_merge_entry, entry)
    }
    fn stamp(&self, entry: &[u8], field: &[u8]) -> Option<Vec<u8>> {
        two(vb_merge_stamp, entry, field)
    }
    fn compact(&self, entry: &[u8]) -> Option<Vec<u8>> {
        one(vb_merge_compact, entry)
    }
    fn stamped(&self, entry: &[u8], previous: &[u8]) -> Option<Vec<u8>> {
        two(vb_merge_stamped, entry, previous)
    }
    fn versions(&self, versions: &[u8]) -> Option<Vec<u8>> {
        one(vb_merge_versions, versions)
    }
    fn combine(&self, logins: &[u8], domains: &[u8]) -> Option<Vec<u8>> {
        two(vb_merge_combine, logins, domains)
    }
}
