//! The reference under the seam's C symbols (seam/picture_key.h).
//!
//! # Safety
//! For every function: each pointer and its length describe a valid
//! buffer, and `out` overlaps no input.
#![allow(clippy::missing_safety_doc, clippy::too_many_arguments)]

use crate::ops;
use vb_kit::{slice, VB_NONE};

unsafe fn output<'a>(out: *mut u8, cap: usize) -> &'a mut [u8] {
    if cap == 0 || out.is_null() {
        return &mut [];
    }
    std::slice::from_raw_parts_mut(out, cap)
}

macro_rules! arg {
    ($p:ident, $n:ident) => {
        match slice($p, $n) {
            Some(s) => s,
            None => return VB_NONE,
        }
    };
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_embed(a: *const u8, a_len: usize, b: u64, c: u64, d: *const u8, d_len: usize, e: *const u8, e_len: usize, f: *const u8, f_len: usize, g: u64, out: *mut u8, cap: usize) -> i32 {
    ops::embed(arg!(a, a_len), b, c, arg!(d, d_len), arg!(e, e_len), arg!(f, f_len), g, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_read(a: *const u8, a_len: usize, b: u64, c: u64, d: *const u8, d_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::read(arg!(a, a_len), b, c, arg!(d, d_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_read_gray(a: *const u8, a_len: usize, b: *const u8, b_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::read_gray(arg!(a, a_len), arg!(b, b_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_find(a: *const u8, a_len: usize, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::find(arg!(a, a_len), b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_to_side(a: *const u8, a_len: usize, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::to_side(arg!(a, a_len), b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_format(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::format(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_key_of(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::key_of(arg!(a, a_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_layout(a: u64, out: *mut u8, cap: usize) -> i32 {
    ops::layout(a, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_tile(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::tile(arg!(a, a_len), b, arg!(c, c_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_constants(out: *mut u8, cap: usize) -> i32 {
    ops::constants(output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_autocorr(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::autocorr(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_lattices(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::lattices(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_orient(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::orient(arg!(a, a_len), b, arg!(c, c_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_grow(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, d: u64, e: u64, out: *mut u8, cap: usize) -> i32 {
    ops::grow(arg!(a, a_len), b, arg!(c, c_len), d, e, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_soft(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, d: u64, e: u64, f: u64, out: *mut u8, cap: usize) -> i32 {
    ops::soft(arg!(a, a_len), b, arg!(c, c_len), d, e, f, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_decode(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, d: u64, e: u64, f: u64, out: *mut u8, cap: usize) -> i32 {
    ops::decode(arg!(a, a_len), b, arg!(c, c_len), d, e, f, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_fold(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, d: *const u8, d_len: usize, e: *const u8, e_len: usize, f: *const u8, f_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::fold(arg!(a, a_len), b, arg!(c, c_len), arg!(d, d_len), arg!(e, e_len), arg!(f, f_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_locate(a: *const u8, a_len: usize, b: *const u8, b_len: usize, c: u64, d: u64, out: *mut u8, cap: usize) -> i32 {
    ops::locate(arg!(a, a_len), arg!(b, b_len), c, d, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_equalize(a: *const u8, a_len: usize, b: *const u8, b_len: usize, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::equalize(arg!(a, a_len), arg!(b, b_len), c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_homog(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::homog(arg!(a, a_len), b, arg!(c, c_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_range(a: *const u8, a_len: usize, b: u64, c: u64, d: u64, out: *mut u8, cap: usize) -> i32 {
    ops::range(arg!(a, a_len), b, c, d, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_math(a: u64, b: *const u8, b_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::math(a, arg!(b, b_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_hide(a: *const u8, a_len: usize, b: u64, c: u64, d: *const u8, d_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::hide(arg!(a, a_len), b, c, arg!(d, d_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_key_embed_checked(a: *const u8, a_len: usize, b: u64, c: u64, d: *const u8, d_len: usize, e: *const u8, e_len: usize, f: u64, out: *mut u8, cap: usize) -> i32 {
    ops::embed_checked(arg!(a, a_len), b, c, arg!(d, d_len), arg!(e, e_len), f, output(out, cap))
}
