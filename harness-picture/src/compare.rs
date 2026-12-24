//! Comparing two answers: byte for byte, and when they differ, how far
//! apart the floats in them are.

use std::collections::BTreeMap;
use vb_kit::{f32s_of, float_diff};

/// Per operation: the values that differ only in which NaN they are, the
/// values that differ otherwise, and the largest difference of those.
#[derive(Default)]
pub struct Drift(BTreeMap<&'static str, (usize, usize, u32, f32)>);

impl Drift {
    pub fn add(&mut self, op: &'static str, want: Option<&[u8]>, got: Option<&[u8]>) {
        let (Some(a), Some(b)) = (want, got) else { return };
        let (Some(a), Some(b)) = (f32s_of(a), f32s_of(b)) else { return };
        let d = float_diff(&a, &b);
        let nan = |(x, y): &(&f32, &f32)| {
            x.is_nan() && y.is_nan() && x.to_bits() != y.to_bits()
        };
        let nans = a.iter().zip(&b).filter(nan).count();
        let e = self.0.entry(op).or_default();
        e.0 += nans;
        e.1 += d.differing - nans;
        e.2 = e.2.max(d.max_ulp);
        e.3 = e.3.max(d.max_abs);
    }

    /// The values that differ and are not NaN on both sides.
    pub fn other(&self) -> usize {
        self.0.values().map(|e| e.1).sum()
    }

    pub fn report(&self) -> String {
        let mut s = String::new();
        for (op, (nans, other, ulp, abs)) in &self.0 {
            if nans + other > 0 {
                s.push_str(&format!(
                    "  {op}: {nans} values NaN on both sides with other bits; \
                     {other} other values differ, by at most {ulp} ulp, {abs:e}\n"
                ));
            }
        }
        s
    }
}
