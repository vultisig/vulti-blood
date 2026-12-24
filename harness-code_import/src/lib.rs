//! The `code_import` seam (seam/code_import.h): the Rust reference
//! (Vulti's own `code_import` at the pin, called as it is), its C exports,
//! and the Blood library behind the same symbols.
//!
//! Everything here is a one-time code's secret in real life: a mismatch
//! prints inputs, so only ever feed it generated ones.

pub mod blood;
pub mod gen;
pub mod reference;
pub mod seam_c;
pub mod vectors;

/// One call of the seam.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Case {
    /// `vb_code_import_migration`: a link.
    Migration(Vec<u8>),
    /// `vb_code_import_export`: a file.
    Export(Vec<u8>),
    /// `vb_code_import_plan`: entries, roots, codes.
    Plan(Vec<u8>, Vec<u8>, Vec<u8>),
}

impl Case {
    pub fn op(&self) -> &'static str {
        match self {
            Case::Migration(_) => "migration",
            Case::Export(_) => "export",
            Case::Plan(..) => "plan",
        }
    }

    pub fn inputs(&self) -> Vec<&[u8]> {
        match self {
            Case::Migration(a) | Case::Export(a) => vec![a],
            Case::Plan(a, b, c) => vec![a, b, c],
        }
    }

    pub fn from_parts(op: &str, mut parts: Vec<Vec<u8>>) -> Option<Case> {
        Some(match (op, parts.len()) {
            ("migration", 1) => Case::Migration(parts.remove(0)),
            ("export", 1) => Case::Export(parts.remove(0)),
            ("plan", 3) => {
                let c = parts.pop()?;
                let b = parts.pop()?;
                Case::Plan(parts.pop()?, b, c)
            }
            _ => return None,
        })
    }
}

/// An implementation of the seam.
pub trait Seam {
    fn call(&self, case: &Case) -> vb_kit::Out;
    /// The trap of the last call, if it had one.
    fn trap(&self) -> Option<vb_kit::Trap> {
        None
    }
}
