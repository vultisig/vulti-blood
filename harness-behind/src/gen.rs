//! The cases: fixed ones for every edge the Rust branches on, with random
//! ones at the end ([`cases`]), and fresh random ones ([`random_cases`]).
//! Deterministic.

use crate::frames::*;
use crate::reference::behind::{DeviceBehind, Seen, CLOCK_SLACK, LAST_TIME, UNSEEN_ASK};
use crate::reference::lib_rs::{DeviceSeen, Entry};
use crate::Behind;
use vb_kit::Rng;

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Case {
    Unseen { behind: Vec<u8>, me: u64, roster: Vec<u8>, now: u64 },
    OfDevices { devices: Vec<u8>, changes: Vec<u8> },
    OfEntries { entries: Vec<u8>, deleted: Vec<u8>, now: u64 },
    Unrecorded { devices: Vec<u8>, roster: Vec<u8> },
    WrittenOver { updated_at: u64, notes: Vec<u8>, held: u64 },
}

impl Case {
    pub fn op(&self) -> &'static str {
        match self {
            Case::Unseen { .. } => "unseen_devices",
            Case::OfDevices { .. } => "of_devices",
            Case::OfEntries { .. } => "of_entries",
            Case::Unrecorded { .. } => "unrecorded_devices",
            Case::WrittenOver { .. } => "written_over",
        }
    }

    pub fn run(&self, u: &dyn Behind) -> Option<Vec<u8>> {
        match self {
            Case::Unseen { behind, me, roster, now } => u.unseen_devices(behind, *me, roster, *now),
            Case::OfDevices { devices, changes } => u.of_devices(devices, changes),
            Case::OfEntries { entries, deleted, now } => u.of_entries(entries, deleted, *now),
            Case::Unrecorded { devices, roster } => u.unrecorded_devices(devices, roster),
            Case::WrittenOver { updated_at, notes, held } => u.written_over(*updated_at, notes, *held),
        }
    }
}

pub const NOW: u64 = 1_766_600_000;
const DAY: u64 = 86_400;
/// The vault's changes in the fixed cases, oldest first.
pub const CHANGES: [u64; 5] = [NOW - 90 * DAY, NOW - 40 * DAY, NOW - 8 * DAY, NOW - DAY, NOW - 60];

/// How a device's watermark stands to the vault's newest change.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mark {
    Equal,
    /// Past the newest change, before now.
    Ahead,
    Behind,
    /// A record from before watermarks: no notes.
    Missing,
    /// Notes that are no watermark.
    Damaged,
    /// Past now.
    Future,
    Zero,
    Max,
}

pub const MARKS: [Mark; 8] = [
    Mark::Equal, Mark::Ahead, Mark::Behind, Mark::Missing, Mark::Damaged, Mark::Future, Mark::Zero, Mark::Max,
];

