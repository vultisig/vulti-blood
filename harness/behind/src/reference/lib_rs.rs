//! From vulti-ffi's lib.rs at the pin: a device's sync record, and the
//! statements of `UnlockedVault::reconcile` that fill `devices`,
//! `watermark` and `behind`. The items are copied as they are (`pub`,
//! UniFFI's attributes left out); `of_entries` holds the statements in
//! their order, `got.entries` being its argument.

use super::behind::{self, DeviceBehind};

/// The owner's devices.
pub const MEMBERS: [u8; 3] = [1, 2, 3];
const DEVICE_ENTRY_PREFIX: &str = "vulti-device-";

/// The four fields of `vulti_core::vault::Entry` the statements read.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Entry {
    pub id: String,
    pub username: String,
    pub updated_at: u64,
    pub notes: String,
}

/// The device id a device record is for, or None for any other entry.
fn device_of(id: &str) -> Option<u8> {
    id.strip_prefix(DEVICE_ENTRY_PREFIX)?.parse().ok()
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct DeviceSeen {
    pub id: u8,
    pub name: String,
    pub synced_at: u64,
    pub watermark: u64,
}

/// The three fields of `VaultContents`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Contents {
    pub devices: Vec<DeviceSeen>,
    pub watermark: u64,
    pub behind: Vec<DeviceBehind>,
}

/// `deleted`: `got.deleted`, each deleted entry's id and when it went.
pub fn of_entries(mut entries: Vec<Entry>, deleted: &[(String, u64)], now: u64) -> Contents {
    let records: Vec<behind::SeenRecord> = entries
        .iter()
        .filter_map(|e| {
            device_of(&e.id).map(|id| behind::SeenRecord {
                id,
                name: e.username.clone(),
                updated_at: e.updated_at,
                notes: e.notes.clone(),
            })
        })
        .collect();
    entries.retain(|e| device_of(&e.id).is_none());
    // (Here reconcile takes out its other bookkeeping records; the ids of
    // all of them start with `vulti-`, so the filter below drops them too.)
    let changes: Vec<u64> = entries
        .iter()
        .map(|e| (&e.id, e.updated_at))
        .chain(deleted.iter().map(|(id, at)| (id, *at)))
        .filter(|(id, _)| !id.starts_with("vulti-"))
        .map(|(_, at)| at)
        .collect();
    let watermark = changes.iter().copied().max().unwrap_or(0);
    let seen = behind::read_records(&records, watermark, now);
    let behind = behind::of_devices(&seen, &changes);
    let devices = seen.into_iter().map(|s| s.device).collect();
    Contents {
        devices,
        watermark,
        behind,
    }
}
