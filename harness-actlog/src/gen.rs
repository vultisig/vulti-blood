//! Random events, entries, logins and damaged JSON.

use crate::Rng;
use vulti_core::activity::{Event, Login, RECORD_PREFIX};
use vulti_core::vault::Entry;

pub const NOW: u64 = 1_800_000_000;
pub const DAY: u64 = 86_400;

pub const KINDS: [&str; 18] = [
    "unlock", "get", "get_none", "get_refused", "fill", "add", "edit", "device_added", "device_refreshed", "shared",
    "unshared", "saves_taken", "decoy", "renamed", "code_given", "passkey", "code_shown", "cvv_shown",
];

const HOSTS: [&str; 24] = [
    "bank.com", "www.bank.com", " Bank.COM ", "shop.example.co.uk", "login.shop.example.co.uk", "acme.okta.com", "okta.com",
    "www.okta.com", "10.0.0.1", "192.168.1.10", "[::1]", "localhost", "a.localhost", "münchen.de", "ÉCOLE.fr", "0x7f.1",
    "bank.com.", "not a host", "", "co.uk", "x.github.io", "bank.co.uk", "İstanbul", "ΑΣ",
];

/// One character of any sort: letters mostly, and what JSON escapes, control
/// characters, white space, and characters of every length in UTF-8.
fn letter(r: &mut Rng) -> char {
    match r.below(16) {
        0 => *r.pick(&['"', '\\', '/', '\n', '\r', '\t', '\u{8}', '\u{c}']),
        1 => char::from(r.below(0x20) as u8),
        2 => char::from_u32(0x7f + r.below(0x22) as u32).unwrap(),
        3 => *r.pick(&['é', 'ß', 'İ', 'Σ', 'ǅ', '\u{a0}', '\u{ad}', '\u{301}']),
        4 => *r.pick(&['€', '中', '\u{2028}', '\u{2003}', '\u{feff}', '\u{200b}', 'ﬁ', '\u{ffff}']),
        5 => *r.pick(&['😀', '𝒳', '\u{10ffff}', '\u{e0001}']),
        6 => loop {
            if let Some(c) = char::from_u32(r.below(0x11_0000) as u32) {
                return c;
            }
        },
        _ => char::from(b'a' + r.below(26) as u8),
    }
}

/// A text; its lengths gather at the module's limits (32, 96).
pub fn text(r: &mut Rng) -> String {
    let n = match r.below(12) {
        0 => 0,
        1 => 28 + r.below(10),
        2 => 90 + r.below(12),
        3 => r.below(400),
        _ => r.below(14),
    };
    if r.one_in(3) {
        (0..n).map(|_| letter(r)).collect()
    } else {
        (0..n).map(|_| char::from(b'a' + r.below(26) as u8)).collect()
    }
}

pub fn site(r: &mut Rng) -> String {
    if r.one_in(6) { text(r) } else { (*r.pick(&HOSTS)).into() }
}

/// A clock: near NOW, on the edge of the day that is believed, or gone wrong.
pub fn clock(r: &mut Rng) -> u64 {
    match r.below(12) {
        0 => 0,
        1 => u64::MAX - r.below(3),
        2 => u64::MAX - DAY - 1 + r.below(3),
        3 => NOW + DAY - 1 + r.below(3),
        4 => r.next(),
        5 => r.below(100),
        _ => NOW - 50 + r.below(100),
    }
}

/// An event as a caller might make one, whatever a stored one may be. `ids`:
/// from how few ids it draws, so that some are the same.
pub fn event(r: &mut Rng, ids: u64) -> Event {
    let id = match r.below(20) {
        0 => text(r),
        1 => hex::encode(r.bytes(8)),
        _ => format!("{:016x}", r.below(ids)),
    };
    Event {
        id,
        at: clock(r),
        device: if r.one_in(8) { r.next() as u8 } else { r.below(4) as u8 },
        kind: if r.one_in(12) { text(r) } else { (*r.pick(&KINDS)).into() },
        site: site(r),
        name: if r.one_in(2) { String::new() } else { text(r) },
        count: if r.one_in(6) { r.next() as u32 } else { r.below(3) as u32 },
        in_decoy: r.one_in(8),
    }
}

/// How many events a case has: mostly few, some at the limits, up to 2,000.
pub fn how_many(r: &mut Rng) -> u64 {
    match r.below(200) {
        0 => 2_000 - r.below(1_000),
        1..=5 => r.below(1_000),
        6..=20 => 95 + r.below(10),
        21..=60 => r.below(60),
        61..=70 => 0,
        _ => 1 + r.below(12),
    }
}

pub fn events(r: &mut Rng) -> Vec<Event> {
    let n = how_many(r);
    let ids = if r.one_in(4) { n / 2 + 1 } else { 1 << 40 };
    let mut out: Vec<Event> = Vec::with_capacity(n as usize);
    for _ in 0..n {
        // Now and then one that is another but for its id, or one member.
        if !out.is_empty() && r.one_in(8) {
            let mut e = out[r.below(out.len() as u64) as usize].clone();
            match r.below(8) {
                0 => e.at ^= 1,
                1 => e.device ^= 1,
                2 => e.count ^= 1,
                3 => e.in_decoy = !e.in_decoy,
                4 => std::mem::swap(&mut e.site, &mut e.name),
                _ => {}
            }
            e.id = format!("{:016x}", r.below(ids));
            out.push(e);
        } else {
            out.push(event(r, ids));
        }
    }
    out
}