/// Notes as a damaged, foreign or hostile record could have them, some of
/// which serde_json still reads.
pub const NOTES: &[&str] = &[
    "", " ", "{}", "[]", "null", "true", "5", "\"5\"", "{\"w\":5}", "[5]", "[5,6]", "[5,]", "[[5]]", "[\"5\"]",
    " \t\r\n{ \"w\" : 5 } \n", "{\"w\":5}x", "{\"w\":5} {}", "{\"w\":5", "{\"w\":5,}", "{,\"w\":5}", "{w:5}",
    "{'w':5}", "{\"W\":5}", "{\"w \":5}", "{\"\\u0077\":5}", "{\"\\u0077\":5,\"w\":6}", "{\"w\":5,\"w\":5}",
    "{\"w\":5,\"v\":1}", "{\"v\":1,\"w\":5}", "{\"v\":1,\"v\":2,\"w\":5}", "{\"v\":{\"w\":9},\"w\":5}",
    "{\"v\":[{\"w\":1},[],{}],\"w\":5}", "{\"w\":0}", "{\"w\":-0}", "{\"w\":-1}", "{\"w\":+5}", "{\"w\":05}",
    "{\"w\":5.0}", "{\"w\":5.}", "{\"w\":5e0}", "{\"w\":1e400}", "{\"w\":null}", "{\"w\":true}", "{\"w\":\"5\"}",
    "{\"w\":[5]}", "{\"w\":{}}", "{\"w\":18446744073709551615}", "{\"w\":18446744073709551616}",
    "{\"w\":9223372036854775808}", "{\"w\":99999999999999999999999}", "{\"v\":1e400,\"w\":5}",
    "{\"v\":-1e-400,\"w\":5}", "{\"v\":01,\"w\":5}", "{\"v\":-,\"w\":5}", "{\"v\":\"\\ud800\",\"w\":5}",
    "{\"v\":\"\\udc00\",\"w\":5}", "{\"v\":\"\\ud83d\\ude00\",\"w\":5}", "{\"\\ud83d\\ude00\":1,\"w\":5}",
    "{\"\\ud800\":1,\"w\":5}", "{\"w\":5,\"\\udc00\":1}", "{\"v\":{\"\\ud800\":1},\"w\":5}",
    "{\"v\":\"\\ud800\",\"\\udc00\":1,\"w\":5}", "{\"v\\\"\\\\\":\"\\ud800:\\\"\" , \"x\" : [1, 2] , \"w\":5}",
    "{\"\\ud800\\u0041\":1,\"w\":5}", "{\"v\":\"\\ud800\",\"\u{fffd}\":1,\"w\":5}", "[\"\\ud800\"]", "\"\\ud800\"",
    "{\"v\":\"\\x\",\"w\":5}", "{\"v\":\"\\u12\",\"w\":5}", "{\"v\":\"a\tb\",\"w\":5}", "{\"v\":\"\u{7f}\u{e9}\",\"w\":5}",
    "{\"\u{0}\":1,\"w\":5}", "\u{feff}{\"w\":5}", "\u{a0}{\"w\":5}", "{\"w\":5}\u{0}", "/**/{\"w\":5}", "NaN", "w=5",
    "\u{1f511}",
];

/// The ends of a device record's id, and other ids near one.
const IDS: &[&str] = &[
    "vulti-device-0", "vulti-device-1", "vulti-device-01", "vulti-device-+1", "vulti-device-+01", "vulti-device-255",
    "vulti-device-256", "vulti-device-00000000000000000000255", "vulti-device-99999999999999999999999999",
    "vulti-device-", "vulti-device-+", "vulti-device--", "vulti-device--0", "vulti-device-++1", "vulti-device- 1",
    "vulti-device-1 ", "vulti-device-1a", "vulti-device-\u{663}", "vulti-device", "Vulti-device-1", " vulti-device-1",
    "vulti-", "vulti", "Vulti-x", "vulti-decoy", "vulti-shared", "vulti-recent-1", "vulti-uses-1", "vulti-activity-1",
    "vulti-share-status-1", "", "x", "vulti\u{2011}x",
];

pub fn entry(id: &str, username: &str, updated_at: u64, notes: &str) -> Entry {
    Entry { id: id.into(), username: username.into(), updated_at, notes: notes.into() }
}

/// A device's record in a vault whose newest change is `newest`.
pub fn record(id: u8, synced_at: u64, mark: Mark, newest: u64, damaged: &str) -> Entry {
    let w = |w: u64| format!("{{\"w\":{w}}}");
    let notes = match mark {
        Mark::Equal => w(newest),
        Mark::Ahead => w(newest.saturating_add(30)),
        Mark::Behind => w(newest.saturating_sub(10 * DAY)),
        Mark::Missing => String::new(),
        Mark::Damaged => damaged.into(),
        Mark::Future => w(NOW + 400 * DAY),
        Mark::Zero => w(0),
        Mark::Max => w(u64::MAX),
    };
    entry(&format!("vulti-device-{id}"), &format!("D{id}"), synced_at, &notes)
}

/// The vault with one device record for each of `marks`.
pub fn vault(marks: &[Mark]) -> Vec<Entry> {
    let mut v: Vec<Entry> = CHANGES.iter().enumerate().map(|(i, &t)| entry(&format!("e{i}"), "jo", t, "{\"w\":1}")).collect();
    for (i, &m) in marks.iter().enumerate() {
        // Last syncs from a minute ago to two months ago.
        let synced = NOW - 60 - i as u64 * 9 * DAY;
        v.push(record(i as u8 + 1, synced, m, CHANGES[4], "{\"w\":"));
    }
    v
}

