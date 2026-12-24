//! The Rust reference called directly.

use crate::Merge;
use vb_kit::Reader;
use vulti_core::merge;
use vulti_core::vault::Entry;

pub struct RustRef;

/// As Vulti opens a record: `serde_json::from_str` on UTF-8 text.
pub fn parse(json: &[u8]) -> Option<Entry> {
    serde_json::from_str(std::str::from_utf8(json).ok()?).ok()
}

/// As Vulti seals one.
pub fn write(e: &Entry) -> Vec<u8> {
    serde_json::to_string(e).expect("an entry is JSON").into_bytes()
}

fn entries(src: &[u8]) -> Option<Vec<Entry>> {
    let mut r = Reader::new(src);
    let n = r.count()?;
    let mut out = Vec::new();
    for _ in 0..n {
        out.push(parse(r.bytes()?)?);
    }
    r.finished().then_some(out)
}

/// The frame is read (a damaged one is no input) and not used: the
/// reference has the list itself.
fn domains(src: &[u8]) -> Option<()> {
    let mut r = Reader::new(src);
    let n = r.count()?;
    for _ in 0..n {
        r.str()?;
        r.str()?;
    }
    r.finished().then_some(())
}

impl Merge for RustRef {
    fn entry(&self, entry: &[u8]) -> Option<Vec<u8>> {
        Some(write(&parse(entry)?))
    }

    fn stamp(&self, entry: &[u8], field: &[u8]) -> Option<Vec<u8>> {
        let e = parse(entry)?;
        let field = std::str::from_utf8(field).ok()?;
        Some(merge::stamp(&e, field).to_le_bytes().to_vec())
    }

    fn compact(&self, entry: &[u8]) -> Option<Vec<u8>> {
        Some(write(&merge::compact(parse(entry)?)))
    }

    fn stamped(&self, entry: &[u8], previous: &[u8]) -> Option<Vec<u8>> {
        let e = parse(entry)?;
        let previous = match previous {
            [] => None,
            p => Some(parse(p)?),
        };
        Some(write(&merge::stamped(&e, previous.as_ref())))
    }

    fn versions(&self, versions: &[u8]) -> Option<Vec<u8>> {
        let list = entries(versions)?;
        let (newest, others) = list.split_first()?;
        Some(match merge::merge_versions(newest, others) {
            Some(e) => [&[1], write(&e).as_slice()].concat(),
            None => vec![0],
        })
    }

    fn combine(&self, logins: &[u8], names: &[u8]) -> Option<Vec<u8>> {
        let list = entries(logins)?;
        domains(names)?;
        if list.is_empty() {
            return None;
        }
        Some(write(&merge::combine(&list)))
    }
}
