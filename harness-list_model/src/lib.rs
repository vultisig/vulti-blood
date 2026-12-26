//! The harness for `list_model` (seam/list_model.h). The reference is
//! vulti-core's own `list_model` at the pin (core.rs); the Blood library is
//! called through its C seam, one function for each question.
//!
//! `model`, `gen` and `nasty` make the vaults and asks. Before the core had the
//! list the references were the apps' own Kotlin and Swift, run as programs
//! (`refs`), and `rule` was the behaviour the port was held to: harness-list-rust
//! compares the apps with the core by them, and by `compare`. Of `rule` the
//! port still answers to the Recent record, which the core has no part in.

pub mod compare;
pub mod core;
pub mod gen;
pub mod model;
pub mod nasty;
pub mod refs;
pub mod rule;
pub mod vectors;

use crate::core::Arg;
use vb_kit::{Lib, Out};

type P = *const u8;
type S1 = unsafe extern "C" fn(P, usize, *mut u8, usize) -> i32;
type S2 = unsafe extern "C" fn(P, usize, P, usize, *mut u8, usize) -> i32;
type S3 = unsafe extern "C" fn(P, usize, P, usize, P, usize, *mut u8, usize) -> i32;
type S4 = unsafe extern "C" fn(P, usize, P, usize, P, usize, P, usize, *mut u8, usize) -> i32;
type N1 = unsafe extern "C" fn(u64, P, usize, *mut u8, usize) -> i32;

/// The Blood library behind the seam.
pub struct Blood {
    pub lib: Lib,
}

impl Blood {
    /// Not built is a panic.
    pub fn load() -> Blood {
        let lib = Lib::load_or_skip("list_model").unwrap();
        assert!(lib.reports_traps(), "the library does not report traps");
        Blood { lib }
    }

    /// `vb_list_model_<op>` with `args`, `list` where one is [`Arg::List`].
    pub fn ask(&self, op: &str, list: &[u8], args: &[Arg]) -> Out {
        let name = format!("vb_list_model_{op}");
        if let [Arg::Number(n), Arg::Bytes(a)] = args {
            // The seam's only function with a number (seam/list_model.h).
            let f: N1 = unsafe { self.lib.sym(&name) }.unwrap();
            return self.lib.call(|o, cap| unsafe { f(*n, a.as_ptr(), a.len(), o, cap) });
        }
        let s: Vec<&[u8]> = args
            .iter()
            .map(|a| match a {
                Arg::List => list,
                Arg::Bytes(b) => b,
                Arg::Number(_) => panic!("{op}: a number where none is"),
            })
            .collect();
        // As many slices as the function takes; each pointer has its own length.
        unsafe {
            match s[..] {
                [a] => {
                    let f: S1 = self.lib.sym(&name).unwrap();
                    self.lib.call(|o, cap| f(a.as_ptr(), a.len(), o, cap))
                }
                [a, b] => {
                    let f: S2 = self.lib.sym(&name).unwrap();
                    self.lib.call(|o, cap| f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, cap))
                }
                [a, b, c] => {
                    let f: S3 = self.lib.sym(&name).unwrap();
                    self.lib.call(|o, cap| f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), o, cap))
                }
                [a, b, c, d] => {
                    let f: S4 = self.lib.sym(&name).unwrap();
                    self.lib.call(|o, cap| f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), d.as_ptr(), d.len(), o, cap))
                }
                _ => panic!("{op}: {} slices", s.len()),
            }
        }
    }
}