/// `json` with a few bytes changed, taken out or put in; often still JSON.
pub fn damage(r: &mut Rng, json: &[u8]) -> Vec<u8> {
    const BITS: [&[u8]; 30] = [
        b"\"", b"\\", b"[", b"]", b"{", b"}", b",", b":", b"0", b"-", b"1e0", b"1.0", b"-0", b"null", b"true", b" ", b"\t",
        b"\x0b", b"\\u0041", b"\\ud800", b"\\udc00", b"\\ud83d\\ude00", b"\\n", b"\\x", b"\x00", b"\xff", b"\xc3\xa9",
        b"256", b"4294967296", b"18446744073709551616",
    ];
    let mut b = json.to_vec();
    for _ in 0..1 + r.below(3) {
        let at = r.below(b.len() as u64 + 1) as usize;
        match r.below(6) {
            0 if at < b.len() => b[at] = r.next() as u8,
            1 if at < b.len() => {
                b.remove(at);
            }
            2 => {
                b.truncate(at);
            }
            3 => {
                // A piece of it twice, or gone.
                let to = (at + r.below(40) as usize).min(b.len());
                let piece = b[at..to].to_vec();
                if r.one_in(2) {
                    b.splice(at..at, piece);
                } else {
                    b.drain(at..to);
                }
            }
            4 => {
                // A number for a number.
                let digits: Vec<usize> = (0..b.len()).filter(|&i| b[i].is_ascii_digit()).collect();
                if !digits.is_empty() {
                    let at = *r.pick(&digits);
                    let bit = *r.pick(&BITS);
                    b.splice(at..at + 1, bit.iter().copied());
                }
            }
            _ => {
                let bit = *r.pick(&BITS);
                b.splice(at..at, bit.iter().copied());
            }
        }
    }
    b
}

/// The id of an activity record: mostly of devices 1 to 3, in every spelling
/// Rust takes and some it does not.
pub fn record_id(r: &mut Rng) -> String {
    let d = 1 + r.below(3);
    let tail = match r.below(24) {
        0 => format!("+{d}"),
        1 => format!("00{d}"),
        2 => "255".into(),
        3 => "256".into(),
        4 => format!("-{d}"),
        5 => format!("{d} "),
        6 => "".into(),
        7 => "+".into(),
        8 => "0".into(),
        9 => "1٣".into(),
        10 => r.next().to_string(),
        _ => d.to_string(),
    };
    format!("{RECORD_PREFIX}{tail}")
}

/// An activity record as some device left it: written by record_entry, by
/// hand, or damaged.
pub fn record(r: &mut Rng) -> Entry {
    let list: Vec<Event> = match r.below(8) {
        0 => events(r),
        n => (0..n * 2).map(|_| event(r, 40)).collect(),
    };
    let mut e = vulti_core::activity::record_entry(1, &list, clock(r));
    e.id = record_id(r);
    match r.below(8) {
        0 => {
            // Rows nothing clipped, and white space of every kind behind.
            let mut notes = String::from_utf8(crate::rows(&list)).unwrap();
            let tail = [" ", "\n", "\u{a0}", "\u{85}", "\u{2003}", "\u{b}", "\u{200b}", "\t\r\n ", ""];
            for _ in 0..r.below(3) {
                notes.push_str(r.pick(&tail));
            }
            e.notes = notes;
        }
        1 => {
            let b = damage(r, e.notes.trim_end().as_bytes());
            e.notes = String::from_utf8_lossy(&b).into_owned();
        }
        _ => {}
    }
    e
}

/// Any other entry.
pub fn login(r: &mut Rng) -> Entry {
    let mut e = Entry {
        id: format!("{:08x}", r.next() as u32),
        host: site(r),
        username: text(r),
        password: if r.one_in(5) { String::new() } else { text(r) },
        notes: if r.one_in(4) { text(r) } else { String::new() },
        quick: r.one_in(2),
        created_at: clock(r),
        updated_at: clock(r),
        deleted: r.one_in(8),
        ..Entry::default()
    };
    if r.one_in(8) {
        e.file = Some(Default::default());
    }
    e
}

/// A vault's entries: activity records among others.
pub fn vault_entries(r: &mut Rng) -> Vec<Entry> {
    let n = match r.below(200) {
        0 => r.below(2_000),
        1..=20 => r.below(60),
        _ => r.below(6),
    };
    let few = 3000 / (n + 1) + 1;
    (0..n).map(|_| if r.below(100) < few { record(r) } else { login(r) }).collect()
}

pub fn some_logins(r: &mut Rng, most: u64) -> Vec<Login> {
    let n = if r.one_in(6) { r.below(most) } else { r.below(6) };
    let mut out: Vec<Login> = Vec::new();
    for _ in 0..n {
        if !out.is_empty() && r.one_in(6) {
            let l = r.pick(&out).clone();
            out.push(l);
            continue;
        }
        let pw = if r.one_in(6) { String::new() } else { text(r) };
        out.push((site(r), text(r), pw));
    }
    out
}
