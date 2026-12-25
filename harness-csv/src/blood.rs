//! The Blood library behind the same symbols.

use crate::{Answer, Csv, OPS};
use vb_kit::Lib;

/// Both operations have this shape.
pub type Op = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;

pub struct Blood {
    pub lib: Lib,
    pub ops: [Op; 2],
}

impl Blood {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load() -> Option<Blood> {
        let lib = Lib::load_or_skip("csv")?;
        assert!(lib.reports_traps(), "the library cannot report traps");
        let ops = OPS.map(|op| unsafe { lib.sym(&format!("vb_csv_{op}")) }.unwrap());
        Some(Blood { lib, ops })
    }
}

impl Csv for Blood {
    fn name(&self) -> &str {
        "blood"
    }
    fn call(&self, op: usize, e: &[u8]) -> Answer {
        let f = self.ops[op];
        let out = self
            .lib
            .call(|out, cap| unsafe { f(e.as_ptr(), e.len(), out, cap) });
        (out.into_bytes(), self.lib.take_trap())
    }
}
