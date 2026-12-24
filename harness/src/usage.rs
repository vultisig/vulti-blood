//! The seam for `vulti_core::usage` (seam/usage.h): the three operations
//! as bytes in, bytes out, and the Rust reference behind them.
//!
//! A record's notes cross as they are (the module's own JSON). Everything
//! else is framed ([`frame`]): integers little-endian, a byte string as
//! its u32 length then its bytes, a list as its u32 count then its items.

use vulti_core::usage::{self, Record};

/// One implementation of the seam. `None` is the header's `VB_NONE`.
pub trait Usage {
    /// `prev`: notes, or empty. `own`: [`frame::own`]. The new notes.
    fn add(&self, prev: &[u8], own: &[u8], now: u64) -> Option<Vec<u8>>;
    /// `records`: [`frame::records`]. An [`frame::EntryOut`], framed.
    fn entry(&self, records: &[u8], id: &[u8], now: u64) -> Option<Vec<u8>>;
    /// A [`frame::SummaryOut`], framed.
    fn summary(&self, records: &[u8], now: u64) -> Option<Vec<u8>>;
}

/// The frames of seam/usage.h, written and read.
pub mod frame {
    /// A reader over a frame; every read is `None` past the end.
    pub struct Reader<'a>(pub &'a [u8]);

    impl<'a> Reader<'a> {
        pub fn take(&mut self, n: usize) -> Option<&'a [u8]> {
            if n > self.0.len() {
                return None;
            }
            let (a, b) = self.0.split_at(n);
            self.0 = b;
            Some(a)
        }
        pub fn u8(&mut self) -> Option<u8> {
            Some(self.take(1)?[0])
        }
        pub fn u32(&mut self) -> Option<u32> {
            Some(u32::from_le_bytes(self.take(4)?.try_into().ok()?))
        }
        pub fn u64(&mut self) -> Option<u64> {
            Some(u64::from_le_bytes(self.take(8)?.try_into().ok()?))
        }
        /// A byte string: its u32 length, then its bytes.
        pub fn bytes(&mut self) -> Option<&'a [u8]> {
            let n = self.u32()? as usize;
            self.take(n)
        }
        pub fn done(&self) -> bool {
            self.0.is_empty()
        }
    }

    fn put_bytes(out: &mut Vec<u8>, b: &[u8]) {
        out.extend_from_slice(&(b.len() as u32).to_le_bytes());
        out.extend_from_slice(b);
    }

    /// A device's own uses: count, then (u64 seconds, id) each.
    pub fn own<S: AsRef<[u8]>>(uses: &[(S, u64)]) -> Vec<u8> {
        let mut out = (uses.len() as u32).to_le_bytes().to_vec();
        for (id, t) in uses {
            out.extend_from_slice(&t.to_le_bytes());
            put_bytes(&mut out, id.as_ref());
        }
        out
    }

    /// The devices' records: count, then (u8 device, notes) each.
    pub fn records<S: AsRef<[u8]>>(recs: &[(u8, S)]) -> Vec<u8> {
        let mut out = (recs.len() as u32).to_le_bytes().to_vec();
        for (device, notes) in recs {
            out.push(*device);
            put_bytes(&mut out, notes.as_ref());
        }
        out
    }

    /// `entry`'s result: u32 total, u32 recent, u64 last use, the months
    /// (count, then u32 each), the devices (count, then u8 and u32 each).
    #[derive(Clone, Debug, PartialEq, Eq)]
    pub struct EntryOut {
        pub total: u32,
        pub recent: u32,
        pub last_used: u64,
        pub months: Vec<u32>,
        pub devices: Vec<(u8, u32)>,
    }

    impl EntryOut {
        pub fn write(&self) -> Vec<u8> {
            let mut out = Vec::new();
            out.extend_from_slice(&self.total.to_le_bytes());
            out.extend_from_slice(&self.recent.to_le_bytes());
            out.extend_from_slice(&self.last_used.to_le_bytes());
            out.extend_from_slice(&(self.months.len() as u32).to_le_bytes());
            for m in &self.months {
                out.extend_from_slice(&m.to_le_bytes());
            }
            out.extend_from_slice(&(self.devices.len() as u32).to_le_bytes());
            for (d, c) in &self.devices {
                out.push(*d);
                out.extend_from_slice(&c.to_le_bytes());
            }
            out
        }

        pub fn read(b: &[u8]) -> Option<EntryOut> {
            let mut r = Reader(b);
            let (total, recent, last_used) = (r.u32()?, r.u32()?, r.u64()?);
            let mut months = Vec::new();
            for _ in 0..r.u32()? {
                months.push(r.u32()?);
            }
            let mut devices = Vec::new();
            for _ in 0..r.u32()? {
                devices.push((r.u8()?, r.u32()?));
            }
            r.done().then_some(EntryOut { total, recent, last_used, months, devices })
        }
    }

    /// `summary`'s result: u8 whether there is a `since`, u64 `since`
    /// (0 without), then the entries in bytewise order of their ids
    /// (count, then id, u32 recent, u64 last use each).
    #[derive(Clone, Debug, PartialEq, Eq)]
    pub struct SummaryOut {
        pub since: Option<u64>,
        pub entries: Vec<(Vec<u8>, u32, u64)>,
    }

    impl SummaryOut {
        pub fn write(&self) -> Vec<u8> {
            let mut out = vec![self.since.is_some() as u8];
            out.extend_from_slice(&self.since.unwrap_or(0).to_le_bytes());
            out.extend_from_slice(&(self.entries.len() as u32).to_le_bytes());
            for (id, recent, last) in &self.entries {
                put_bytes(&mut out, id);
                out.extend_from_slice(&recent.to_le_bytes());
                out.extend_from_slice(&last.to_le_bytes());
            }
            out
        }

        pub fn read(b: &[u8]) -> Option<SummaryOut> {
            let mut r = Reader(b);
            let (has, since) = (r.u8()?, r.u64()?);
            let mut entries = Vec::new();
            for _ in 0..r.u32()? {
                entries.push((r.bytes()?.to_vec(), r.u32()?, r.u64()?));
            }
            (r.done() && has <= 1).then_some(SummaryOut { since: (has == 1).then_some(since), entries })
        }
    }
}