/// Combination number `k` of `n` devices' marks (`8^n` in all).
pub fn marks(n: usize, mut k: u64) -> Vec<Mark> {
    (0..n)
        .map(|_| {
            let m = MARKS[(k % 8) as usize];
            k /= 8;
            m
        })
        .collect()
}

fn of_entries(v: &[Entry]) -> Case {
    of_all(v, &[], NOW)
}

fn of_all(v: &[Entry], deleted: &[(String, u64)], now: u64) -> Case {
    Case::OfEntries { entries: write_entries(v), deleted: write_deleted(deleted), now }
}

fn unseen(v: &[DeviceBehind], me: u64, roster: &[u8], now: u64) -> Case {
    Case::Unseen { behind: write_behind(v), me, roster: roster.to_vec(), now }
}

fn of_devices(d: &[DeviceSeen], c: &[u64]) -> Case {
    of_read(d, false, c)
}

fn read(d: &DeviceSeen, unknown: bool) -> Seen {
    Seen { device: d.clone(), unknown }
}

fn of_read(d: &[DeviceSeen], unknown: bool, c: &[u64]) -> Case {
    let d: Vec<Seen> = d.iter().map(|d| read(d, unknown)).collect();
    Case::OfDevices { devices: write_read(&d), changes: write_times(c) }
}

fn b(id: u8, last_seen: u64) -> DeviceBehind {
    DeviceBehind { id, name: format!("D{id}"), last_seen, missing: id as u32, oldest_missing: last_seen / 2, unknown: id % 2 == 0 }
}

/// Every prefix of `f` and `f` with a byte too many, through `case`.
fn cut(v: &mut Vec<Case>, f: &[u8], case: impl Fn(Vec<u8>) -> Case) {
    for n in 0..f.len() {
        v.push(case(f[..n].to_vec()));
    }
    v.push(case([f, &[0]].concat()));
}

