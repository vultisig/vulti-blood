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
    fn of_entries(&self, entries: &[u8]) -> Option<Vec<u8>>;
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
        Some(write_behind(&behind::of_devices(&read_seen(devices)?, &read_times(changes)?)))
    }

    fn of_entries(&self, entries: &[u8]) -> Option<Vec<u8>> {
        Some(write_contents(&lib_rs::of_entries(read_entries(entries)?)))
    }
}
