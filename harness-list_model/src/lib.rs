//! The three-way harness for `list_model` (seam/list_model.h). There is no
//! Rust reference: the references are the apps' own Kotlin and Swift, run as
//! programs over a file of cases (`refs`), and `rule` is the defined
//! behaviour the Blood port is held to, written a second time in Rust.

pub mod compare;
pub mod gen;
pub mod model;
pub mod refs;
pub mod rule;
pub mod vectors;

use model::*;
use vb_kit::{Lib, Out};

type Two = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;

/// The Blood library behind the seam.
pub struct Blood {
    pub lib: Lib,
    ops: [Two; 5],
}

impl Blood {
    /// `None` with a printed note when it is not built.
    pub fn load() -> Option<Blood> {
        let lib = Lib::load_or_skip("list_model")?;
        let f = |n: &str| unsafe { lib.sym::<Two>(n) }.unwrap();
        let ops = [
            f("vb_list_model_view"),
            f("vb_list_model_site"),
            f("vb_list_model_files"),
            f("vb_list_model_used"),
            f("vb_list_model_text"),
        ];
        Some(Blood { lib, ops })
    }

    pub fn raw(&self, op: u8, vault: &[u8], ask: &[u8]) -> Out {
        let f = self.ops[op as usize];
        self.lib
            .call(|o, cap| unsafe { f(vault.as_ptr(), vault.len(), ask.as_ptr(), ask.len(), o, cap) })
    }

    pub fn run(&self, c: &Case) -> Out {
        self.raw(c.ask.op(), &seam_vault(&c.vault), &c.ask.frame())
    }
}
