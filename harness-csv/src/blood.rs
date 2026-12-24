//! The Blood library behind the same symbol.

use crate::{Answer, Csv};
use vb_kit::Lib;

pub type LoginsCsv = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;

pub struct Blood {
    pub lib: Lib,
    pub op: LoginsCsv,
}

impl Blood {
    /// `None` (with a printed note) when the library is not built.
    pub fn load() -> Option<Blood> {
        let lib = Lib::load_or_skip("csv")?;
        assert!(lib.reports_traps(), "the library cannot report traps");
        let op = unsafe { lib.sym("vb_csv_logins_csv") }.unwrap();
        Some(Blood { lib, op })
    }
}

impl Csv for Blood {
    fn name(&self) -> &str {
        "blood"
    }
    fn logins_csv(&self, e: &[u8]) -> Answer {
        let out = self
            .lib
            .call(|out, cap| unsafe { (self.op)(e.as_ptr(), e.len(), out, cap) });
        (out.into_bytes(), self.lib.take_trap())
    }
}
