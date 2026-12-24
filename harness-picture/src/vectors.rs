//! `vectors/picture.bin`: the fixed cases with the reference's answers,
//! framed as the seam frames (little-endian): the text "VBPICT1\n", a u32
//! count, then for each case its operation (u8), its numbers (u32 count,
//! u64s), its slices (u32 count, byte strings), and its answer as a u8
//! (1 a result, 0 none) and a byte string.

use crate::api::{Case, Seam};
use std::path::PathBuf;
use vb_kit::{Frame, Out, Reader};

const MAGIC: &[u8] = b"VBPICT1\n";

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/picture.bin")
}

/// The file as it was before the hardening (of the port of 336499a3).
pub fn path_before() -> PathBuf {
    vb_kit::repo_root().join("vectors/picture.before.bin")
}

pub fn write(cases: &[Case], reference: &impl Seam) -> Vec<u8> {
    let mut f = Frame::new();
    f.raw(MAGIC).count(cases.len() as u32);
    for c in cases {
        f.u8(c.op as u8).count(c.nums.len() as u32);
        for n in &c.nums {
            f.u64(*n);
        }
        f.count(c.slices.len() as u32);
        for s in &c.slices {
            f.bytes(s);
        }
        let out = reference.run(c);
        assert!(out != Out::Trapped0, "the reference returned 0: {}", c.name());
        f.u8(out.bytes().is_some() as u8).bytes(out.bytes().unwrap_or(&[]));
    }
    f.into_vec()
}

pub fn read(file: &[u8]) -> Option<Vec<(Case, Option<Vec<u8>>)>> {
    let mut r = Reader::new(file);
    if r.raw(MAGIC.len())? != MAGIC {
        return None;
    }
    let mut v = Vec::new();
    for _ in 0..r.count()? {
        let op = r.u8()? as usize;
        let nums = (0..r.count()?).map(|_| r.u64()).collect::<Option<_>>()?;
        let slices = (0..r.count()?)
            .map(|_| r.bytes().map(<[u8]>::to_vec))
            .collect::<Option<_>>()?;
        let some = r.u8()? == 1;
        let out = r.bytes()?.to_vec();
        v.push((Case { op, slices, nums }, some.then_some(out)));
    }
    r.finished().then_some(v)
}
