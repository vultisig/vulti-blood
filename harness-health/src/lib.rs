//! The parity harness of `health` (seam/health.h): the Rust reference
//! (vulti-core at the pin) directly and behind the C symbols, the Blood
//! library behind the same symbols, and the generator of cases.
//!
//! Everything here is made up: no real password ever goes through it. The
//! seam itself never prints what it is given.

pub mod gen;
pub mod reference;
pub mod seam_c;
pub mod vectors;

use std::collections::HashMap;
use vb_kit::{Frame, Lib, Out, Reader, Trap};
use vulti_core::vault::Entry;
use vulti_core::{health, usage};

/// The seam's operations, by the names of their symbols without `vb_health_`.
pub const OPS: [&str; 7] = [
    "breach_prefix",
    "breach_count",
    "breach_prefixes",
    "analyze",
    "analyze_with_usage",
    "change_password_url",
    "estimate_bits",
];

/// One call of the seam: its inputs in the header's order, and `now`
/// (0 for an operation without one).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Call {
    pub op: &'static str,
    pub args: Vec<Vec<u8>>,
    pub now: u64,
}

impl Call {
    pub fn new(op: &'static str, args: Vec<Vec<u8>>, now: u64) -> Call {
        Call { op, args, now }
    }
}

/// The operations of seam/health.h. `None` is `VB_NONE`.
pub trait Health {
    fn breach_prefix(&self, password: &[u8]) -> Option<Vec<u8>>;
    fn breach_count(&self, password: &[u8], range: &[u8]) -> Option<Vec<u8>>;
    fn breach_prefixes(&self, entries: &[u8]) -> Option<Vec<u8>>;
    fn analyze(&self, entries: &[u8], now: u64, ranges: &[u8]) -> Option<Vec<u8>>;
    fn analyze_with_usage(
        &self,
        entries: &[u8],
        now: u64,
        ranges: &[u8],
        usage: &[u8],
    ) -> Option<Vec<u8>>;
    fn change_password_url(&self, host: &[u8]) -> Option<Vec<u8>>;
    fn estimate_bits(&self, password: &[u8]) -> Option<Vec<u8>>;

    fn run(&self, c: &Call) -> Option<Vec<u8>> {
        let a = &c.args;
        match c.op {
            "breach_prefix" => self.breach_prefix(&a[0]),
            "breach_count" => self.breach_count(&a[0], &a[1]),
            "breach_prefixes" => self.breach_prefixes(&a[0]),
            "analyze" => self.analyze(&a[0], c.now, &a[1]),
            "analyze_with_usage" => self.analyze_with_usage(&a[0], c.now, &a[1], &a[2]),
            "change_password_url" => self.change_password_url(&a[0]),
            "estimate_bits" => self.estimate_bits(&a[0]),
            other => panic!("no operation {other}"),
        }
    }
}

/// vulti-core itself.
pub struct RustRef;

fn text(b: &[u8]) -> Option<&str> {
    std::str::from_utf8(b).ok()
}

pub fn entries_of(b: &[u8]) -> Option<Vec<Entry>> {
    let mut r = Reader::new(b);
    let mut out = Vec::new();
    for _ in 0..r.count()? {
        out.push(serde_json::from_str(r.str()?).ok()?);
    }
    r.finished().then_some(out)
}

pub fn ranges_of(b: &[u8]) -> Option<HashMap<String, String>> {
    let mut r = Reader::new(b);
    let mut out = HashMap::new();
    for _ in 0..r.count()? {
        out.insert(r.str()?.to_owned(), r.str()?.to_owned());
    }
    r.finished().then_some(out)
}

pub fn records_of(b: &[u8]) -> Option<Vec<(u8, usage::Record)>> {
    let mut r = Reader::new(b);
    let mut out = Vec::new();
    for _ in 0..r.count()? {
        // Which device a record is of does not show in a summary.
        out.extend(usage::Record::parse(r.str()?).map(|x| (0, x)));
    }
    r.finished().then_some(out)
}

fn report(r: &health::Report) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(r.logins.len() as u32);
    for l in &r.logins {
        f.str(&l.id).u32(l.reused).u8(l.weak.is_some() as u8);
        if let Some(line) = &l.weak {
            f.str(line);
        }
        f.u8(l.no_totp as u8)
            .u8(l.old as u8)
            .u64(l.breaches)
            .u32(l.uses)
            .u64(l.unused_since);
    }
    for n in [
        r.reused, r.weak, r.no_totp, r.old, r.breached, r.unused, r.checked, r.at_risk,
    ] {
        f.u32(n);
    }
    f.into_vec()
}

impl Health for RustRef {
    fn breach_prefix(&self, password: &[u8]) -> Option<Vec<u8>> {
        Some(health::breach_prefix(text(password)?).into_bytes())
    }

    fn breach_count(&self, password: &[u8], range: &[u8]) -> Option<Vec<u8>> {
        Some(
            health::breach_count(text(password)?, text(range)?)
                .to_le_bytes()
                .to_vec(),
        )
    }

    fn breach_prefixes(&self, entries: &[u8]) -> Option<Vec<u8>> {
        let p = health::breach_prefixes(&entries_of(entries)?);
        let mut f = Frame::new();
        f.count(p.len() as u32);
        for x in &p {
            f.str(x);
        }
        Some(f.into_vec())
    }

    fn analyze(&self, entries: &[u8], now: u64, ranges: &[u8]) -> Option<Vec<u8>> {
        Some(report(&health::analyze(
            &entries_of(entries)?,
            now,
            &ranges_of(ranges)?,
        )))
    }

