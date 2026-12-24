//! The reference under the seam's C symbols (seam/picture.h).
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
pub unsafe extern "C" fn vb_picture_rng(a: u64, b: u64, c: u64, d: u64, e: u64, f: u64, out: *mut u8, cap: usize) -> i32 {
    ops::rng(a, b, c, d, e, f, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_from_rgba(a: *const u8, a_len: usize, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::from_rgba(arg!(a, a_len), b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_to_rgba(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::to_rgba(arg!(a, a_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_sample(a: *const u8, a_len: usize, b: *const u8, b_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::sample(arg!(a, a_len), arg!(b, b_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_blur(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::blur(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_resize(a: *const u8, a_len: usize, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::resize(arg!(a, a_len), b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_noise(a: u64, b: u64, c: u64, d: u64, out: *mut u8, cap: usize) -> i32 {
    ops::noise(a, b, c, d, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_fbm(a: u64, b: u64, c: u64, d: u64, e: u64, out: *mut u8, cap: usize) -> i32 {
    ops::fbm(a, b, c, d, e, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_crop(a: *const u8, a_len: usize, b: u64, c: u64, d: u64, e: u64, out: *mut u8, cap: usize) -> i32 {
    ops::crop(arg!(a, a_len), b, c, d, e, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_whiten(a: *const u8, a_len: usize, b: u64, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::whiten(arg!(a, a_len), b, c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_fft2(a: *const u8, a_len: usize, b: u64, out: *mut u8, cap: usize) -> i32 {
    ops::fft2(arg!(a, a_len), b, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_fft2_part(a: *const u8, a_len: usize, b: u64, c: *const u8, c_len: usize, d: *const u8, d_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::fft2_part(arg!(a, a_len), b, arg!(c, c_len), arg!(d, d_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_xcorr(a: *const u8, a_len: usize, b: *const u8, b_len: usize, c: u64, out: *mut u8, cap: usize) -> i32 {
    ops::xcorr(arg!(a, a_len), arg!(b, b_len), c, output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_conv_encode(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::conv_encode(arg!(a, a_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_conv_decode(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::conv_decode(arg!(a, a_len), output(out, cap))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_picture_par_map(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
    ops::par_map(arg!(a, a_len), output(out, cap))
}
