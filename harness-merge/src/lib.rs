//! The harness of the `merge` port (PORTING.md; seam/merge.h): the Rust
//! reference, the same behind the C symbols, and the Blood library.
//!
//! Entries hold secrets in life; everything here is generated.

pub mod blood;
pub mod gen;
pub mod reference;
pub mod seam_c;

use vb_kit::Frame;

/// The operations of seam/merge.h. `None` is `VB_NONE` (or a trap, which
/// the Blood library's side reports apart).
pub trait Merge {
    fn entry(&self, entry: &[u8]) -> Option<Vec<u8>>;
    fn stamp(&self, entry: &[u8], field: &[u8]) -> Option<Vec<u8>>;
    fn compact(&self, entry: &[u8]) -> Option<Vec<u8>>;
    fn stamped(&self, entry: &[u8], previous: &[u8]) -> Option<Vec<u8>>;
    fn versions(&self, versions: &[u8]) -> Option<Vec<u8>>;
    fn combine(&self, logins: &[u8], domains: &[u8]) -> Option<Vec<u8>>;
}

/// ENTRIES of seam/merge.h.
pub fn frame_entries<T: AsRef<[u8]>>(docs: &[T]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(docs.len() as u32);
    for d in docs {
        f.bytes(d.as_ref());
    }
    f.into_vec()
}

/// DOMAINS of seam/merge.h.
pub fn frame_domains(domains: &[(String, String)]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(domains.len() as u32);
    for (name, domain) in domains {
        f.str(name).str(domain);
    }
    f.into_vec()
}
