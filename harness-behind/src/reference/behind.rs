//! A device that has fallen behind (docs/SPEC.md 6.36): what each device of
//! the vault is missing, from the watermark in its sync record, and what the
//! others do about it. One place decides, so every device decides the same.

use super::lib_rs::{DeviceSeen, MEMBERS};

/// A day, in seconds.
const DAY: u64 = 86_400;
/// Not seen for this long: ask on the other devices whether it is lost.
pub const UNSEEN_ASK: u64 = 30 * DAY;
/// How far ahead of this device's clock a time may be and still be believed:
/// a clock in the wrong time zone, not one set to another week.
pub const CLOCK_SLACK: u64 = DAY;
/// The last second of the year 9999. No sync is said to be later, so the
/// apps can add to it.
pub const LAST_TIME: u64 = 253_402_300_799;

/// Whether member `id` is one of the owner's devices, which sync: not an
/// emergency key (4, 5) nor a co-signer (6 to 15), which never do
/// (SPEC.md 6.35).
fn syncs(id: u8) -> bool {
    MEMBERS.contains(&id)
}

/// What one device of the vault is missing, as the vault's records show it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct DeviceBehind {
    pub id: u8,
    pub name: String,
    /// Unix seconds of its last sync (its record's `synced_at`).
    pub last_seen: u64,
    /// Changes newer than its watermark.
    pub missing: u32,
    /// When the oldest of them was made (Unix seconds); 0 when none.
    pub oldest_missing: u64,
    /// Its watermark cannot be read, so what it has is not known: `missing`
    /// counts every change of the vault, the most it can be.
    pub unknown: bool,
}

/// The notes of a sync record.
#[derive(serde::Serialize, serde::Deserialize)]
struct SeenNote {
    w: u64,
    /// When it synced, in a record whose `updated_at` is not that time but
    /// only later than the record it replaces ([`written_over`]).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    s: Option<u64>,
}

/// The notes that hold `watermark`; none for 0.
pub fn seen_note(watermark: u64) -> String {
    if watermark == 0 {
        return String::new();
    }
    note_text(watermark, None)
}

fn note_text(w: u64, s: Option<u64>) -> String {
    serde_json::to_string(&SeenNote { w, s }).unwrap_or_default()
}

/// The time of the sync a record tells of.
pub fn synced_at(updated_at: u64, notes: &str) -> u64 {
    let said = serde_json::from_str::<SeenNote>(notes)
        .ok()
        .and_then(|n| n.s);
    said.map_or(updated_at, |s| s.min(updated_at))
        .min(LAST_TIME)
}

/// A sync record, `updated_at` and `notes`, as it must be written to
/// replace the vault's own of `held`. The newest `updated_at` wins on every
/// device, so a record written while a clock was years ahead would win for
/// years: the new one goes just past it and keeps its real time in its
/// notes. A device from before this reads the `updated_at`, as it did.
pub fn written_over(updated_at: u64, notes: String, held: u64) -> (u64, String) {
    if updated_at > held {
        return (updated_at, notes);
    }
    let w = serde_json::from_str::<SeenNote>(&notes).map_or(0, |n| n.w);
    let s = synced_at(updated_at, &notes);
    (held.saturating_add(1), note_text(w, Some(s)))
}

/// Whether `t` is too far ahead of `now` to be true.
pub fn ahead(t: u64, now: u64) -> bool {
    t > now.saturating_add(CLOCK_SLACK)
}

/// Whether `now` can judge records that say they synced at `times`. Two
/// ahead of it and none lately mean that this device's own clock is behind,
/// not that theirs were ahead.
fn can_judge(times: &[u64], now: u64) -> bool {
    let lately = |t: u64| !ahead(t, now) && now.saturating_sub(t) < UNSEEN_ASK;
    times.iter().filter(|&&t| ahead(t, now)).count() < 2 || times.iter().any(|&t| lately(t))
}

/// When a device last synced: `said`, unless its clock was wrong then, ahead
/// of `now` or behind a change it already held (`watermark`). That change is
/// the latest it is known to have synced since; with none it is not known, 0.
fn believed(said: u64, watermark: u64, now: u64) -> u64 {
    if !ahead(said, now) && !ahead(watermark, said) {
        said
    } else if !ahead(watermark, now) {
        watermark
    } else if !ahead(said, now) {
        said
    } else {
        0
    }
}

/// A device's sync record as the vault holds it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SeenRecord {
    pub id: u8,
    pub name: String,
    pub updated_at: u64,
    pub notes: String,
}

/// A sync record, read.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Seen {
    pub device: DeviceSeen,
    /// Its watermark is damaged (`device.watermark` is 0 then).
    pub unknown: bool,
}

