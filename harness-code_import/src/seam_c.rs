//! The reference as C functions (seam/code_import.h), and called through
//! them.

use crate::{reference, Case, Seam};
use vb_kit::{call_out, slice, write_out, Out, VB_NONE};

/// # Safety
/// As seam/code_import.h.
#[no_mangle]
pub unsafe extern "C" fn vb_code_import_migration(
    uri: *const u8,
    uri_len: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    let Some(uri) = slice(uri, uri_len) else {
        return VB_NONE;
    };
    write_out(reference::migration(uri).as_deref(), out, cap)
}

/// # Safety
/// As seam/code_import.h.
#[no_mangle]
pub unsafe extern "C" fn vb_code_import_export(
    data: *const u8,
    data_len: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    let Some(data) = slice(data, data_len) else {
        return VB_NONE;
    };
    write_out(Some(&reference::export(data)), out, cap)
}

/// # Safety
/// As seam/code_import.h.
#[no_mangle]
#[allow(clippy::too_many_arguments)]
pub unsafe extern "C" fn vb_code_import_plan(
    entries: *const u8,
    entries_len: usize,
    roots: *const u8,
    roots_len: usize,
    codes: *const u8,
    codes_len: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    let (Some(e), Some(r), Some(c)) = (
        slice(entries, entries_len),
        slice(roots, roots_len),
        slice(codes, codes_len),
    ) else {
        return VB_NONE;
    };
    write_out(reference::place(e, r, c).as_deref(), out, cap)
}

/// The reference through its own C exports.
pub struct CSeam;

impl Seam for CSeam {
    fn call(&self, case: &Case) -> Out {
        call_out(|out, cap| unsafe {
            match case {
                Case::Migration(a) => vb_code_import_migration(a.as_ptr(), a.len(), out, cap),
                Case::Export(a) => vb_code_import_export(a.as_ptr(), a.len(), out, cap),
                Case::Plan(a, b, c) => vb_code_import_plan(
                    a.as_ptr(),
                    a.len(),
                    b.as_ptr(),
                    b.len(),
                    c.as_ptr(),
                    c.len(),
                    out,
                    cap,
                ),
            }
        })
    }
}
