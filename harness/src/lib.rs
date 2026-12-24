//! The parity harness: every ported module has one *seam* (a few
//! bytes-in, bytes-out operations, `seam/*.h`), a Rust reference behind it
//! (Vulti's own code at the pinned commit) and, once written, a Blood
//! implementation behind the same seam. The tests and the baseline run
//! both and compare.

pub mod blood;
pub mod gen;
pub mod seam_c;
pub mod usage;
