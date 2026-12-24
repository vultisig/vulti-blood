//! Counts what agreed. The kit's own `Tally` prints up to 80 bytes of a
//! result that differs; an item's results hold card numbers, passwords and
//! keys, so this one says only where they differ and how long they are.

use std::collections::BTreeMap;
use vb_kit::Trap;

#[derive(Default)]
pub struct Tally {
    /// op -> (cases, mismatches, of which traps, the first three).
    ops: BTreeMap<String, (usize, usize, usize, Vec<String>)>,
}

fn length(r: Option<&[u8]>) -> String {
    r.map_or("no result".into(), |b| format!("{} bytes", b.len()))
}

impl Tally {
    pub fn new() -> Tally {
        Tally::default()
    }

    /// One case of `op`. A trap is a mismatch whatever the bytes say.
    pub fn case(&mut self, op: &str, no: usize, want: Option<&[u8]>, got: Option<&[u8]>, trap: Option<&Trap>) {
        let e = self.ops.entry(op.to_string()).or_default();
        e.0 += 1;
        if want == got && trap.is_none() {
            return;
        }
        e.1 += 1;
        e.2 += trap.is_some() as usize;
        if e.3.len() < 3 {
            let (a, b) = (want.unwrap_or_default(), got.unwrap_or_default());
            let at = a.iter().zip(b).take_while(|(x, y)| x == y).count();
            let how = trap.map_or("differs".into(), |t| format!("trap {},", t.code));
            e.3.push(format!("case {no}: {how} at byte {at}; reference {}, got {}", length(want), length(got)));
        }
    }

    pub fn cases(&self) -> usize {
        self.ops.values().map(|e| e.0).sum()
    }

    pub fn mismatches(&self) -> usize {
        self.ops.values().map(|e| e.1).sum()
    }

    pub fn report(&self) -> String {
        let mut s = String::new();
        for (op, (n, bad, traps, first)) in &self.ops {
            s += &format!("  {op}: {n} cases, {bad} mismatches ({traps} traps)\n");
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

#[test]
fn a_difference_is_told_without_its_bytes() {
    let mut t = Tally::new();
    t.case("json", 7, Some(b"number 4242"), Some(b"number 4343"), None);
    t.case("json", 8, Some(b"4242"), None, None);
    let r = t.report();
    assert!(r.contains("case 7: differs at byte 8; reference 11 bytes, got 11 bytes"));
    assert!(r.contains("case 8: differs at byte 0; reference 4 bytes, got no result"));
    assert!(!r.contains("42") && !r.contains("43") && !r.contains("number"));
}
