//! Comparing two answers byte for byte. What differs is reported as counts,
//! lengths and offsets, and never shown: an answer may hold a key.

use std::collections::BTreeMap;
use vb_kit::{Out, Trap};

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
