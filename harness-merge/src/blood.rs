//! The Blood library through the same symbols.

use crate::seam_c::{Fn1, Fn2};
use crate::Merge;
use vb_kit::{Lib, Trap};

pub struct Blood {
    lib: Lib,
    entry: Fn1,
    stamp: Fn2,
    compact: Fn1,
    normal: Fn1,
    stamped: Fn2,
    versions: Fn1,
    combine: Fn2,
}

impl Blood {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load_or_skip() -> Option<Blood> {
        let lib = Lib::load_or_skip("merge")?;
        assert!(lib.reports_traps(), "the library does not report traps");
        // The signatures of seam/merge.h.
        unsafe {
            Some(Blood {
                entry: lib.sym("vb_merge_entry").unwrap(),
                stamp: lib.sym("vb_merge_stamp").unwrap(),
                compact: lib.sym("vb_merge_compact").unwrap(),
                normal: lib.sym("vb_merge_normal").unwrap(),
                stamped: lib.sym("vb_merge_stamped").unwrap(),
                versions: lib.sym("vb_merge_versions").unwrap(),
                combine: lib.sym("vb_merge_combine").unwrap(),
                lib,
            })
        }
    }

    /// The trap of the last call that had one.
    pub fn take_trap(&self) -> Option<Trap> {
        self.lib.take_trap()
    }

    pub fn traps(&self) -> u64 {
        self.lib.traps()
    }

    pub fn lib(&self) -> &Lib {
        &self.lib
    }

    /// merge.normal, which is not among the operations of [`Merge`].
    pub fn normal(&self, entry: &[u8]) -> Option<Vec<u8>> {
        self.one(self.normal, entry)
    }

    fn one(&self, f: Fn1, a: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|p, cap| unsafe { f(a.as_ptr(), a.len(), p, cap) })
            .into_bytes()
    }

    fn two(&self, f: Fn2, a: &[u8], b: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|p, cap| unsafe { f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), p, cap) })
            .into_bytes()
    }
}

impl Merge for Blood {
    fn entry(&self, entry: &[u8]) -> Option<Vec<u8>> {
        self.one(self.entry, entry)
    }
    fn stamp(&self, entry: &[u8], field: &[u8]) -> Option<Vec<u8>> {
        self.two(self.stamp, entry, field)
    }
    fn compact(&self, entry: &[u8]) -> Option<Vec<u8>> {
        self.one(self.compact, entry)
    }
    fn stamped(&self, entry: &[u8], previous: &[u8]) -> Option<Vec<u8>> {
        self.two(self.stamped, entry, previous)
    }
    fn versions(&self, versions: &[u8]) -> Option<Vec<u8>> {
        self.one(self.versions, versions)
    }
    fn combine(&self, logins: &[u8], domains: &[u8]) -> Option<Vec<u8>> {
        self.two(self.combine, logins, domains)
    }
}
