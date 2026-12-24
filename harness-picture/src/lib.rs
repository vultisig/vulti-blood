//! The harness of the module `picture` (seam/picture.h): the Rust
//! reference behind the seam's C symbols, the cases, and the Blood library
//! through the same symbols. See PORTING.md.

/// The reference: Vulti's picture/mod.rs and picture/hidden/{image, fft,
/// conv, par}.rs, copied byte for byte from the pinned commit
/// (tests/reference.rs checks it), because they are private in
/// vulti-core. Named `picture`, as there, so their paths hold. Only
/// reference/hidden/mod.rs is this crate's own.
#[allow(dead_code)]
#[path = "reference/mod.rs"]
pub mod picture;

pub mod api;
pub mod compare;
pub mod gen;
pub mod ops;
pub mod seam_c;
pub mod vectors;
