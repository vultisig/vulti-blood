//! Vulti's own Rust, copied at the pin because it is not `pub` there.
//!
//! `behind.rs` is vulti-ffi's, unchanged apart from: `of_devices` is `pub`,
//! the path of `DeviceSeen`, UniFFI's derive and attribute left out, and
//! its test that seals a real vault moved to tests/pinned.rs, where it runs
//! on Vulti's own crate. `lib_rs.rs` is the few items of vulti-ffi's lib.rs
//! it needs. tests/pinned.rs checks both against the pinned crate.

pub mod behind;
pub mod lib_rs;
