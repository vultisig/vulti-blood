//! From vulti-ffi's lib.rs at the pin: a device's sync record, and the
//! statements of `UnlockedVault::reconcile` that fill `devices`,
//! `watermark` and `behind`. The items are copied as they are (`pub`,
//! UniFFI's attributes left out); `of_entries` holds the statements in
//! their order, `got.entries` being its argument.

use super::behind::{self, DeviceBehind};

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

#[derive(serde::Serialize, serde::Deserialize)]
struct SeenNote {
    w: u64,
}

/// The three fields of `VaultContents`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Contents {
    pub devices: Vec<DeviceSeen>,
    pub watermark: u64,
    pub behind: Vec<DeviceBehind>,
}

pub fn of_entries(mut entries: Vec<Entry>) -> Contents {
    let mut devices: Vec<DeviceSeen> = entries
        .iter()
        .filter_map(|e| {
            device_of(&e.id).map(|id| DeviceSeen {
                id,
                name: e.username.clone(),
                synced_at: e.updated_at,
                watermark: serde_json::from_str::<SeenNote>(&e.notes).map_or(0, |n| n.w),
            })
        })
        .collect();
    devices.sort_by_key(|d| d.id);
    entries.retain(|e| device_of(&e.id).is_none());
    // (Here reconcile takes out its other bookkeeping records; the ids of
    // all of them start with `vulti-`, so the filter below drops them too.)
    let changes: Vec<u64> = entries
        .iter()
        .filter(|e| !e.id.starts_with("vulti-"))
        .map(|e| e.updated_at)
        .collect();
    let watermark = changes.iter().copied().max().unwrap_or(0);
    let behind = behind::of_devices(&devices, &changes);
    Contents {
        devices,
        watermark,
        behind,
    }
}