/// Every edge, then 300 random cases.
pub fn cases() -> Vec<Case> {
    let mut v = Vec::new();
    // Vaults of one to three devices, every combination of marks.
    for n in 1..=3 {
        for k in 0..8u64.pow(n as u32) {
            v.push(of_entries(&vault(&marks(n, k))));
        }
    }
    // Four to eight devices: each mark beside each other mark.
    for n in 4..=8 {
        for a in 0..8 {
            for step in 0..8 {
                let m: Vec<Mark> = (0..n).map(|i| MARKS[(a + i * step) % 8]).collect();
                v.push(of_entries(&vault(&m)));
            }
        }
    }
    v.push(of_entries(&[]));
    v.push(of_entries(&vault(&[])));
    for notes in NOTES {
        v.push(of_entries(&[entry("x", "", 6, ""), entry("vulti-device-1", "D1", 3, notes), entry("y", "", 4, "")]));
    }
    for depth in [126, 127, 128, 129, 1_000] {
        let deep = format!("{{\"v\":{}{},\"w\":5}}", "[".repeat(depth), "]".repeat(depth));
        v.push(of_entries(&[entry("vulti-device-1", "D1", 3, &deep)]));
    }
    for id in IDS {
        v.push(of_entries(&[entry(id, "N", 7, "{\"w\":5}"), entry("x", "", 6, "")]));
    }
    hardened(&mut v);
    // One device twice, as nothing in the Rust rules out.
    let twice = [entry("vulti-device-2", "new", 9, ""), entry("vulti-device-02", "old", 4, "{\"w\":3}"), entry("x", "", 8, "")];
    v.push(of_entries(&twice));
    v.push(of_entries(&[twice[1].clone(), twice[2].clone(), twice[0].clone()]));

    // of_devices: each side of the watermark, and the ends of time.
    let ends = [0, 1, 2, NOW, u64::MAX - 1, u64::MAX];
    for synced_at in ends {
        for watermark in ends {
            let d = DeviceSeen { id: 1, name: "D1".into(), synced_at, watermark };
            v.push(of_devices(&[d.clone()], &ends));
            v.push(of_read(&[d], true, &ends));
        }
    }
    let d = |id: u8, name: &str| DeviceSeen { id, name: name.into(), synced_at: 5, watermark: 0 };
    v.push(of_devices(&[], &ends));
    v.push(of_devices(&[d(1, "")], &[]));
    v.push(of_devices(&[d(255, "Jo\u{2019}s \u{1f4f1}\u{0}"), d(0, ""), d(255, "x")], &[5, 6, 6, 4]));

    // unseen_devices: the month's edge, the clock's ends, the roster.
    for now in [0, 1, UNSEEN_ASK - 1, UNSEEN_ASK, UNSEEN_ASK + 1, NOW, u64::MAX - 1, u64::MAX] {
        let seen = [
            0, 1, now, now.saturating_add(1), now.saturating_sub(1), now.saturating_sub(UNSEEN_ASK),
            now.saturating_sub(UNSEEN_ASK - 1), now.saturating_sub(UNSEEN_ASK + 1), u64::MAX,
        ];
        let all: Vec<DeviceBehind> = seen.iter().enumerate().map(|(i, &t)| b(i as u8 + 1, t)).collect();
        for me in [0, 1, 6, 255] {
            v.push(unseen(&all, me, &[1, 2, 3, 4, 5, 6, 7, 8, 9], now));
        }
    }
    let old: Vec<DeviceBehind> = (1..=8).map(|i| b(i, NOW - UNSEEN_ASK - i as u64)).collect();
    // Devices removed and re-added, on every device of the vault.
    for roster in [&[][..], &[1], &[1, 2], &[2, 1], &[1, 3], &[1, 2, 3], &[3, 3, 1, 3], &[1, 2, 4], &[1, 4, 5], &[9, 200], &[0, 255], &[8, 7, 6, 5, 4, 3, 2, 1]] {
        for me in [1, 2, 3, 4] {
            v.push(unseen(&old, me, roster, NOW));
        }
    }
    v.push(unseen(&[], 1, &[1, 2], NOW));
    v.push(unseen(&[b(2, 0), b(3, NOW), b(2, NOW), b(2, 7)], 1, &[1, 2, 3], NOW));
    v.push(unseen(&[b(0, 0), b(255, 0)], 1, &[0, 255], NOW));
    for me in [256, 257, 1 << 32, u64::MAX] {
        v.push(unseen(&old, me, &[1, 2], NOW));
    }

    // Frames cut short, too long, with a wrong count, or not UTF-8.
    let two = write_behind(&old[..2]);
    cut(&mut v, &two, |behind| Case::Unseen { behind, me: 9, roster: vec![1, 2], now: NOW });
    let two_seen = write_seen(&[d(1, "ab"), d(2, "")]);
    cut(&mut v, &two_seen, |devices| Case::Unrecorded { devices, roster: vec![1, 2, 3] });
    let seen = write_read(&[read(&d(1, "ab"), true), read(&d(2, ""), false)]);
    cut(&mut v, &seen, |devices| Case::OfDevices { devices, changes: write_times(&[9]) });
    cut(&mut v, &write_times(&[9, 10]), |changes| Case::OfDevices { devices: seen.clone(), changes });
    cut(&mut v, &write_entries(&[entry("vulti-device-1", "D", 4, "{\"w\":3}")]), |entries| Case::OfEntries { entries, deleted: write_deleted(&[]), now: NOW });
    cut(&mut v, &write_deleted(&[("a".into(), 4), ("".into(), 5)]), |deleted| Case::OfEntries { entries: write_entries(&[]), deleted, now: NOW });
    for flag in [0, 1, 2, 255] {
        let mut f = two.clone();
        *f.last_mut().unwrap() = flag;
        v.push(Case::Unseen { behind: f, me: 9, roster: vec![1, 2], now: NOW });
        let mut f = seen.clone();
        *f.last_mut().unwrap() = flag;
        v.push(Case::OfDevices { devices: f, changes: write_times(&[9]) });
    }
    for n in [0u32, 1, 3, u32::MAX] {
        let mut f = two.clone();
        f[..4].copy_from_slice(&n.to_le_bytes());
        v.push(Case::Unseen { behind: f, me: 9, roster: vec![1, 2], now: NOW });
        let mut f = two.clone();
        f[5..9].copy_from_slice(&n.to_le_bytes());
        v.push(Case::Unseen { behind: f, me: 9, roster: vec![1, 2], now: NOW });
    }
    for bad in [&b"\xff\xff"[..], b"\xc3a", b"\xc0\xaf", b"\xed\xa0\x80", b"\xf4\x90\x80\x80", b"a\xe2\x82"] {
        let mut f = vb_kit::Frame::new();
        f.count(1).u8(2).bytes(bad).u64(0).u32(0).u64(0).u8(0);
        v.push(Case::Unseen { behind: f.into_vec(), me: 1, roster: vec![2], now: NOW });
        let mut f = vb_kit::Frame::new();
        f.count(1).u8(2).bytes(bad).u64(0).u64(0).u8(0);
        v.push(Case::OfDevices { devices: f.into_vec(), changes: write_times(&[]) });
        for at in 0..3 {
            let mut f = vb_kit::Frame::new();
            let part = |i: usize, s: &'static [u8]| if i == at { bad } else { s };
            f.count(1).bytes(part(0, b"vulti-device-1")).bytes(part(1, b"D")).u64(0).bytes(part(2, b""));
            v.push(Case::OfEntries { entries: f.into_vec(), deleted: write_deleted(&[]), now: NOW });
        }
        let mut f = vb_kit::Frame::new();
        f.count(1).bytes(bad).u64(0);
        v.push(Case::OfEntries { entries: write_entries(&[]), deleted: f.into_vec(), now: NOW });
        for held in [0, 9] {
            v.push(Case::WrittenOver { updated_at: 5, notes: bad.to_vec(), held });
        }
    }
    v.extend(random_cases(0xBE41, 300));
    v
}

