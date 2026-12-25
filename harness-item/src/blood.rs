//! The Blood library through the symbols of seam/item.h.

use crate::seam_c::SeamFn;
use crate::{arity, ItemOps, OPS};
use std::collections::BTreeMap;
use vb_kit::Lib;

pub struct BloodSeam {
    pub lib: Lib,
    fns: BTreeMap<&'static str, SeamFn>,
}

impl BloodSeam {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load_or_skip() -> Option<BloodSeam> {
        let lib = Lib::load_or_skip("item")?;
        assert!(lib.reports_traps(), "the library does not say when it traps");
        let fns = OPS
            .iter()
            .map(|op| {
                let name = format!("vb_item_{op}");
                // The shapes are seam/item.h's.
                let f = unsafe {
                    match arity(op) {
                        0 => lib.sym(&name).map(SeamFn::F0),
                        1 => lib.sym(&name).map(SeamFn::F1),
                        _ => lib.sym(&name).map(SeamFn::F2),
                    }
                };
                (*op, f.unwrap_or_else(|e| panic!("{e}")))
            })
            .collect();
        Some(BloodSeam { lib, fns })
    }
}

impl ItemOps for BloodSeam {
    /// `None` for a trap too: read `lib.take_trap()` after.
    fn run(&self, op: &str, a: &[&[u8]]) -> Option<Vec<u8>> {
        let f = self.fns[op];
        self.lib
            .call(|out, cap| unsafe { f.call(a, out, cap) })
            .into_bytes()
    }
}

impl BloodSeam {
    /// The symbol itself, for a call with the caller's own buffer (after
    /// `lib.enter_thread()`).
    pub fn raw(&self, op: &str) -> SeamFn {
        self.fns[op]
    }
}
