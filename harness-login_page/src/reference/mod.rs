//! Vulti's own Rust, copied at the pin because it is not `pub` there:
//! `login_page.rs` without its tests, unchanged apart from visibility
//! (`Parts`, its `host`, `Source`, `parse`, `of_proposal`) and paths (`crate::` is
//! `vulti_core::`). Only `of_proposal` and `parse` are used from it; a
//! test checks that its public functions answer as `vulti_core`'s do.

pub mod login_page;