/// The cases of the hardening (blood/behind/HARDENING.md).
fn hardened(v: &mut Vec<Case>) {
    let w = |w: u64| format!("{{\"w\":{w}}}");
    let ws = |w: u64, s: u64| format!("{{\"w\":{w},\"s\":{s}}}");
    let held = NOW - 40 * DAY;
    let two = |notes: &str, at: u64| [entry("a", "", held, ""), record(1, NOW - DAY, Mark::Equal, held, ""), entry("vulti-device-2", "D2", at, notes)];
    // One clock wrong: how far, and what its record holds besides.
    let times = [
        0, 1, held - DAY - 1, held - DAY, held, NOW - UNSEEN_ASK, NOW, NOW + 1, NOW + CLOCK_SLACK, NOW + CLOCK_SLACK + 1,
        NOW + 3650 * DAY, LAST_TIME, LAST_TIME + 1, u64::MAX - 1, u64::MAX,
    ];
    for at in times {
        for notes in ["".to_string(), "{".into(), w(0), w(held), w(NOW), w(NOW + CLOCK_SLACK), w(NOW + CLOCK_SLACK + 1), w(u64::MAX)] {
            v.push(of_all(&two(&notes, at), &[], NOW));
        }
        for s in times {
            v.push(of_all(&two(&ws(held, s), at), &[], NOW));
        }
        // This device's clock, against one, two and three records of NOW.
        for n in 1..=3u8 {
            let e: Vec<Entry> = (1..=n).map(|id| entry(&format!("vulti-device-{id}"), "D", NOW - id as u64, &w(held))).collect();
            v.push(of_all(&e, &[], at));
        }
        for held in times {
            v.push(Case::WrittenOver { updated_at: at, notes: w(7).into_bytes(), held });
        }
    }
    // Two ahead, and one last seen on each side of a month ago.
    for ago in [0, 5, UNSEEN_ASK - 1, UNSEEN_ASK, UNSEEN_ASK + 1] {
        let e = [record(1, NOW + 9 * DAY, Mark::Missing, 0, ""), record(2, NOW + 9 * DAY, Mark::Behind, NOW, ""), record(3, NOW - ago, Mark::Missing, 0, "")];
        v.push(of_all(&e, &[], NOW));
    }
    // A watermark of the far future that the vault has, or has not.
    for newest in [NOW + 9 * DAY - 1, NOW + 9 * DAY, NOW + 9 * DAY + 1] {
        v.push(of_all(&[entry("a", "", newest, ""), entry("vulti-device-2", "D2", NOW, &w(NOW + 9 * DAY))], &[], NOW));
    }
    // Deletions: the newest change, none, and bookkeeping records'.
    for id in ["b", "vulti-uses-3", "vulti-", "vulti", "vulti-device-3", ""] {
        for at in [0, held, held + 1, NOW, u64::MAX] {
            v.push(of_all(&two(&w(held), NOW), &[(id.into(), at), ("c".into(), 5)], NOW));
        }
    }
    for notes in NOTES.iter().chain(SYNCED) {
        v.push(of_all(&two(notes, NOW + 9 * DAY), &[], NOW));
        v.push(Case::WrittenOver { updated_at: 9, notes: notes.as_bytes().to_vec(), held: 9 });
        v.push(Case::WrittenOver { updated_at: 9, notes: notes.as_bytes().to_vec(), held: 8 });
    }
    // Who can be asked about, and who has no record.
    let every: Vec<u8> = (0..=255).collect();
    let all: Vec<DeviceBehind> = every.iter().map(|&i| b(i, 0)).collect();
    v.push(unseen(&all, 1, &every, NOW));
    let d = |id: u8| DeviceSeen { id, name: String::new(), synced_at: 0, watermark: 0 };
    for have in [&[][..], &[1], &[2], &[1, 2, 3], &[3, 1], &[9, 4], &[2, 2]] {
        let devices = write_seen(&have.iter().map(|&i| d(i)).collect::<Vec<_>>());
        for roster in [&[][..], &[1], &[3, 1, 2], &[2, 2, 3], &[4, 5, 6, 0, 255], &every] {
            v.push(Case::Unrecorded { devices: devices.clone(), roster: roster.to_vec() });
        }
    }
    // Two records of a device, in both orders, one field apart at a time.
    let one = b(2, 5);
    let others = [
        b(2, 6), DeviceBehind { name: "E".into(), ..one.clone() }, DeviceBehind { missing: 1, ..one.clone() },
        DeviceBehind { oldest_missing: 1, ..one.clone() }, DeviceBehind { unknown: false, ..one.clone() }, b(2, NOW),
    ];
    for o in others {
        v.push(unseen(&[one.clone(), o.clone()], 1, &[2], NOW));
        v.push(unseen(&[o, one.clone()], 1, &[2], NOW));
    }
    let recs = [
        entry("vulti-device-2", "A", 5, "{\"w\":3}"), entry("vulti-device-02", "A", 6, "{\"w\":3}"), entry("vulti-device-02", "A", 5, "{\"w\":4}"),
        entry("vulti-device-02", "B", 5, "{\"w\":3}"), entry("vulti-device-02", "A", 5, ""), entry("vulti-device-02", "A", 5, "x"),
    ];
    for x in &recs {
        for y in &recs {
            v.push(of_all(&[x.clone(), y.clone(), entry("a", "", 9, "")], &[], 10));
        }
    }
}

