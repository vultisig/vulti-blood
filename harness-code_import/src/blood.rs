//! The Blood library (target/blood/libvb_code_import) behind the same
//! symbols.

use crate::{seam_c, Case, Seam};
use vb_kit::{Lib, Out, Trap};

type One = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
type Three = unsafe extern "C" fn(
    *const u8,
    usize,
    *const u8,
    usize,
    *const u8,
    usize,
    *mut u8,
    usize,
) -> i32;

pub struct Blood {
    lib: Lib,
    migration: One,
    export: One,
    plan: Three,
}

impl Blood {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load() -> Option<Blood> {
        let lib = Lib::load_or_skip("code_import")?;
        assert!(lib.reports_traps());
        assert_ne!(
            lib.addr("vb_code_import_export"),
            Some(seam_c::vb_code_import_export as *const () as usize),
            "the library's own symbol, not this crate's"
        );
        let sym = "the seam's symbol";
        Some(Blood {
            migration: unsafe { lib.sym("vb_code_import_migration") }.expect(sym),
            export: unsafe { lib.sym("vb_code_import_export") }.expect(sym),
            plan: unsafe { lib.sym("vb_code_import_plan") }.expect(sym),
            lib,
        })
    }
}

impl Seam for Blood {
    fn call(&self, case: &Case) -> Out {
        self.lib.call(|out, cap| unsafe {
            match case {
                Case::Migration(a) => (self.migration)(a.as_ptr(), a.len(), out, cap),
                Case::Export(a) => (self.export)(a.as_ptr(), a.len(), out, cap),
                Case::Plan(a, b, c) => (self.plan)(
                    a.as_ptr(),
                    a.len(),
                    b.as_ptr(),
                    b.len(),
                    c.as_ptr(),
                    c.len(),
                    out,
                    cap,
                ),
            }
        })
    }

    fn trap(&self) -> Option<Trap> {
        self.lib.take_trap()
    }
}
