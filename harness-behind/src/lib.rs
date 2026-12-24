//! The parity harness of `behind` (seam/behind.h): the Rust reference,
//! called directly ([`RustRef`]) and through its C exports ([`Seam::rust`]),
//! and the Blood library through the same symbols ([`Seam::blood_or_skip`]).

pub mod frames;
pub mod gen;
pub mod reference;
pub mod seam_c;
pub mod vectors;

pub use seam_c::Seam;

use frames::*;
use reference::{behind, lib_rs};

/// The seam's operations: inputs as they cross, `None` for `VB_NONE`.
pub trait Behind {
    fn unseen_devices(&self, records: &[u8], me: u64, roster: &[u8], now: u64) -> Option<Vec<u8>>;
    fn of_devices(&self, devices: &[u8], changes: &[u8]) -> Option<Vec<u8>>;
    fn of_entries(&self, entries: &[u8], deleted: &[u8], now: u64) -> Option<Vec<u8>>;
    fn unrecorded_devices(&self, devices: &[u8], roster: &[u8]) -> Option<Vec<u8>>;
    fn written_over(&self, updated_at: u64, notes: &[u8], held: u64) -> Option<Vec<u8>>;
}

/// Vulti's own code at the pin (src/reference).
pub struct RustRef;

impl Behind for RustRef {
    fn unseen_devices(&self, records: &[u8], me: u64, roster: &[u8], now: u64) -> Option<Vec<u8>> {
        let records = read_behind(records)?;
        let me = u8::try_from(me).ok()?;
        Some(write_behind(&behind::unseen_devices(records, me, roster.to_vec(), now)))
    }

    fn of_devices(&self, devices: &[u8], changes: &[u8]) -> Option<Vec<u8>> {
        Some(write_behind(&behind::of_devices(&read_read(devices)?, &read_times(changes)?)))
    }

    fn of_entries(&self, entries: &[u8], deleted: &[u8], now: u64) -> Option<Vec<u8>> {
        Some(write_contents(&lib_rs::of_entries(read_entries(entries)?, &read_deleted(deleted)?, now)))
    }

    fn unrecorded_devices(&self, devices: &[u8], roster: &[u8]) -> Option<Vec<u8>> {
        let ids = behind::unrecorded_devices(read_seen(devices)?, roster.to_vec());
        Some(vb_kit::Frame::new().bytes(&ids).clone().into_vec())
    }

    fn written_over(&self, updated_at: u64, notes: &[u8], held: u64) -> Option<Vec<u8>> {
        let notes = std::str::from_utf8(notes).ok()?.to_owned();
        let (at, notes) = behind::written_over(updated_at, notes, held);
        let mut f = vb_kit::Frame::new();
        f.u64(at).str(&notes);
        Some(f.into_vec())
    }
}
