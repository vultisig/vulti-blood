//! `vectors/list_model.bin`: what `bin/vectors.rs` wrote. Vaults and asks as
//! the seam takes them, and three answers a case: the app's Kotlin, the
//! app's Swift, and the rule's (what Blood is held to).
//!
//!   "VBLM1\n", u32 vaults { bytes seam vault }, u32 cases { u8 op,
//!   u32 vault, bytes ask, bytes kotlin, bytes swift, bytes rule }
//! An answer equal to the rule's is written as the empty string.

use crate::gen;
use crate::model::*;
use vb_kit::{Frame, Reader};

pub const MAGIC: &[u8] = b"VBLM1\n";

pub struct Vector {
    pub op: u8,
    pub vault: usize,
    pub ask: Vec<u8>,
    pub kotlin: Vec<u8>,
    pub swift: Vec<u8>,
    pub rule: Vec<u8>,
}

/// 72 vaults, ten asks of each; two of them long.
pub fn cases() -> Vec<Case> {
    let size = |r: &mut vb_kit::Rng, no: usize| match no {
        0 => 0,
        1 => 1,
        70 => 5000,
        71 => 600,
        _ => 2 + r.below(60) as usize,
    };
    gen::cases(0x11572026, 72, 10, size).into_iter().map(|c| c.1).collect()
}

pub fn write(cases: &[Case], kotlin: &[Vec<u8>], swift: &[Vec<u8>], rule: &[Vec<u8>]) -> Vec<u8> {
    let mut f = Frame::new();
    f.raw(MAGIC);
    let n = cases.last().unwrap().vault_no + 1;
    f.count(n as u32);
    for no in 0..n {
        f.bytes(&seam_vault(&cases.iter().find(|c| c.vault_no == no).unwrap().vault));
    }
    f.count(cases.len() as u32);
    for (i, c) in cases.iter().enumerate() {
        let short = |a: &Vec<u8>| if *a == rule[i] { vec![] } else { a.clone() };
        f.u8(c.ask.op()).u32(c.vault_no as u32).bytes(&c.ask.frame());
        f.bytes(&short(&kotlin[i])).bytes(&short(&swift[i])).bytes(&rule[i]);
    }
    f.into_vec()
}

pub fn read(b: &[u8]) -> Option<(Vec<Vec<u8>>, Vec<Vector>)> {
    let mut r = Reader::new(b);
    (r.raw(MAGIC.len())? == MAGIC).then_some(())?;
    let vaults = (0..r.count()?).map(|_| Some(r.bytes()?.to_vec())).collect::<Option<Vec<_>>>()?;
    let mut out = vec![];
    for _ in 0..r.count()? {
        let (op, vault, ask) = (r.u8()?, r.u32()? as usize, r.bytes()?.to_vec());
        let (k, s, rule) = (r.bytes()?.to_vec(), r.bytes()?.to_vec(), r.bytes()?.to_vec());
        let or = |a: Vec<u8>| if a.is_empty() { rule.clone() } else { a };
        out.push(Vector { op, vault, ask, kotlin: or(k), swift: or(s), rule: rule.clone() });
    }
    r.finished().then_some((vaults, out))
}
