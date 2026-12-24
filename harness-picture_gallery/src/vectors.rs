//! `vectors/picture_gallery.bin`: the fixed cases with the reference's
//! answers, framed as the seam frames (little-endian): the text
//! "VBGALL1\n", a u32 count, then for each case its operation (u8), its
//! numbers (u32 count, u64s), its slices (u32 count, byte strings), and
//! its answer: a u8, 0 none, 1 a byte string, 2 an answer over
//! [`WHOLE`] bytes, kept as its length (u64) and its [`digest`] (two u64).

use crate::api::{Case, Seam};
use std::path::PathBuf;
use vb_kit::{Frame, Out, Reader};

const MAGIC: &[u8] = b"VBGALL1\n";
/// Answers up to this long are kept whole (a photo or a screenshot is
/// 10 MB).
const WHOLE: usize = 24 * 1024;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/picture_gallery.bin")
}

/// The file as it was before the hardening (of the port of 336499a3).
pub fn path_before() -> PathBuf {
    vb_kit::repo_root().join("vectors/picture_gallery.before.bin")
}

/// FNV-1a, 64 bits, from two starts, over the length and the bytes.
pub fn digest(b: &[u8]) -> [u64; 2] {
    [0xcbf2_9ce4_8422_2325, 0x9E37_79B9_7F4A_7C15].map(|start: u64| {
        let len = (b.len() as u64).to_le_bytes();
        len.iter().chain(b).fold(start, |h, x| (h ^ *x as u64).wrapping_mul(0x100_0000_01b3))
    })
}

/// An answer as the file has it: whole, or its digest.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Answer {
    None,
    Whole(Vec<u8>),
    Digest(u64, [u64; 2]),
}

impl Answer {
    pub fn of(out: &Out) -> Answer {
        match out.bytes() {
            None => Answer::None,
            Some(b) if b.len() <= WHOLE => Answer::Whole(b.to_vec()),
            Some(b) => Answer::Digest(b.len() as u64, digest(b)),
        }
    }

    /// For [`vb_kit::Tally`]: the bytes, or the digest's.
    pub fn bytes(&self) -> Option<Vec<u8>> {
        match self {
            Answer::None => None,
            Answer::Whole(b) => Some(b.clone()),
            Answer::Digest(n, d) => Some([*n, d[0], d[1]].iter().flat_map(|x| x.to_le_bytes()).collect()),
        }
    }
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
        match Answer::of(&out) {
            Answer::None => f.u8(0),
            Answer::Whole(b) => f.u8(1).bytes(&b),
            Answer::Digest(n, d) => f.u8(2).u64(n).u64(d[0]).u64(d[1]),
        };
    }
    f.into_vec()
}

pub fn read(file: &[u8]) -> Option<Vec<(Case, Answer)>> {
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
        let answer = match r.u8()? {
            0 => Answer::None,
            1 => Answer::Whole(r.bytes()?.to_vec()),
            2 => Answer::Digest(r.u64()?, [r.u64()?, r.u64()?]),
            _ => return None,
        };
        v.push((Case { op, slices, nums }, answer));
    }
    r.finished().then_some(v)
}
