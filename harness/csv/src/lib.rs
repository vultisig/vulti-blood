//! The harness of the `csv` port (see ../../../PORTING.md): vulti-core's
//! `csv::logins_csv` and `csv::export_logins`, and the Blood port of them,
//! behind one trait.

pub mod blood;
pub mod gen;
pub mod rfc4180;
pub mod seam_c;
pub mod vectors;

use vb_kit::{Frame, Reader, Trap};
use vulti_core::vault::Entry;

/// What a call gave: the text or none, and the trap if it trapped.
pub type Answer = (Option<Vec<u8>>, Option<Trap>);

/// The operations of seam/csv.h, by name.
pub const OPS: [&str; 2] = ["logins_csv", "export_logins"];

/// The operations of seam/csv.h, `entries` framed as it says.
pub trait Csv {
    fn name(&self) -> &str;
    /// Operation `op` of [`OPS`].
    fn call(&self, op: usize, entries: &[u8]) -> Answer;
    fn logins_csv(&self, entries: &[u8]) -> Answer {
        self.call(0, entries)
    }
    fn export_logins(&self, entries: &[u8]) -> Answer {
        self.call(1, entries)
    }
}

/// The framed list, read; `None` for anything the seam calls invalid.
pub fn read_entries(src: &[u8]) -> Option<Vec<Entry>> {
    let mut r = Reader::new(src);
    let count = r.count()?;
    let mut list = Vec::new();
    for _ in 0..count {
        // Text first: serde_json's `from_slice` does not look at the UTF-8 of
        // a member it passes over, and a document that is not UTF-8 is no JSON.
        list.push(serde_json::from_str(r.str()?).ok()?);
    }
    r.finished().then_some(list)
}

/// The reference's operation `op` on the seam's input.
pub fn reference(op: usize, entries: &[u8]) -> Option<Vec<u8>> {
    let list = read_entries(entries)?;
    if op == 0 {
        return Some(vulti_core::csv::logins_csv(&list).into_bytes());
    }
    let x = vulti_core::csv::export_logins(&list);
    let mut f = Frame::new();
    for n in [
        x.logins,
        x.codes_left_out,
        x.passkeys_left_out,
        x.nul_replaced,
    ] {
        f.u32(n as u32);
    }
    f.raw(x.text.as_bytes());
    Some(f.into_vec())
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
    fn call(&self, op: usize, entries: &[u8]) -> Answer {
        (reference(op, entries), None)
    }
}