/// Vulti's Rust, at the pin.
pub struct RustRef;

/// The devices' records. Notes that are not a record are skipped, as the
/// apps skip them; a frame that is short, or has bytes left over, is not
/// one.
fn records(src: &[u8]) -> Option<Vec<(u8, Record)>> {
    let mut r = frame::Reader(src);
    let mut out = Vec::new();
    for _ in 0..r.u32()? {
        let device = r.u8()?;
        let notes = r.bytes()?;
        if let Some(rec) = std::str::from_utf8(notes).ok().and_then(Record::parse) {
            out.push((device, rec));
        }
    }
    r.done().then_some(out)
}

impl Usage for RustRef {
    fn add(&self, prev: &[u8], own: &[u8], now: u64) -> Option<Vec<u8>> {
        let prev = if prev.is_empty() {
            None
        } else {
            Some(Record::parse(std::str::from_utf8(prev).ok()?)?)
        };
        let mut r = frame::Reader(own);
        let mut uses = Vec::new();
        for _ in 0..r.u32()? {
            let t = r.u64()?;
            uses.push((std::str::from_utf8(r.bytes()?).ok()?.to_string(), t));
        }
        if !r.done() {
            return None;
        }
        Some(usage::add(prev, &uses, now)?.to_notes().into_bytes())
    }

    fn entry(&self, recs: &[u8], id: &[u8], now: u64) -> Option<Vec<u8>> {
        let id = std::str::from_utf8(id).ok()?;
        let u = usage::entry_usage(&records(recs)?, id, now);
        Some(
            frame::EntryOut {
                total: u.total,
                recent: u.recent,
                last_used: u.last_used,
                months: u.months,
                devices: u.devices,
            }
            .write(),
        )
    }

    fn summary(&self, recs: &[u8], now: u64) -> Option<Vec<u8>> {
        let s = usage::summary(&records(recs)?, now);
        // The two maps hold the same ids, entered together, in the order
        // of the ids: the reference's own order is what crosses.
        let entries: Vec<(Vec<u8>, u32, u64)> = s
            .last_used
            .iter()
            .map(|(id, last)| (id.clone().into_bytes(), s.recent.get(id).copied().unwrap_or(0), *last))
            .collect();
        Some(frame::SummaryOut { since: s.since, entries }.write())
    }
}
