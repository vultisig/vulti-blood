//! What the import asks of the Rust core, as C functions: the same
//! vulti-core functions the apps reach through UniFFI, here for the Kotlin
//! and Swift runners' stand-ins. Not part of the seam.
#![allow(clippy::missing_safety_doc)] // vb_kit::slice and write_out say it.

use vb_kit::{slice, write_out, Frame, VB_NONE};
use vulti_core::totp::{Algorithm, Totp};

pub fn normalize_host(host: &str) -> Option<String> {
    vulti_core::quick::normalize_host(host).ok()
}

pub fn normalize_login_url(address: &str, site: &str) -> Option<String> {
    vulti_core::login_page::normalize_login_url(address, site)
}

pub fn parse_otpauth(uri: &str) -> Option<Totp> {
    vulti_core::totp::parse_otpauth(uri).ok()
}

pub fn totp_from_secret(secret: &str, issuer: &str, account: &str) -> Option<Totp> {
    Totp::from_secret(secret, issuer, account).ok()
}

/// secret, issuer, account, u32 digits, u32 period, u32 algorithm.
pub fn totp_frame(t: &Totp) -> Vec<u8> {
    let mut f = Frame::new();
    f.str(&t.secret).str(&t.issuer).str(&t.account);
    f.u32(t.digits as u32).u32(t.period).u32(match t.algorithm {
        Algorithm::Sha1 => 0,
        Algorithm::Sha256 => 1,
        Algorithm::Sha512 => 2,
    });
    f.into_vec()
}

unsafe fn text<'a>(p: *const u8, n: usize) -> Option<&'a str> {
    std::str::from_utf8(slice(p, n)?).ok()
}

macro_rules! export {
    ($name:ident($($p:ident $n:ident),*) => $call:expr) => {
        #[unsafe(no_mangle)]
        pub unsafe extern "C" fn $name($($p: *const u8, $n: usize,)* out: *mut u8, cap: usize) -> i32 {
            $(let Some($p) = text($p, $n) else { return VB_NONE };)*
            write_out($call.as_deref(), out, cap)
        }
    };
}

export!(vb_pi_normalize_host(a an) => normalize_host(a).map(String::into_bytes));
export!(vb_pi_normalize_login_url(a an, b bn) => normalize_login_url(a, b).map(String::into_bytes));
export!(vb_pi_parse_otpauth(a an) => parse_otpauth(a).map(|t| totp_frame(&t)));
export!(vb_pi_totp_from_secret(a an, b bn, c cn) => totp_from_secret(a, b, c).map(|t| totp_frame(&t)));
