//! The harness of the module `picture_gallery` (seam/picture_gallery.h):
//! the Rust reference behind the seam's C symbols, the cases, and the Blood
//! library through the same symbols. See PORTING.md.

/// The reference: Vulti's picture/mod.rs and picture/hidden/{image, par,
/// gallery, attack}.rs, copied byte for byte from the pinned commit
/// (tests/reference.rs checks it), because they are private in
/// vulti-core. Named `picture`, as there, so their paths hold. Only
/// reference/hidden/mod.rs is this crate's own.
#[allow(dead_code)]
#[path = "reference/mod.rs"]
pub mod picture;

pub mod api;
pub mod gen;
pub mod ops;
pub mod seam_c;
pub mod vectors;

/// Whether a test that cannot run here (no Blood library, no Vulti clone)
/// may be passed over: only if `VB_ALLOW_SKIP=1` says so. A test that
/// checked nothing must not look like one that passed.
pub fn may_skip(what: &str) {
    assert!(
        std::env::var("VB_ALLOW_SKIP").as_deref() == Ok("1"),
        "{what}: nothing was checked (VB_ALLOW_SKIP=1 to pass over it)"
    );
    println!("SKIPPED: {what}");
}
