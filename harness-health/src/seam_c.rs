//! The Rust reference behind the C symbols of seam/health.h.
//!
//! # Safety
//! Every function: each input pointer valid for its length (or null with
//! length 0), `out` valid for `out_cap` bytes and overlapping no input.
#![allow(clippy::missing_safety_doc, clippy::too_many_arguments)]

use crate::{Health, RustRef};
use vb_kit::{slice, write_out, VB_NONE};

macro_rules! arg {
    ($p:expr, $n:expr) => {
        match slice($p, $n) {
            Some(s) => s,
            None => return VB_NONE,
        }
    };
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_breach_prefix(
    p: *const u8,
    pn: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(RustRef.breach_prefix(arg!(p, pn)).as_deref(), out, cap)
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_breach_count(
    p: *const u8,
    pn: usize,
    r: *const u8,
    rn: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(
        RustRef.breach_count(arg!(p, pn), arg!(r, rn)).as_deref(),
        out,
        cap,
    )
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_breach_prefixes(
    e: *const u8,
    en: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(RustRef.breach_prefixes(arg!(e, en)).as_deref(), out, cap)
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_analyze(
    e: *const u8,
    en: usize,
    now: u64,
    r: *const u8,
    rn: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(
        RustRef.analyze(arg!(e, en), now, arg!(r, rn)).as_deref(),
        out,
        cap,
    )
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_analyze_with_usage(
    e: *const u8,
    en: usize,
    now: u64,
    r: *const u8,
    rn: usize,
    u: *const u8,
    un: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(
        RustRef
            .analyze_with_usage(arg!(e, en), now, arg!(r, rn), arg!(u, un))
            .as_deref(),
        out,
        cap,
    )
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_change_password_url(
    h: *const u8,
    hn: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(
        RustRef.change_password_url(arg!(h, hn)).as_deref(),
        out,
        cap,
    )
}

#[no_mangle]
pub unsafe extern "C" fn vb_health_estimate_bits(
    p: *const u8,
    pn: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    write_out(RustRef.estimate_bits(arg!(p, pn)).as_deref(), out, cap)
}
