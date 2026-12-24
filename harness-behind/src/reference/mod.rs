//! Vulti's own Rust, copied at the pin because it is not `pub` there.
//!
//! `behind.rs` is vulti-ffi's, unchanged apart from: `pub(crate)` items and
//! two constants are `pub`, the path of `DeviceSeen` and `MEMBERS`, and
//! UniFFI's attributes and the tests (which run in Vulti) left out. `lib_rs.rs` is the few items of vulti-ffi's lib.rs
//! it needs. tests/pinned.rs checks both against the pinned crate.

pub mod behind;
pub mod lib_rs;
