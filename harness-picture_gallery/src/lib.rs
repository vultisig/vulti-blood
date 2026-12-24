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

/// Whether the reference here is the one to compare with. Its pictures
/// depend on the optimiser: with it, a sine and a cosine of one angle are
/// one call with other results than two (tests/math.rs). The vectors and
/// the port are the optimised build's, the one the app ships, so in a debug
/// build the tests that run the reference say so and stop.
pub fn reference_is_optimised() -> bool {
    if vb_kit::debug_build() {
        println!("SKIPPED: an unoptimised reference draws other pictures; use --release");
    }
    !vb_kit::debug_build()
}
