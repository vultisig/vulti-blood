//! Two sides of every function of vulti-core's sites.rs, by number: the Blood
//! port (`blood`) and the Rust (`rust`), which is the core's own but for the
//! three functions it keeps private. Those are of the same file, built here.

use vb_kit::Rng;

#[path = "../../harness-sites/src/gen.rs"]
pub mod gen;

/// vulti-core's sites.rs once more, for what of it is `pub(crate)`.
#[allow(dead_code)]
mod private {
    mod error {
        #[derive(Debug, PartialEq, Eq)]
        pub enum Error {
            BadHost,
        }
        pub type Result<T> = std::result::Result<T, Error>;
    }
    pub mod sites {
        // `use crate::error` of the included file is this crate's.
        include!(concat!(env!("OUT_DIR"), "/sites.rs"));
    }
    pub use error::*;
}
mod error {
    pub use crate::private::{Error, Result};
}

pub const OPS: [&str; 19] = [
    "", "normalize_host", "released_site", "site_of_login", "site_name", "ends_in_number", "ipv4", "trim", "lower", "fold",
    "clean", "typed_host", "lookup", "without_www", "to_store", "key", "labels", "query", "from_text",
];

/// An answer: a text, a number, or none.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub enum Said {
    Text(Vec<u8>),
    Number(i64),
    None,
    /// Blood's alone: it trapped, or answered what it may not.
    Broken(i64),
}

extern "C" {
    fn vs_call(op: i64, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
    fn blood_last_trap_code() -> i32;
}

pub fn blood(op: usize, s: &str) -> Said {
    let mut out = vec![0u8; 8 * s.len() + 256];
    let n = unsafe { vs_call(op as i64, s.as_ptr(), s.len(), out.as_mut_ptr(), out.len()) };
    if unsafe { blood_last_trap_code() } != 0 {
        return Said::Broken(-99);
    }
    match (op, n) {
        (_, -1) => Said::None,
        (5 | 6, n) if n >= 0 => Said::Number(n),
        (_, n) if n >= 0 => {
            out.truncate(n as usize);
            Said::Text(out)
        }
        (_, n) => Said::Broken(n),
    }
}

pub fn rust(op: usize, s: &str) -> Said {
    use vulti_core::sites as v;
    let text = |t: &str| Said::Text(t.as_bytes().to_vec());
    let maybe = |t: Option<String>| t.map_or(Said::None, |t| Said::Text(t.into_bytes()));
    match op {
        1 => maybe(v::normalize_host(s).ok()),
        2 => maybe(v::released_site(s)),
        3 => maybe(v::site_of_login(s)),
        4 => maybe(private::sites::site_name(s)),
        5 => Said::Number(private::sites::ends_in_number(s) as i64),
        6 => private::sites::ipv4(s).map_or(Said::None, |ip| Said::Number(u32::from(ip) as i64)),
        7 => text(v::trim(s)),
        8 => text(&v::lower(s)),
        9 => text(&v::fold(s)),
        10 => text(&v::clean(s)),
        11 => maybe(v::typed_host(s)),
        12 => maybe(v::lookup(s)),
        13 => text(v::without_www(s)),
        14 => text(&v::to_store(s)),
        15 => text(&v::key(s)),
        16 => {
            let l = v::labels(s);
            Said::Text([l.shown.as_bytes(), l.name.as_bytes(), l.key.as_bytes()].join(&0xFF))
        }
        17 => maybe(v::query(s)),
        18 => v::from_text(s).map_or(Said::None, text),
        _ => unreachable!(),
    }
}

/// What the three private ones are held against, too: the public functions of
/// the file built here are the core's.
pub fn same_file(s: &str) -> bool {
    use private::sites as p;
    use vulti_core::sites as v;
    p::normalize_host(s).ok() == v::normalize_host(s).ok() && p::clean(s) == v::clean(s) && p::query(s) == v::query(s)
}

/// The Public Suffix List for the Blood side.
///
/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vs_host_psl_domain(name: *const u8, nl: usize, out: *mut u8, ol: usize) -> i64 {
    let name = if nl == 0 { &[][..] } else { std::slice::from_raw_parts(name, nl) };
    match std::str::from_utf8(name).ok().and_then(psl::domain_str) {
        Some(d) if d.len() <= ol => {
            std::ptr::copy_nonoverlapping(d.as_ptr(), out, d.len());
            d.len() as i64
        }
        _ => -1,
    }
}

/// A text for any of them: addresses and hosts mostly, shared text, and words.
pub fn text(r: &mut Rng) -> String {
    match r.below(12) {
        0..=4 => gen::address(r),
        5..=7 => gen::host(r),
        8 => gen::shared(r),
        9 => gen::shared(r).replace("x", "\u{B}http://"),
        10 => {
            let words = ["github", "Tax return", "ΟΔΟΣ", "ΣΑΣ Σ", "İstanbul", "ΑΣ.gr", "Straße", "\u{FEFF}me", "Ǆ", "\u{1C}x", "ς", "ΑΣ\u{301}", "ᲀ", "Ა"];
            (0..r.range(1, 4)).map(|_| *r.pick(&words)).collect::<Vec<_>>().join(r.pick(&["", " ", "\u{A0}", "-", "@", "'"]))
        }
        _ => {
            let mut s = gen::address(r).into_bytes();
            r.damage(&mut s);
            String::from_utf8_lossy(&s).into_owned()
        }
    }
}
