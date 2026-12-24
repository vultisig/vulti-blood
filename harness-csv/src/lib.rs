//! The harness of the `csv` port (see ../../PORTING.md): vulti-core's
//! `csv::logins_csv` and the Blood port of it behind one trait.

pub mod blood;
pub mod gen;
pub mod rfc4180;
pub mod seam_c;
pub mod vectors;

use vb_kit::{Frame, Reader, Trap};
use vulti_core::vault::Entry;

/// What a call gave: the text or none, and the trap if it trapped.
pub type Answer = (Option<Vec<u8>>, Option<Trap>);

/// The operation of seam/csv.h, `entries` framed as it says.
pub trait Csv {
    fn name(&self) -> &str;
    fn logins_csv(&self, entries: &[u8]) -> Answer;
}

/// The framed list, read; `None` for anything the seam calls invalid.
pub fn read_entries(src: &[u8]) -> Option<Vec<Entry>> {
    let mut r = Reader::new(src);
    let count = r.count()?;
    let mut list = Vec::new();
    for _ in 0..count {
        list.push(serde_json::from_slice(r.bytes()?).ok()?);
    }
    r.finished().then_some(list)
}

/// The reference's operation on the seam's input.
pub fn reference(entries: &[u8]) -> Option<Vec<u8>> {
    Some(vulti_core::csv::logins_csv(&read_entries(entries)?).into_bytes())
}

/// Documents framed for the seam.
pub fn frame<D: AsRef<[u8]>>(docs: &[D]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(docs.len() as u32);
    for d in docs {
        f.bytes(d.as_ref());
    }
    f.into_vec()
}

/// The Rust reference, called directly.
pub struct Direct;

impl Csv for Direct {
    fn name(&self) -> &str {
        "reference"
    }
    fn logins_csv(&self, entries: &[u8]) -> Answer {
        (reference(entries), None)
    }
}