/// Notes with the time of the sync in them, well and badly.
const SYNCED: &[&str] = &[
    "{\"w\":5,\"s\":7}", "{\"s\":7,\"w\":5}", "{\"s\":7}", "{\"w\":5,\"s\":null}", "{\"w\":5,\"s\":null,\"s\":7}", "{\"w\":5,\"s\":7,\"s\":7}",
    "{\"w\":5,\"s\":-0}", "{\"w\":5,\"s\":-1}", "{\"w\":5,\"s\":7.0}", "{\"w\":5,\"s\":\"7\"}", "{\"w\":5,\"s\":[7]}", "{\"w\":5,\"s\":{}}",
    "{\"w\":5,\"s\":true}", "{\"w\":5,\"\\u0073\":7}", "{\"w\":5,\"S\":7}", "{\"w\":0,\"s\":0}", "{\"w\":5,\"s\":18446744073709551615}",
    "{\"w\":5,\"s\":18446744073709551616}", "{\"w\":5,\"s\":1e400}", "[5,7]", "[5,null]", "[5,\"7\"]", "[5,7,8]", "[null,7]", "[5,7", "[5,-0]",
    "{\"v\":\"\\ud800\",\"w\":5,\"s\":7}", "{\"\\ud800\":0,\"w\":5,\"s\":7}", "{\"w\":null,\"s\":7}",
];