/// The vault's sync records, read, by device id: each device once, its
/// newest record, whatever order they come in. `newest`: the vault's newest
/// change; `now`: this device's clock.
pub fn read_records(records: &[SeenRecord], newest: u64, now: u64) -> Vec<Seen> {
    let times: Vec<u64> = records
        .iter()
        .map(|r| synced_at(r.updated_at, &r.notes))
        .collect();
    let judge = can_judge(&times, now);
    let mut seen: Vec<Seen> = records
        .iter()
        .map(|r| {
            // No notes: a record from before watermarks. Any others hold one.
            let note = serde_json::from_str::<SeenNote>(&r.notes);
            let mut unknown = note.is_err() && !r.notes.is_empty();
            let mut watermark = note.map_or(0, |n| n.w);
            let mut at = synced_at(r.updated_at, &r.notes);
            if judge {
                // A change of the far future that the vault has not got.
                if watermark > newest && ahead(watermark, now) {
                    (watermark, unknown) = (0, true);
                }
                let told = at;
                at = believed(told, watermark, now);
                // From before watermarks, and its time is no use either.
                unknown |= watermark == 0 && at != told;
            }
            Seen {
                device: DeviceSeen {
                    id: r.id,
                    name: r.name.clone(),
                    synced_at: at,
                    watermark,
                },
                unknown,
            }
        })
        .collect();
    seen.sort_by(|a, b| {
        let (x, y) = (&a.device, &b.device);
        (x.id.cmp(&y.id))
            .then(y.synced_at.cmp(&x.synced_at))
            .then(y.watermark.cmp(&x.watermark))
            .then_with(|| x.name.cmp(&y.name))
            .then(a.unknown.cmp(&b.unknown))
    });
    seen.dedup_by_key(|s| s.device.id);
    seen
}

/// A count as the record holds it: past `u32::MAX` it stays there.
fn capped(count: usize) -> u32 {
    u32::try_from(count).unwrap_or(u32::MAX)
}

/// `changes`: the `updated_at` of every entry the vault holds, a deleted
/// one's being when it was deleted (bookkeeping records left out).
pub fn of_devices(devices: &[Seen], changes: &[u64]) -> Vec<DeviceBehind> {
    devices
        .iter()
        .map(|s| {
            let d = &s.device;
            let has = if s.unknown {
                // Nothing for certain. Too many missing is a needless sync;
                // too few hides that the device needs one.
                0
            } else if d.watermark > 0 {
                d.watermark
            } else {
                d.synced_at
            };
            let newer: Vec<u64> = changes.iter().copied().filter(|&t| t > has).collect();
            DeviceBehind {
                id: d.id,
                name: d.name.clone(),
                last_seen: d.synced_at,
                missing: capped(newer.len()),
                oldest_missing: newer.iter().copied().min().unwrap_or(0),
                unknown: s.unknown,
            }
        })
        .collect()
}

/// The devices this device (`me`) asks about at `now`, from
/// `VaultContents.behind`: those not seen for `UNSEEN_ASK`, for "<name>
/// hasn't synced in a month. Still have it?" with Replace device. Every
/// other device asks the same. `roster`: the vault's device ids now (a
/// record of a device no longer in the roster is ignored); a co-signer or an
/// emergency key in it is never asked about. Sorted by id, each device
/// once (its newest record counts), whatever order they come in.
pub fn unseen_devices(
    behind: Vec<DeviceBehind>,
    me: u8,
    roster: Vec<u8>,
    now: u64,
) -> Vec<DeviceBehind> {
    let mut behind = behind;
    behind.sort_by(|a, b| {
        let newest_first = b.last_seen.cmp(&a.last_seen);
        (a.id.cmp(&b.id))
            .then(newest_first)
            .then_with(|| a.name.cmp(&b.name))
            .then_with(|| a.missing.cmp(&b.missing))
            .then_with(|| a.oldest_missing.cmp(&b.oldest_missing))
            .then(b.unknown.cmp(&a.unknown))
    });
    behind.dedup_by_key(|d| d.id);
    behind
        .into_iter()
        .filter(|d| d.id != me && syncs(d.id) && roster.contains(&d.id))
        .filter(|d| now.saturating_sub(d.last_seen) >= UNSEEN_ASK)
        .collect()
}

/// The devices of `roster` that have no sync record in `devices`
/// (`VaultContents.devices`), sorted by id: one that joined and never
/// synced, so that nothing says when it was last seen. An app writes each
/// a record (`device_entry`) dated now, as it does for a locked device it
/// hosts, and `unseen_devices` asks about it a month on; the device's own
/// first sync replaces the record.
pub fn unrecorded_devices(devices: Vec<DeviceSeen>, roster: Vec<u8>) -> Vec<u8> {
    let mut ids = roster;
    ids.sort_unstable();
    ids.dedup();
    ids.retain(|&id| syncs(id) && !devices.iter().any(|d| d.id == id));
    ids
}