    fn analyze_with_usage(
        &self,
        entries: &[u8],
        now: u64,
        ranges: &[u8],
        usage: &[u8],
    ) -> Option<Vec<u8>> {
        let entries = entries_of(entries)?;
        let ranges = ranges_of(ranges)?;
        let summary = usage::summary(&records_of(usage)?, now);
        Some(report(&health::analyze_with_usage(
            &entries, now, &ranges, &summary,
        )))
    }

    fn change_password_url(&self, host: &[u8]) -> Option<Vec<u8>> {
        health::change_password_url(text(host)?).map(String::into_bytes)
    }

    fn estimate_bits(&self, password: &[u8]) -> Option<Vec<u8>> {
        Some(
            reference::estimate_bits(text(password)?, &[])
                .to_le_bytes()
                .to_vec(),
        )
    }
}

pub type One = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
pub type Two = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;
pub type Analyze =
    unsafe extern "C" fn(*const u8, usize, u64, *const u8, usize, *mut u8, usize) -> i32;
pub type AnalyzeUsage = unsafe extern "C" fn(
    *const u8,
    usize,
    u64,
    *const u8,
    usize,
    *const u8,
    usize,
    *mut u8,
    usize,
) -> i32;

/// The seam's symbols, wherever they come from.
pub struct Symbols {
    pub breach_prefix: One,
    pub breach_count: Two,
    pub breach_prefixes: One,
    pub analyze: Analyze,
    pub analyze_with_usage: AnalyzeUsage,
    pub change_password_url: One,
    pub estimate_bits: One,
}

/// The seam called through C symbols: the reference's own exports, or a
/// Blood library's.
pub struct CSeam {
    f: Symbols,
    lib: Option<Lib>,
}

impl CSeam {
    /// The Rust reference through this crate's exports.
    pub fn reference() -> CSeam {
        CSeam {
            f: Symbols {
                breach_prefix: seam_c::vb_health_breach_prefix,
                breach_count: seam_c::vb_health_breach_count,
                breach_prefixes: seam_c::vb_health_breach_prefixes,
                analyze: seam_c::vb_health_analyze,
                analyze_with_usage: seam_c::vb_health_analyze_with_usage,
                change_password_url: seam_c::vb_health_change_password_url,
                estimate_bits: seam_c::vb_health_estimate_bits,
            },
            lib: None,
        }
    }

    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn blood() -> Option<CSeam> {
        let lib = Lib::load_or_skip("health")?;
        assert!(
            lib.reports_traps(),
            "a trap could not be told from a result"
        );
        assert_ne!(
            lib.addr("vb_health_analyze"),
            Some(seam_c::vb_health_analyze as *const () as usize),
            "the library's own symbol, not this crate's"
        );
        // The types are seam/health.h's.
        let f = unsafe {
            Symbols {
                breach_prefix: lib.sym("vb_health_breach_prefix").unwrap(),
                breach_count: lib.sym("vb_health_breach_count").unwrap(),
                breach_prefixes: lib.sym("vb_health_breach_prefixes").unwrap(),
                analyze: lib.sym("vb_health_analyze").unwrap(),
                analyze_with_usage: lib.sym("vb_health_analyze_with_usage").unwrap(),
                change_password_url: lib.sym("vb_health_change_password_url").unwrap(),
                estimate_bits: lib.sym("vb_health_estimate_bits").unwrap(),
            }
        };
        Some(CSeam { f, lib: Some(lib) })
    }

    pub fn symbols(&self) -> &Symbols {
        &self.f
    }

    /// The trap of the last call, once.
    pub fn take_trap(&self) -> Option<Trap> {
        self.lib.as_ref()?.take_trap()
    }

    pub fn traps(&self) -> u64 {
        self.lib.as_ref().map_or(0, Lib::traps)
    }

    fn call(&self, f: impl FnMut(*mut u8, usize) -> i32) -> Option<Vec<u8>> {
        let out: Out = match &self.lib {
            Some(lib) => lib.call(f),
            None => vb_kit::call_out(f),
        };
        out.into_bytes()
    }
}

impl Health for CSeam {
    fn breach_prefix(&self, p: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe { (self.f.breach_prefix)(p.as_ptr(), p.len(), out, cap) })
    }

    fn breach_count(&self, p: &[u8], r: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.f.breach_count)(p.as_ptr(), p.len(), r.as_ptr(), r.len(), out, cap)
        })
    }

    fn breach_prefixes(&self, e: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe { (self.f.breach_prefixes)(e.as_ptr(), e.len(), out, cap) })
    }

    fn analyze(&self, e: &[u8], now: u64, r: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.f.analyze)(e.as_ptr(), e.len(), now, r.as_ptr(), r.len(), out, cap)
        })
    }

    fn analyze_with_usage(&self, e: &[u8], now: u64, r: &[u8], u: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.f.analyze_with_usage)(
                e.as_ptr(),
                e.len(),
                now,
                r.as_ptr(),
                r.len(),
                u.as_ptr(),
                u.len(),
                out,
                cap,
            )
        })
    }

    fn change_password_url(&self, h: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe { (self.f.change_password_url)(h.as_ptr(), h.len(), out, cap) })
    }

    fn estimate_bits(&self, p: &[u8]) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe { (self.f.estimate_bits)(p.as_ptr(), p.len(), out, cap) })
    }
}
