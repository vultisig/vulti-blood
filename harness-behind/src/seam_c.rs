//! The C side of the seam (seam/behind.h): the Rust reference exported
//! under the header's symbols, and [`Seam`], which calls either side's.

use crate::{Behind, RustRef};
use vb_kit::{call_out, slice, write_out, Lib, Out, Trap, VB_NONE};

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_behind_unseen_devices(
    behind: *const u8,
    behind_len: usize,
    me: u64,
    roster: *const u8,
    roster_len: usize,
    now: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(behind), Some(roster)) = (slice(behind, behind_len), slice(roster, roster_len)) else {
        return VB_NONE;
    };
    write_out(RustRef.unseen_devices(behind, me, roster, now).as_deref(), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_behind_of_devices(
    devices: *const u8,
    devices_len: usize,
    changes: *const u8,
    changes_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(devices), Some(changes)) = (slice(devices, devices_len), slice(changes, changes_len)) else {
        return VB_NONE;
    };
    write_out(RustRef.of_devices(devices, changes).as_deref(), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_behind_of_entries(
    entries: *const u8,
    entries_len: usize,
    deleted: *const u8,
    deleted_len: usize,
    now: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(entries), Some(deleted)) = (slice(entries, entries_len), slice(deleted, deleted_len)) else {
        return VB_NONE;
    };
    write_out(RustRef.of_entries(entries, deleted, now).as_deref(), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_behind_unrecorded_devices(
    devices: *const u8,
    devices_len: usize,
    roster: *const u8,
    roster_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(devices), Some(roster)) = (slice(devices, devices_len), slice(roster, roster_len)) else {
        return VB_NONE;
    };
    write_out(RustRef.unrecorded_devices(devices, roster).as_deref(), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_behind_written_over(
    updated_at: u64,
    notes: *const u8,
    notes_len: usize,
    held: u64,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let Some(notes) = slice(notes, notes_len) else {
        return VB_NONE;
    };
    write_out(RustRef.written_over(updated_at, notes, held).as_deref(), out, out_cap)
}

pub type UnseenFn =
    unsafe extern "C" fn(*const u8, usize, u64, *const u8, usize, u64, *mut u8, usize) -> i32;
pub type OfDevicesFn = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;
pub type OfEntriesFn = unsafe extern "C" fn(*const u8, usize, *const u8, usize, u64, *mut u8, usize) -> i32;
pub type WrittenOverFn = unsafe extern "C" fn(u64, *const u8, usize, u64, *mut u8, usize) -> i32;

/// One side's five symbols.
pub struct Seam {
    /// The Blood library; none for the reference.
    pub lib: Option<Lib>,
    pub unseen: UnseenFn,
    pub of_devices: OfDevicesFn,
    pub of_entries: OfEntriesFn,
    pub unrecorded: OfDevicesFn,
    pub written_over: WrittenOverFn,
}

impl Seam {
    /// The reference through its C exports.
    pub fn rust() -> Seam {
        Seam {
            lib: None,
            unseen: vb_behind_unseen_devices,
            of_devices: vb_behind_of_devices,
            of_entries: vb_behind_of_entries,
            unrecorded: vb_behind_unrecorded_devices,
            written_over: vb_behind_written_over,
        }
    }

    /// The Blood library. `None`, with a printed note, when it is not
    /// built; a panic then with `VB_REQUIRE_BLOOD=1`.
    pub fn blood_or_skip() -> Option<Seam> {
        let lib = Lib::load_or_skip("behind")?;
        assert!(lib.reports_traps(), "the library does not report traps");
        // The library's own symbols, not this crate's under the same names.
        for (name, ours) in [
            ("vb_behind_unseen_devices", vb_behind_unseen_devices as *const () as usize),
            ("vb_behind_of_devices", vb_behind_of_devices as *const () as usize),
            ("vb_behind_of_entries", vb_behind_of_entries as *const () as usize),
            ("vb_behind_unrecorded_devices", vb_behind_unrecorded_devices as *const () as usize),
            ("vb_behind_written_over", vb_behind_written_over as *const () as usize),
        ] {
            assert!(lib.addr(name).is_some_and(|a| a != ours), "{name}");
        }
        lib.enter_thread();
        unsafe {
            Some(Seam {
                unseen: lib.sym("vb_behind_unseen_devices").unwrap(),
                of_devices: lib.sym("vb_behind_of_devices").unwrap(),
                of_entries: lib.sym("vb_behind_of_entries").unwrap(),
                unrecorded: lib.sym("vb_behind_unrecorded_devices").unwrap(),
                written_over: lib.sym("vb_behind_written_over").unwrap(),
                lib: Some(lib),
            })
        }
    }

    fn call(&self, f: impl FnMut(*mut u8, usize) -> i32) -> Option<Vec<u8>> {
        let out: Out = match &self.lib {
            Some(lib) => lib.call(f),
            None => call_out(f),
        };
        out.into_bytes()
    }

    /// The trap of the last call that trapped, once.
    pub fn take_trap(&self) -> Option<Trap> {
        self.lib.as_ref()?.take_trap()
    }

    /// Calls that trapped so far.
    pub fn traps(&self) -> u64 {
        self.lib.as_ref().map_or(0, Lib::traps)
    }
}

impl Behind for Seam {
    fn unseen_devices(&self, b: &[u8], me: u64, r: &[u8], now: u64) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.unseen)(b.as_ptr(), b.len(), me, r.as_ptr(), r.len(), now, out, cap)
        })
    }

    fn of_devices(&self, d: &[u8], c: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.of_devices)(d.as_ptr(), d.len(), c.as_ptr(), c.len(), out, cap)
        })
    }

    fn of_entries(&self, e: &[u8], d: &[u8], now: u64) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.of_entries)(e.as_ptr(), e.len(), d.as_ptr(), d.len(), now, out, cap)
        })
    }

    fn unrecorded_devices(&self, d: &[u8], r: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.unrecorded)(d.as_ptr(), d.len(), r.as_ptr(), r.len(), out, cap)
        })
    }

    fn written_over(&self, at: u64, n: &[u8], held: u64) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe { (self.written_over)(at, n.as_ptr(), n.len(), held, out, cap) })
    }
}
