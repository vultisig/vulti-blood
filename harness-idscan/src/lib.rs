//! The harness of the `idscan` module (seam/idscan.h): the operations as a
//! trait over framed bytes, with the Rust reference called directly
//! ([`RustRef`]), through its own C exports ([`CSeam`]) and the Blood
//! library ([`BloodSeam`]) behind it.
//!
//! A panic of the reference is [`Out::Trapped0`], the same as a Blood trap.
//! No input may cause either: the tests fail on one.

pub mod gen;
pub mod seam_c;
pub mod vectors;

use std::panic::{catch_unwind, AssertUnwindSafe};
use vb_kit::{call_out, Frame, Lib, Out, Reader};
use vulti_core::idscan;
use vulti_core::item::Item;

/// The seam's operations; every argument is as the header frames it.
pub trait Idscan {
    /// `now`: seconds since 1970, eight bytes, little-endian.
    fn mrz(&self, lines: &[u8], now: u64) -> Out;
    fn aamva(&self, text: &[u8]) -> Out;
    fn printed(&self, front: &[u8], back: &[u8]) -> Out;

    fn run(&self, c: &gen::Case) -> Out {
        match c.op {
            "mrz" => self.mrz(&c.args[0], gen::now_of(c)),
            "aamva" => self.aamva(&c.args[0]),
            "printed" => self.printed(&c.args[0], &c.args[1]),
            op => panic!("no operation {op}"),
        }
    }
}

pub fn frame_lines<S: AsRef<str>>(lines: &[S]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(lines.len() as u32);
    for l in lines {
        f.str(l.as_ref());
    }
    f.into_vec()
}

fn read_lines(src: &[u8]) -> Option<Vec<&str>> {
    let mut r = Reader::new(src);
    let n = r.count()?;
    let mut out = Vec::new();
    for _ in 0..n {
        out.push(r.str()?);
    }
    r.finished().then_some(out)
}

fn frame_item(i: Item) -> Vec<u8> {
    assert!(i.folder.is_empty(), "a scan leaves the folder empty");
    let mut f = Frame::new();
    f.u8(1).str(&i.kind).str(&i.title).count(i.fields.len() as u32);
    for (k, v) in &i.fields {
        f.str(k).str(v);
    }
    f.into_vec()
}

/// The reference itself; panics where it panics.
pub mod reference {
    use super::*;

    pub fn mrz(lines: &[u8], now: u64) -> Option<Vec<u8>> {
        idscan::from_mrz_lines_at(&read_lines(lines)?, now).map(frame_item)
    }
    pub fn aamva(text: &[u8]) -> Option<Vec<u8>> {
        idscan::from_aamva(std::str::from_utf8(text).ok()?).map(frame_item)
    }
    pub fn printed(front: &[u8], back: &[u8]) -> Option<Vec<u8>> {
        idscan::from_printed_text(&read_lines(front)?, &read_lines(back)?).map(frame_item)
    }
}

pub struct RustRef;

fn guarded(f: impl FnOnce() -> Option<Vec<u8>>) -> Out {
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(Some(b)) => Out::Bytes(b),
        Ok(None) => Out::None,
        Err(_) => Out::Trapped0,
    }
}

impl Idscan for RustRef {
    fn mrz(&self, lines: &[u8], now: u64) -> Out {
        guarded(|| reference::mrz(lines, now))
    }
    fn aamva(&self, text: &[u8]) -> Out {
        guarded(|| reference::aamva(text))
    }
    fn printed(&self, front: &[u8], back: &[u8]) -> Out {
        guarded(|| reference::printed(front, back))
    }
}

/// The reference through this crate's C exports.
pub struct CSeam;

impl Idscan for CSeam {
    fn mrz(&self, a: &[u8], now: u64) -> Out {
        call_out(|o, n| unsafe { seam_c::vb_idscan_mrz(a.as_ptr(), a.len(), now, o, n) })
    }
    fn aamva(&self, a: &[u8]) -> Out {
        call_out(|o, n| unsafe { seam_c::vb_idscan_aamva(a.as_ptr(), a.len(), o, n) })
    }
    fn printed(&self, a: &[u8], b: &[u8]) -> Out {
        call_out(|o, n| unsafe {
            seam_c::vb_idscan_printed(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, n)
        })
    }
}

pub type MrzFn = unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32;
pub type OneFn = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
pub type TwoFn =
    unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;

/// The Blood library through the same symbols.
pub struct BloodSeam {
    pub lib: Lib,
    pub mrz: MrzFn,
    pub aamva: OneFn,
    pub printed: TwoFn,
}

impl BloodSeam {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load_or_skip() -> Option<BloodSeam> {
        let lib = Lib::load_or_skip("idscan")?;
        assert!(lib.reports_traps(), "the library does not report traps");
        for (name, own) in [
            ("vb_idscan_mrz", seam_c::vb_idscan_mrz as *const () as usize),
            ("vb_idscan_aamva", seam_c::vb_idscan_aamva as *const () as usize),
            ("vb_idscan_printed", seam_c::vb_idscan_printed as *const () as usize),
        ] {
            assert_ne!(lib.addr(name), Some(own), "{name} is the Rust reference's");
        }
        unsafe {
            Some(BloodSeam {
                mrz: lib.sym("vb_idscan_mrz").unwrap(),
                aamva: lib.sym("vb_idscan_aamva").unwrap(),
                printed: lib.sym("vb_idscan_printed").unwrap(),
                lib,
            })
        }
    }
}

impl Idscan for BloodSeam {
    fn mrz(&self, a: &[u8], now: u64) -> Out {
        self.lib
            .call(|o, n| unsafe { (self.mrz)(a.as_ptr(), a.len(), now, o, n) })
    }
    fn aamva(&self, a: &[u8]) -> Out {
        self.lib
            .call(|o, n| unsafe { (self.aamva)(a.as_ptr(), a.len(), o, n) })
    }
    fn printed(&self, a: &[u8], b: &[u8]) -> Out {
        self.lib.call(|o, n| unsafe {
            (self.printed)(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, n)
        })
    }
}
