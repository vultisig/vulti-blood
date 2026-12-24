//! A device that has fallen behind (docs/SPEC.md 6.36): what each device of
//! the vault is missing, from the watermark in its sync record, and what the
//! others do about it. One place decides, so every device decides the same.

use super::lib_rs::DeviceSeen;

/// A day, in seconds.
const DAY: u64 = 86_400;
/// Not seen for this long: ask on the other devices whether it is lost.
pub const UNSEEN_ASK: u64 = 30 * DAY;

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
}

/// `changes`: the `updated_at` of every entry version the vault holds
/// (bookkeeping records left out).
pub fn of_devices(devices: &[DeviceSeen], changes: &[u64]) -> Vec<DeviceBehind> {
    devices
        .iter()
        .map(|d| {
            let has = if d.watermark > 0 {
                d.watermark
            } else {
                d.synced_at
            };
            let newer: Vec<u64> = changes.iter().copied().filter(|&t| t > has).collect();
            DeviceBehind {
                id: d.id,
                name: d.name.clone(),
                last_seen: d.synced_at,
                missing: newer.len().min(u32::MAX as usize) as u32,
                oldest_missing: newer.iter().copied().min().unwrap_or(0),
            }
        })
        .collect()
}

/// The devices this device (`me`) asks about at `now`, from
/// `VaultContents.behind`: those not seen for `UNSEEN_ASK`, for "<name>
/// hasn't synced in a month. Still have it?" with Replace device. Every
/// other device asks the same. `roster`: the vault's device ids now (a
/// record of a device no longer in the roster is ignored).
pub fn unseen_devices(
    behind: Vec<DeviceBehind>,
    me: u8,
    roster: Vec<u8>,
    now: u64,
) -> Vec<DeviceBehind> {
    behind
        .into_iter()
        .filter(|d| d.id != me && roster.contains(&d.id))
        .filter(|d| now.saturating_sub(d.last_seen) >= UNSEEN_ASK)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOW: u64 = 100 * DAY;

    fn seen(id: u8, synced_at: u64, watermark: u64) -> DeviceSeen {
        DeviceSeen {
            id,
            name: format!("D{id}"),
            synced_at,
            watermark,
        }
    }

    #[test]
    fn a_device_misses_the_changes_newer_than_its_watermark() {
        let devices = [seen(1, 50, 40), seen(2, 60, 0)];
        let b = of_devices(&devices, &[10, 40, 45, 55, 70]);
        assert_eq!((b[0].missing, b[0].oldest_missing), (3, 45));
        // An old record without a watermark: its last sync stands in.
        assert_eq!((b[1].missing, b[1].oldest_missing), (1, 70));
    }

    fn behind(id: u8, last_seen: u64, missing: u32, oldest_missing: u64) -> DeviceBehind {
        DeviceBehind {
            id,
            name: format!("D{id}"),
            last_seen,
            missing,
            oldest_missing,
        }
    }

    #[test]
    fn a_month_unseen_is_asked_about_on_every_other_device() {
        let b = vec![
            behind(1, NOW, 0, 0),
            behind(2, NOW - DAY, 0, 0),
            behind(3, NOW - UNSEEN_ASK, 0, 0),
            behind(4, NOW - UNSEEN_ASK + 1, 9, 1),
        ];
        for me in [1, 2] {
            let a = unseen_devices(b.clone(), me, vec![1, 2, 3, 4], NOW);
            assert_eq!(a.iter().map(|d| d.id).collect::<Vec<_>>(), vec![3]);
        }
        assert!(
            unseen_devices(b, 3, vec![1, 2, 3], NOW).is_empty(),
            "never about itself"
        );
    }

    #[test]
    fn a_device_no_longer_in_the_roster_is_ignored() {
        let b = vec![behind(1, NOW, 0, 0), behind(3, 0, 9, 1)];
        assert!(unseen_devices(b, 1, vec![1, 2], NOW).is_empty());
    }
}
