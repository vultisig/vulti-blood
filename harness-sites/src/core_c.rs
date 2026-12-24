//! What the apps' site functions ask of the Rust core, as a C function for
//! the runners' stand-ins: `normalize_host` of the core at the apps' commit, or
//! with VB_SITES_RELEASED set, of the released one.
#![allow(clippy::missing_safety_doc)] // vb_kit::slice and write_out say it.

use std::sync::OnceLock;
use vb_kit::{slice, write_out, VB_NONE};

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_sites_normalize_host(
    a: *const u8,
    an: usize,
    out: *mut u8,
    cap: usize,
) -> i32 {
    let Some(host) = slice(a, an).and_then(|b| std::str::from_utf8(b).ok()) else {
        return VB_NONE;
    };
    static RELEASED: OnceLock<bool> = OnceLock::new();
    let site = if *RELEASED.get_or_init(|| std::env::var_os("VB_SITES_RELEASED").is_some()) {
        released_core::quick::normalize_host(host).ok()
    } else {
        apps_core::quick::normalize_host(host).ok()
    };
    write_out(site.as_deref().map(str::as_bytes), out, cap)
}