fn time(r: &mut Rng) -> u64 {
    match r.below(12) {
        0 => *r.pick(&[0, 1, u64::MAX, u64::MAX - 1]),
        1 => r.next_u64(),
        2 => NOW + r.below(400 * DAY),
        3 => (NOW - UNSEEN_ASK + 2).saturating_sub(r.below(5)),
        4 | 5 => *r.pick(&CHANGES),
        _ => NOW - r.below(120 * DAY),
    }
}

/// A device's name: mostly plain, at times empty or mixed text.
fn name(r: &mut Rng) -> String {
    let n = r.below(20) as usize;
    match r.below(4) {
        0 => r.text(n),
        1 => String::new(),
        _ => r.pick(&["Mac", "Pixel", "iPhone 17", "Jo\u{2019}s iPad"]).to_string(),
    }
}

/// JSON-like notes out of pieces, `w` in most of them.
fn soup(r: &mut Rng) -> String {
    const VALUES: &[&str] = &[
        "5", "0", "-0", "1e400", "null", "\"\\ud800\"", "\"\\u0041\"", "[1,[2]]", "{\"w\":1}", "1.5", "[]", "{}",
        "18446744073709551615", "1766500000", "true", "\"w\"", "-3",
    ];
    const NAMES: &[&str] = &["w", "w", "w", "s", "s", "\\u0077", "v", "", "\\ud800", "\\\"", "\u{e9}", "W", "\u{fffd}"];
    let n = r.range(1, 4);
    let parts: Vec<String> = (0..n)
        .map(|_| {
            let sp = *r.pick(&["", "", " ", "\n\t"]);
            format!("{sp}\"{}\"{sp}:{sp}{}{sp}", r.pick(NAMES), r.pick(VALUES))
        })
        .collect();
    format!("{{{}}}", parts.join(","))
}

fn notes(r: &mut Rng, newest: u64) -> String {
    let s = match r.below(16) {
        0 | 1 => r.pick(NOTES).to_string(),
        2 | 3 => soup(r),
        4 | 5 => String::new(),
        6 => "{\"w\":0}".into(),
        7 => format!("{{\"w\":{}}}", u64::MAX),
        8 => format!("{{\"w\":{newest}}}"),
        9 | 10 => format!("{{\"w\":{},\"s\":{}}}", time(r), time(r)),
        _ => format!("{{\"w\":{}}}", time(r)),
    };
    if r.chance(1, 12) {
        let mut b = s.into_bytes();
        r.damage(&mut b);
        return String::from_utf8_lossy(&b).into_owned();
    }
    s
}

pub fn shuffle<T>(r: &mut Rng, v: &mut [T]) {
    for i in (1..v.len()).rev() {
        v.swap(i, r.below(i as u64 + 1) as usize);
    }
}

/// One to eight devices' ids, each once: mostly 1 upwards, as a roster
/// gives them out.
fn device_ids(r: &mut Rng) -> Vec<u8> {
    let n = r.range(1, 9) as u8;
    let mut ids: Vec<u8> = (1..=n).collect();
    if r.chance(1, 6) {
        let last = ids.len() - 1;
        ids[last] = *r.pick(&[0, 255, 200]);
    }
    shuffle(r, &mut ids);
    ids
}

/// A roster beside the devices `ids`: some removed, some added since,
/// some twice, in any order.
fn roster(r: &mut Rng, ids: &[u8]) -> Vec<u8> {
    let mut v: Vec<u8> = ids.iter().copied().filter(|_| !r.chance(1, 5)).collect();
    if r.chance(1, 4) {
        v.push(r.below(12) as u8);
    }
    if r.chance(1, 8) && !v.is_empty() {
        v.push(v[0]);
    }
    shuffle(r, &mut v);
    v
}

