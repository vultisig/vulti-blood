//! The Rust reference exported under seam/totp.h's symbols.
#![allow(clippy::missing_safety_doc)] // seam/totp.h says it once for all.

use crate::{Ops, RustRef};
use vb_kit::{slice, write_out, VB_NONE};

/// The reference's answer, or VB_NONE for a null input with a length.
macro_rules! export {
    ($name:ident ( $($p:ident $len:ident),* $(; $n:ident $q:ident $qlen:ident)? ) => $call:expr) => {
        #[unsafe(no_mangle)]
        pub unsafe extern "C" fn $name(
            $($p: *const u8, $len: usize,)* $($n: u64, $q: *const u8, $qlen: usize,)?
            out: *mut u8, out_cap: usize,
        ) -> i32 {
            $(let Some($p) = slice($p, $len) else { return VB_NONE };)*
            $(let Some($q) = slice($q, $qlen) else { return VB_NONE };)?
            write_out($call.as_deref(), out, out_cap)
        }
    };
}

export!(vb_totp_parse_otpauth(uri uri_len) => RustRef.parse_otpauth(uri));
export!(vb_totp_from_secret(secret secret_len, issuer issuer_len, account account_len)
    => RustRef.from_secret(secret, issuer, account));
export!(vb_totp_fixed_value(value value_len) => RustRef.fixed_value(value));
export!(vb_totp_owner_marker() => RustRef.owner_marker());
export!(vb_totp_is_owner_marker(totp totp_len) => RustRef.is_owner_marker(totp));
export!(vb_totp_piece_for(totp totp_len; x key key_len) => RustRef.piece_for(totp, x, key));
export!(vb_totp_join(a a_len, b b_len) => RustRef.join(a, b));

#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_totp_code_at(
    totp: *const u8,
    totp_len: usize,
    unix_seconds: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let Some(totp) = slice(totp, totp_len) else {
        return VB_NONE;
    };
    write_out(RustRef.code_at(totp, unix_seconds).as_deref(), out, out_cap)
}
