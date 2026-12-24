//! The seam for `vulti_core::usage` (seam/usage.h): the three operations
//! as JSON in, canonical JSON out, and the Rust reference behind them.
//!
//! Canonical: no whitespace, object keys in bytewise order. serde_json's
//! default map is a BTreeMap, so `to_string` already writes that.

use serde_json::{json, Value};
use vulti_core::usage::{self, Record};

/// One implementation of the seam. `None` is the header's `VB_NONE`.
pub trait Usage {
    fn add(&self, prev: &str, own: &str, now: u64) -> Option<String>;
    fn entry(&self, records: &str, id: &str, now: u64) -> Option<String>;
    fn summary(&self, records: &str, now: u64) -> Option<String>;
}

/// Vulti's Rust, at the pin.
pub struct RustRef;

/// `[[device, notes object], ...]`. A record that does not parse is
/// skipped, as the apps skip one.
fn records(s: &str) -> Option<Vec<(u8, Record)>> {
    let v: Value = serde_json::from_str(s).ok()?;
    let mut out = Vec::new();
    for pair in v.as_array()? {
        let pair = pair.as_array()?;
        let device = u8::try_from(pair.first()?.as_u64()?).ok()?;
        if let Some(r) = Record::parse(&pair.get(1)?.to_string()) {
            out.push((device, r));
        }
    }
    Some(out)
}

impl Usage for RustRef {
    fn add(&self, prev: &str, own: &str, now: u64) -> Option<String> {
        let prev = if prev.is_empty() {
            None
        } else {
            Some(Record::parse(prev)?)
        };
        let v: Value = serde_json::from_str(own).ok()?;
        let mut uses = Vec::new();
        for pair in v.as_array()? {
            let pair = pair.as_array()?;
            uses.push((pair.first()?.as_str()?.to_string(), pair.get(1)?.as_u64()?));
        }
        Some(usage::add(prev, &uses, now)?.to_notes())
    }

    fn entry(&self, recs: &str, id: &str, now: u64) -> Option<String> {
        let u = usage::entry_usage(&records(recs)?, id, now);
        let devices: Vec<Value> = u.devices.iter().map(|(d, c)| json!([d, c])).collect();
        Some(
            json!({
                "devices": devices,
                "last_used": u.last_used,
                "months": u.months,
                "recent": u.recent,
                "total": u.total,
            })
            .to_string(),
        )
    }

    fn summary(&self, recs: &str, now: u64) -> Option<String> {
        let s = usage::summary(&records(recs)?, now);
        let recent: serde_json::Map<String, Value> =
            s.recent.into_iter().map(|(k, v)| (k, v.into())).collect();
        let last: serde_json::Map<String, Value> =
            s.last_used.into_iter().map(|(k, v)| (k, v.into())).collect();
        Some(json!({"last_used": last, "recent": recent, "since": s.since}).to_string())
    }
}
