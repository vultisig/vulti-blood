//! The reference under the seam's C symbols (seam/picture_gallery.h).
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
pub unsafe extern "C" fn vb_picture_gallery_info(out: *mut u8, cap: usize) -> i32 {
    ops::info(output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_style_of(a: u64, out: *mut u8, cap: usize) -> i32 {
    ops::style_of(a, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_variant_of(a: u64, out: *mut u8, cap: usize) -> i32 {
    ops::variant_of(a, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_name_of(a: u64, out: *mut u8, cap: usize) -> i32 {
    ops::name_of(a, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_style_name(a: u64, out: *mut u8, cap: usize) -> i32 {
    ops::style_name(a, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_gallery(a: u64, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::gallery(a, b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_render(a: u64, b: u64, c: u64, d: u64, e: u64, out: *mut u8, cap: usize) -> i32 {
    ops::render(a, b, c, d, e, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_jpeg(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::jpeg(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_noise(a: *const u8, a_len: usize, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::noise(arg!(a, a_len), b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_quantize(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::quantize(arg!(a, a_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_shrink(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::shrink(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_screenshot(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::screenshot(arg!(a, a_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_print_photo(a: *const u8, a_len: usize, b: u64, c: u64, d: u64, e: u64, f: u64, out: *mut u8, cap: usize) -> i32 {
    ops::print_photo(arg!(a, a_len), b, c, d, e, f, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_suite_name(a: u64, out: *mut u8, cap: usize) -> i32 {
    ops::suite_name(a, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_suite(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::suite(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_gallery_math(a: *const u8, a_len: usize, b: *const u8, b_len: usize, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::math(arg!(a, a_len), arg!(b, b_len), c, output(out, cap))
}
