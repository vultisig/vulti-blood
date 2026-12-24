//! The harness of the module `picture_key` (seam/picture_key.h): the Rust
//! reference behind the seam's C symbols, the cases, and the Blood library
//! through the same symbols. See PORTING.md.
//!
//! Results may hold a key: nothing here prints a result, only lengths,
//! offsets, counts and hashes.

// The reference: Vulti's picture/mod.rs and picture/hidden/*.rs, copied
// byte for byte from the pinned commit into src/reference/
// (tests/reference.rs checks it), opened for the stages by build.rs.
include!(concat!(env!("OUT_DIR"), "/reference.rs"));

static THREADS: std::sync::atomic::AtomicUsize = std::sync::atomic::AtomicUsize::new(0);

/// The reference's threads at most: `usual` (par.rs's 8) unless set.
pub(crate) fn reference_threads(usual: usize) -> usize {
    match THREADS.load(std::sync::atomic::Ordering::Relaxed) {
        0 => usual,
        n => n.min(usual),
    }
}

/// At most `n` threads for the reference's row work from now on; 0 for as
/// many as Vulti uses.
pub fn set_reference_threads(n: usize) {
    THREADS.store(n, std::sync::atomic::Ordering::Relaxed);
}

pub mod api;
pub mod compare;
pub mod gen;
pub mod ops;
pub mod seam_c;
pub mod vectors;
