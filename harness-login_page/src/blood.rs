//! The Blood library behind the seam.

use crate::{seam_c, LoginPage};
use vb_kit::Lib;

pub type TwoFn = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;
type FourFn = unsafe extern "C" fn(
    *const u8, usize, *const u8, usize, *const u8, usize, *const u8, usize, *mut u8, usize,
) -> i32;

pub struct BloodSeam {
    /// Its trap record: `lib.take_trap()` after a call.
    pub lib: Lib,
    pub normalize: TwoFn,
    pub open: TwoFn,
    of_proposal: FourFn,
}

impl BloodSeam {
    /// `None`, with a printed note, when the library is not built; a panic
    /// then with `VB_REQUIRE_BLOOD=1`, and always when it does not load.
    pub fn load_or_skip() -> Option<BloodSeam> {
        let lib = Lib::load_or_skip("login_page")?;
        assert!(lib.reports_traps(), "the library does not report traps");
        // The library's own symbol, not this crate's under the same name.
        assert_ne!(
            lib.addr("vb_login_page_normalize"),
            Some(seam_c::vb_login_page_normalize as *const () as usize)
        );
        unsafe {
            Some(BloodSeam {
                normalize: lib.sym("vb_login_page_normalize").unwrap(),
                open: lib.sym("vb_login_page_open").unwrap(),
                of_proposal: lib.sym("vb_login_page_of_proposal").unwrap(),
                lib,
            })
        }
    }
}

impl LoginPage for BloodSeam {
    fn normalize(&self, a: &[u8], s: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|out, cap| unsafe {
                (self.normalize)(a.as_ptr(), a.len(), s.as_ptr(), s.len(), out, cap)
            })
            .into_bytes()
    }

    fn open(&self, h: &[u8], u: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|out, cap| unsafe {
                (self.open)(h.as_ptr(), h.len(), u.as_ptr(), u.len(), out, cap)
            })
            .into_bytes()
    }

    fn of_proposal(&self, u: &[u8], h: &[u8], s: &[u8], p: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|out, cap| unsafe {
                (self.of_proposal)(
                    u.as_ptr(), u.len(), h.as_ptr(), h.len(), s.as_ptr(), s.len(), p.as_ptr(), p.len(), out, cap,
                )
            })
            .into_bytes()
    }
}