/// A random vault's entries; each device has one record.
pub fn random_vault(r: &mut Rng) -> Vec<Entry> {
    let n = if r.chance(1, 10) { r.below(120) } else { r.below(14) };
    let mut v: Vec<Entry> = (0..n)
        .map(|i| {
            let id = if r.chance(1, 8) { r.pick(&["vulti-uses-1", "vulti-decoy", "vulti-recent-2", "vulti", "vulti-x"]).to_string() } else { format!("e{i}") };
            entry(&id, "jo", time(r), "")
        })
        .collect();
    let newest = v.iter().map(|e| e.updated_at).max().unwrap_or(0);
    for id in device_ids(r) {
        let at = time(r);
        let e = Entry { id: format!("vulti-device-{id}"), username: name(r), updated_at: at, notes: notes(r, newest) };
        v.push(e);
    }
    shuffle(r, &mut v);
    v
}

pub fn random_seen(r: &mut Rng) -> Vec<DeviceSeen> {
    device_ids(r)
        .into_iter()
        .map(|id| DeviceSeen { id, name: name(r), synced_at: time(r), watermark: if r.chance(1, 4) { 0 } else { time(r) } })
        .collect()
}

pub fn random_read(r: &mut Rng) -> Vec<Seen> {
    random_seen(r).iter().map(|d| read(d, r.chance(1, 4))).collect()
}

/// Deletion markers, one in eight of a bookkeeping record.
pub fn random_deleted(r: &mut Rng) -> Vec<(String, u64)> {
    let n = if r.chance(1, 2) { 0 } else { r.below(6) };
    (0..n).map(|i| (if r.chance(1, 8) { format!("vulti-uses-{i}") } else { format!("d{i}") }, time(r))).collect()
}

/// The reader's clock: mostly right.
pub fn clock(r: &mut Rng) -> u64 {
    if r.chance(1, 5) { time(r) } else { NOW }
}

pub fn random_times(r: &mut Rng) -> Vec<u64> {
    let n = if r.chance(1, 10) { r.below(200) } else { r.below(12) };
    (0..n).map(|_| time(r)).collect()
}

/// `unseen_devices`' arguments: the records, this device, the roster, now.
pub fn random_ask(r: &mut Rng) -> (Vec<DeviceBehind>, u8, Vec<u8>, u64) {
    let ids = device_ids(r);
    let records: Vec<DeviceBehind> = ids
        .iter()
        .map(|&id| DeviceBehind { id, name: name(r), last_seen: time(r), missing: r.next_u64() as u32, oldest_missing: time(r), unknown: r.chance(1, 4) })
        .collect();
    let me = if r.chance(1, 8) { r.next_u64() as u8 } else { *r.pick(&ids) };
    let roster = roster(r, &ids);
    let now = if r.chance(1, 8) { time(r) } else { NOW };
    (records, me, roster, now)
}

/// Now and then a frame that is damaged.
fn hostile(r: &mut Rng, mut f: Vec<u8>) -> Vec<u8> {
    if r.chance(1, 12) {
        for _ in 0..r.range(1, 4) {
            r.damage(&mut f);
        }
    }
    f
}

pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    let r = &mut r;
    (0..n)
        .map(|_| match r.below(6) {
            0 => {
                let (records, me, roster, now) = random_ask(r);
                let me = if r.chance(1, 40) { r.next_u64() } else { me as u64 };
                Case::Unseen { behind: hostile(r, write_behind(&records)), me, roster, now }
            }
            1 => {
                let (d, c) = (random_read(r), random_times(r));
                Case::OfDevices { devices: hostile(r, write_read(&d)), changes: hostile(r, write_times(&c)) }
            }
            2 => {
                let mut d = random_seen(r);
                d.truncate(r.below(4) as usize);
                let ids = device_ids(r);
                Case::Unrecorded { devices: hostile(r, write_seen(&d)), roster: roster(r, &ids) }
            }
            3 => {
                let held = time(r);
                let notes = notes(r, held).into_bytes();
                Case::WrittenOver { updated_at: time(r), notes: hostile(r, notes), held }
            }
            _ => {
                let mut e = random_vault(r);
                if r.chance(1, 10) {
                    // An id of any shape, or a device twice.
                    let i = r.below(e.len() as u64) as usize;
                    e[i].id = r.pick(IDS).to_string();
                }
                let deleted = random_deleted(r);
                Case::OfEntries { entries: hostile(r, write_entries(&e)), deleted: hostile(r, write_deleted(&deleted)), now: clock(r) }
            }
        })
        .collect()
}
