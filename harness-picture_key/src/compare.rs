//! Comparing two answers byte for byte. What differs is reported as counts,
//! lengths and offsets, and never shown: an answer may hold a key.

use std::collections::BTreeMap;
use vb_kit::{Out, Trap};
use crate::api::Case;

/// On x86-64, `got` with `want`'s zero where a case asks `math` for the least
/// or the greatest (its functions 10 and 11) of 0 and -0; elsewhere `got` as
/// it is. Rust says either may come back, and arm64 orders the two as the
/// Blood does where x86-64 gives the second operand. Nothing else is let by.
pub fn either_zero(c: &Case, want: &Out, got: Out) -> Out {
    let (Some(w), Some(g)) = (want.bytes(), got.bytes()) else { return got };
    if !cfg!(target_arch = "x86_64") || c.name() != "math" || ![10, 11].contains(&c.nums[0]) || w.len() != g.len() {
        return got;
    }
    let mut out = g.to_vec();
    for ((ab, w), o) in c.slices[0].chunks_exact(8).zip(w.chunks_exact(8)).zip(out.chunks_exact_mut(8)) {
        let zeros = |b: &[u8]| b[..3] == [0; 3] && b[3] & 0x7F == 0;
        if zeros(&ab[..4]) && zeros(&ab[4..]) && ab[3] != ab[7] && zeros(&w[..4]) && zeros(&o[..4]) {
            o[..4].copy_from_slice(&w[..4]);
        }
    }
    Out::Bytes(out)
}

/// Per operation: cases, cases with something found, mismatches, traps, and
/// where the first mismatches were.
#[derive(Default)]
pub struct Tally(BTreeMap<&'static str, (usize, usize, usize, usize, Vec<String>)>);

impl Tally {
    pub fn case(&mut self, op: &'static str, what: &str, want: Option<&[u8]>, got: &Out, trap: Option<Trap>) {
        let e = self.0.entry(op).or_default();
        e.0 += 1;
        e.1 += want.is_some_and(|w| w.len() > 4) as usize;
        e.3 += trap.is_some() as usize;
        if want == got.bytes() && !got.is_trap() && trap.is_none() {
            return;
        }
        e.2 += 1;
        if e.4.len() >= 4 {
            return;
        }
        let size = |x: Option<&[u8]>| x.map_or("no result".into(), |b| format!("{} bytes", b.len()));
        let (a, b) = (want.unwrap_or(&[]), got.bytes().unwrap_or(&[]));
        let off: Vec<usize> = (0..a.len().min(b.len())).filter(|i| a[*i] != b[*i]).collect();
        e.4.push(format!(
            "{what}: {} against {}; {} bytes differ, the first at {:?}{}",
            size(want),
            size(got.bytes()),
            off.len(),
            off.first(),
            trap.map_or(String::new(), |t| format!("; {t}"))
        ));
    }

    pub fn mismatches(&self) -> usize {
        self.0.values().map(|e| e.2).sum()
    }

    pub fn cases(&self) -> usize {
        self.0.values().map(|e| e.0).sum()
    }

    pub fn report(&self) -> String {
        let mut s = String::new();
        for (op, (n, some, bad, traps, first)) in &self.0 {
            s += &format!("  {op}: {n} cases ({some} with something in them), {bad} mismatches, {traps} traps\n");
            for f in first {
                s += &format!("    {f}\n");
            }
        }
        s
    }

    pub fn assert_clean(&self) {
        assert!(self.mismatches() == 0, "{} of {} cases differ:\n{}", self.mismatches(), self.cases(), self.report());
    }
}
