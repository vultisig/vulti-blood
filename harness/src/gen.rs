//! Deterministic inputs for the usage seam (seam/usage.h): the same bytes
//! on every run and every machine, so the vectors file is stable and the
//! Blood port can be checked against it without this crate.

use crate::usage::{frame, Usage};
use serde_json::{json, Map, Value};

/// splitmix64.
pub struct Rng(pub u64);

impl Rng {
    pub fn new(seed: u64) -> Rng {
        Rng(seed)
    }

    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }

    /// 0..n (0 for n = 0).
    pub fn below(&mut self, n: u64) -> u64 {
        if n == 0 {
            0
        } else {
            self.next() % n
        }
    }

    /// One time in `n`.
    pub fn one_in(&mut self, n: u64) -> bool {
        self.below(n) == 0
    }
}

pub const DAY: u64 = 86_400;
/// 2026-12-24 12:00:00 UTC.
pub const NOW: u64 = 20_811 * DAY + 43_200;
/// Nows on and beside month, year and leap-day boundaries (UTC).
pub const BOUNDARY_NOWS: [u64; 8] = [
    20_819 * DAY - 1,      // 2026-12-31 23:59:59
    20_819 * DAY,          // 2027-01-01 00:00:00
    20_850 * DAY,          // 2027-02-01
    20_878 * DAY - 1,      // 2027-02-28 23:59:59
    20_878 * DAY,          // 2027-03-01
    21_243 * DAY,          // 2028-02-29
    21_244 * DAY,          // 2028-03-01
    21_184 * DAY + 43_200, // 2028-01-01 12:00
];

/// The id of entry `i`, as the apps' ids look (hex).
pub fn id(i: usize) -> String {
    format!("{:016x}", (i as u64 + 1).wrapping_mul(0x9E37_79B9_7F4A_7C15))
}

/// One record's notes as a JSON value: `entries` entries, each with up to
/// `days` distinct days in the two years before `now`, oldest first.
pub fn notes_value(rng: &mut Rng, entries: usize, days: usize, now: u64) -> Value {
    let today = now / DAY;
    let mut u = Map::new();
    for e in 0..entries {
        let mut ds: Vec<u64> = (0..days).map(|_| today - rng.below(730)).collect();
        ds.sort_unstable();
        ds.dedup();
        // Exactly `days` of them when the two years have room.
        let mut next = today.saturating_sub(729);
        while ds.len() < days && ds.len() < 730 {
            if ds.binary_search(&next).is_err() {
                ds.push(next);
                ds.sort_unstable();
            }
            next += 1;
        }
        let last_day = ds.last().copied().unwrap_or(today);
        let last = (last_day * DAY).saturating_add(rng.below(DAY)).min(now);
        let mut a = vec![Value::from(last)];
        for d in ds {
            a.push(d.into());
            a.push((1 + rng.below(5)).into());
        }
        u.insert(id(e), Value::Array(a));
    }
    let since = today - rng.below(800);
    json!({"v": 1, "since": since, "u": u})
}

pub fn notes(rng: &mut Rng, entries: usize, days: usize, now: u64) -> String {
    notes_value(rng, entries, days, now).to_string()
}

/// The records of devices 1, 2, ..., framed.
pub fn records(rng: &mut Rng, devices: usize, entries: usize, days: usize, now: u64) -> Vec<u8> {
    frame::records(&record_list(rng, devices, entries, days, now))
}

/// The records of devices 1, 2, ..., each with its notes.
pub fn record_list(rng: &mut Rng, devices: usize, entries: usize, days: usize, now: u64) -> Vec<(u8, String)> {
    (0..devices)
        .map(|d| ((d + 1) as u8, notes(rng, entries, days, now)))
        .collect()
}

/// `n` uses of the first `pool` entries, all within the last three days.
pub fn own_recent(rng: &mut Rng, n: usize, pool: usize, now: u64) -> Vec<(String, u64)> {
    (0..n)
        .map(|_| (id(rng.below(pool as u64) as usize), now - rng.below(3 * DAY)))
        .collect()
}

/// `n` uses of every kind the reference tells apart: recent, a repeat
/// inside the hour, exactly an hour on, a clock a little ahead, the
/// future, older than kept, an empty id, an entry not in the record.
pub fn own_mixed(rng: &mut Rng, n: usize, pool: usize, now: u64) -> Vec<(String, u64)> {
    let mut v: Vec<(String, u64)> = Vec::new();
    let mut prev: Option<(String, u64)> = None;
    for _ in 0..n {
        let e = id(rng.below(pool.max(1) as u64) as usize);
        let t = now.saturating_sub(rng.below(3 * DAY));
        let (e, t) = match rng.below(12) {
            0 => match &prev {
                Some((pe, pt)) => (pe.clone(), pt.saturating_add(rng.below(3_600))),
                None => (e, t),
            },
            1 => match &prev {
                Some((pe, pt)) => (pe.clone(), pt.saturating_add(3_600)),
                None => (e, t),
            },
            2 => (e, now.saturating_add(rng.below(3_601))),
            3 => (e, now.saturating_add(3_601 + rng.below(DAY))),
            4 => (e, now.saturating_sub(730 * DAY + rng.below(30 * DAY))),
            5 => (e, now.saturating_sub(729 * DAY).saturating_add(rng.below(DAY))),
            6 => (String::new(), t),
            7 => (id(pool + 1 + rng.below(5) as usize), t),
            _ => (e, t),
        };
        prev = Some((e.clone(), t));
        v.push((e, t));
    }
    v
}

/// One case of the vectors file: the operation and the bytes handed to
/// the seam. `add`: `a` is the notes before, `b` the own uses. `entry`:
/// `a` the records, `b` the id. `summary`: `a` the records, `b` empty.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: &'static str,
    pub a: Vec<u8>,
    pub b: Vec<u8>,
    pub now: u64,
}

impl Case {
    pub fn add(prev: impl AsRef<[u8]>, own: impl AsRef<[u8]>, now: u64) -> Case {
        Case { op: "add", a: prev.as_ref().to_vec(), b: own.as_ref().to_vec(), now }
    }

    pub fn entry(records: impl AsRef<[u8]>, id: impl AsRef<[u8]>, now: u64) -> Case {
        Case { op: "entry", a: records.as_ref().to_vec(), b: id.as_ref().to_vec(), now }
    }

    pub fn summary(records: impl AsRef<[u8]>, now: u64) -> Case {
        Case { op: "summary", a: records.as_ref().to_vec(), b: Vec::new(), now }
    }

    pub fn run(&self, u: &dyn Usage) -> Option<Vec<u8>> {
        run(u, self.op, &self.a, &self.b, self.now).expect("a generated case has a known op")
    }
}

/// Runs an operation named as in the vectors file. `Err` for a case that
/// is not one (a damaged file).
pub fn run(u: &dyn Usage, op: &str, a: &[u8], b: &[u8], now: u64) -> Result<Option<Vec<u8>>, String> {
    match op {
        "add" => Ok(u.add(a, b, now)),
        "entry" => Ok(u.entry(a, b, now)),
        "summary" => Ok(u.summary(a, now)),
        _ => Err(format!("unknown op \"{op}\"")),
    }
}

fn own1(id: &str, t: u64) -> Vec<u8> {
    frame::own(&[(id, t)])
}

/// Frames that are not frames: short, long, a count with nothing behind
/// it, a length past the end. `good` is a whole frame to damage.
fn bad_frames(good: &[u8]) -> Vec<Vec<u8>> {
    let mut v: Vec<Vec<u8>> = vec![
        vec![],
        vec![1],
        vec![1, 0, 0],
        vec![1, 0, 0, 0],
        vec![0xff, 0xff, 0xff, 0xff],
        vec![0, 0, 0, 0, 0],
    ];
    if good.len() > 4 {
        // One byte short; one byte over; one item more than it holds.
        v.push(good[..good.len() - 1].to_vec());
        let mut over = good.to_vec();
        over.push(0);
        v.push(over);
        let mut more = good.to_vec();
        more[0] = more[0].wrapping_add(1);
        v.push(more);
    }
    v
}

const U32_MAX: u64 = u32::MAX as u64;

/// The vectors: a few hundred cases, the same every run.
pub fn cases() -> Vec<Case> {
    let mut rng = Rng::new(0x5655_4C54_4942_4C44); // "VULTIBLD"
    let mut out = Vec::new();
    let today = NOW / DAY;
    let none: Vec<(String, u64)> = Vec::new();
    let no_own = frame::own(&none);

    // ---- add: by hand ----
    let small = notes(&mut rng, 3, 4, NOW);
    let e0 = id(0);
    let recent = own1(&e0, NOW - 60);
    // Nothing before, nothing new.
    out.push(Case::add("", &no_own, NOW));
    // A first use starts the record.
    out.push(Case::add("", &recent, NOW));
    out.push(Case::add(&small, &no_own, NOW));
    out.push(Case::add(&small, &recent, NOW));
    // Malformed, wrong version, wrong shapes.
    for prev in [
        "{",
        "not json",
        "null",
        "[]",
        "{\"v\":2,\"since\":20000,\"u\":{}}",
        "{\"since\":20000,\"u\":{}}",
        "{\"v\":1,\"u\":{}}",
        "{\"v\":1,\"since\":20000}",
        "{\"v\":1,\"since\":20000,\"u\":[]}",
        "{\"v\":1,\"since\":-1,\"u\":{}}",
        "{\"v\":1,\"since\":20000.5,\"u\":{}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"a\":[]}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"a\":7}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"a\":[\"x\"]}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"a\":[1,\"d\",1]}}",
        " ",
        // What two JSON readers most easily disagree on: a number no
        // double holds, a repeated key and a repeated id (the last of
        // each counts), half a surrogate pair, text after the value, an
        // escaped id, nesting at and past serde_json's depth.
        "{\"v\":1,\"since\":20000,\"u\":{},\"x\":1e400}",
        "{\"v\":1,\"since\":20000,\"u\":{},\"x\":-1e400}",
        "{\"v\":1,\"since\":20000,\"u\":{},\"x\":1e-400}",
        "{\"v\":2,\"since\":1,\"u\":7,\"v\":1,\"since\":20000,\"u\":{}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"k\":[5,20000,1],\"a\":[5],\"k\":[6,20001,2]}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"k\":[5,20000,1],\"k\":7}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"\\ud83d\":[5]}}",
        "{\"v\":1,\"since\":20000,\"u\":{\"\\ud83d\\udd11\\u0041\\/\":[5,20000,1]}}",
        "{\"v\":1,\"since\":20000,\"u\":{}} x",
        "{\"v\":1,\"since\":20000,\"u\":{}}{}",
        "{\"v\":1.0,\"since\":20000,\"u\":{}}",
        "{\"v\":1,\"since\":2e4,\"u\":{}}",
        "{\"v\":1,\"since\":020000,\"u\":{}}",
        "\u{feff}{\"v\":1,\"since\":20000,\"u\":{}}",
    ] {
        out.push(Case::add(prev, &recent, NOW));
    }
    for depth in [126usize, 127, 128, 200] {
        let deep = format!(
            "{{\"v\":1,\"since\":20000,\"u\":{{}},\"x\":{}{}}}",
            "[".repeat(depth),
            "]".repeat(depth)
        );
        out.push(Case::add(&deep, &recent, NOW));
    }
    // Notes that are not UTF-8.
    out.push(Case::add(b"{\"v\":1,\"since\":20000,\"u\":{\"\xff\":[5]}}", &recent, NOW));
    // Own uses that are not a frame, or whose id is not UTF-8.
    for own in bad_frames(&recent) {
        out.push(Case::add(&small, &own, NOW));
    }
    out.push(Case::add(&small, frame::own(&[(&b"\xff\xfe"[..], NOW - 5)]), NOW));
    out.push(Case::add(&small, frame::own(&[(&b"ok"[..], NOW - 5), (&b"\xc3\x28"[..], NOW - 4)]), NOW));
    // Spaces and key order in the input; zero counts and an odd tail are
    // dropped; days out of order are sorted.
    let loose = format!(
        "{{ \"u\" : {{ \"b\" : [ {l}, {d2}, 2, {d1}, 1, {d3}, 0, {d2} ] , \"a\":[{l}] }}, \"since\" : {s}, \"v\" : 1 }}",
        l = NOW - 7_200,
        d1 = today - 9,
        d2 = today - 3,
        d3 = today - 1,
        s = today - 40,
    );
    out.push(Case::add(&loose, frame::own(&[("b", NOW - 30), ("c", NOW - 20)]), NOW));
    out.push(Case::add(&loose, &no_own, NOW));
    // The hour: inside it, on it, past it; the same use twice; out of order.
    let base = NOW - 10_000;
    for (a, b) in [(0, 3_599), (0, 3_600), (0, 3_601), (0, 0), (3_600, 0), (7_200, 3_600)] {
        out.push(Case::add("", frame::own(&[("k", base + a), ("k", base + b)]), NOW));
    }
    // Uses at the same second keep the order given.
    out.push(Case::add("", frame::own(&[("z", base), ("a", base), ("m", base), ("a", base)]), NOW));
    let after = format!("{{\"v\":1,\"since\":{},\"u\":{{\"k\":[{base},{},1]}}}}", today - 5, base / DAY);
    for t in [base - 1, base, base + 3_599, base + 3_600] {
        out.push(Case::add(&after, own1("k", t), NOW));
    }
    // The clock: a little ahead is counted, more is not.
    for t in [NOW, NOW + 3_599, NOW + 3_600, NOW + 3_601, NOW + DAY] {
        out.push(Case::add("", own1("k", t), NOW));
    }
    // Two years: the last day kept, the first dropped.
    for back in [729, 730, 731] {
        out.push(Case::add("", own1("k", NOW - back * DAY), NOW));
    }
    // Old days in a record go when something is added, and an entry left
    // with none goes with them.
    let old = format!(
        "{{\"v\":1,\"since\":{s},\"u\":{{\"gone\":[{l},{d0},3],\"kept\":[{l},{d0},1,{d1},2,{d2},4]}}}}",
        s = today - 900,
        l = NOW - 800 * DAY,
        d0 = today - 800,
        d1 = today - 731,
        d2 = today - 730,
    );
    out.push(Case::add(&old, &recent, NOW));
    out.push(Case::add(&old, &no_own, NOW));
    // Empty ids, and ids that need escaping.
    out.push(Case::add("", own1("", NOW - 1), NOW));
    out.push(Case::add("", frame::own(&[("", NOW - 1), ("a", NOW - 2)]), NOW));
    let odd_ids = frame::own(&[
        ("quote\"back\\slash", NOW - 50),
        ("tab\tline\n", NOW - 40),
        ("caf\u{e9} \u{1f511} \u{65e5}\u{672c}", NOW - 30),
        ("\u{1}\u{7f}", NOW - 20),
        ("Z", NOW - 10),
        ("a", NOW - 9),
        ("A", NOW - 8),
        ("\u{0}\u{1f}/<>&'\u{2028}", NOW - 7),
    ]);
    out.push(Case::add("", &odd_ids, NOW));
    // The cap: a record over 20,000 cells loses exactly what is over, the
    // oldest days first, by id within a day.
    let over = notes(&mut rng, 2_100, 10, NOW);
    out.push(Case::add(&over, frame::own(&own_recent(&mut rng, 5, 2_100, NOW)), NOW));
    let full = notes(&mut rng, 2_000, 10, NOW);
    out.push(Case::add(&full, frame::own(&own_recent(&mut rng, 40, 2_400, NOW)), NOW));

    // ---- add: the ends of the ranges (the reference once overflowed) ----
    // The clock at its last second, and near it.
    for now in [u64::MAX, u64::MAX - 3_599, u64::MAX - 3_600, u64::MAX - DAY] {
        out.push(Case::add("", own1("k", now), now));
        out.push(Case::add("", own1("k", now.saturating_sub(10)), now));
        out.push(Case::add("", own1("k", u64::MAX), now));
        out.push(Case::add(&small, own1(&e0, now), now));
    }
    // The clock at its first second.
    out.push(Case::add("", own1("k", 0), 0));
    out.push(Case::add("", own1("k", 3_600), 0));
    out.push(Case::add("", own1("k", 3_601), 0));
    // A last use at the end of time, and near it.
    for last in [u64::MAX, u64::MAX - 5, u64::MAX - 3_600, u64::MAX - 3_601] {
        let prev = format!("{{\"v\":1,\"since\":{today},\"u\":{{\"k\":[{last},{today},1]}}}}");
        out.push(Case::add(&prev, own1("k", NOW), NOW));
        out.push(Case::add(&prev, own1("k", u64::MAX), u64::MAX));
    }
    // A count at its most; a day at the end of its range and past it (a
    // day or a count past 32 bits is left out); since at its most.
    for (day, count) in [
        (today, U32_MAX),
        (today, U32_MAX + 1),
        (today, U32_MAX + 7),
        (U32_MAX, 3),
        (U32_MAX - 1, 3),
        (U32_MAX + 1 + today, 3),
        (U32_MAX - 730, 3),
        (U32_MAX - 729, 3),
    ] {
        let prev = format!(
            "{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{day},{count}],\"j\":[{l},{d},1]}}}}",
            s = U32_MAX,
            l = NOW - 7_200,
            d = today - 1,
        );
        out.push(Case::add(&prev, frame::own(&[("k", NOW), ("j", NOW)]), NOW));
        out.push(Case::add(&prev, own1("k", u64::MAX - 1), u64::MAX));
    }

    // ---- add: generated ----
    for i in 0..110 {
        let now = if i % 10 == 9 {
            BOUNDARY_NOWS[(i / 10) % BOUNDARY_NOWS.len()]
        } else {
            NOW + rng.below(30 * DAY)
        };
        let entries = rng.below(25) as usize;
        let prev = if rng.one_in(5) {
            String::new()
        } else {
            let days = rng.below(12) as usize;
            notes(&mut rng, entries, days, now)
        };
        let n = rng.below(20) as usize;
        let own = own_mixed(&mut rng, n, entries.max(3), now);
        out.push(Case::add(&prev, frame::own(&own), now));
    }

    // ---- entry and summary: by hand ----
    let three = records(&mut rng, 3, 6, 8, NOW);
    let no_records = frame::records::<&str>(&[]);
    out.push(Case::entry(&no_records, &e0, NOW));
    out.push(Case::summary(&no_records, NOW));
    out.push(Case::entry(&three, id(99), NOW));
    out.push(Case::entry(&three, "", NOW));
    // An id that is not UTF-8.
    out.push(Case::entry(&three, b"\xff", NOW));
    // Records that are not a frame.
    for recs in bad_frames(&three) {
        out.push(Case::entry(&recs, &e0, NOW));
        out.push(Case::summary(&recs, NOW));
    }
    // A record that does not parse is skipped; the others still count.
    // Device 0 and 255; the same device twice; a use only in the future
    // or only past two years.
    let (s, s2, l, l2) = (today - 100, today - 900, NOW - 3 * DAY, NOW - 60);
    let (d1, d2, d3, d4, d5, d6) = (today - 91, today - 90, today - 731, today - 730, today + 1, today + 2);
    let mixed = frame::records(&[
        (0u8, format!("{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{d1},2,{d2},3]}}}}").into_bytes()),
        (7, b"{\"v\":2,\"since\":1,\"u\":{\"k\":[9,9,9]}}".to_vec()),
        (7, b"\"text\"".to_vec()),
        (7, b"{".to_vec()),
        (7, b"".to_vec()),
        (7, b"{\"v\":1,\"since\":1,\"u\":{\"k\":[9,9,9]},\"x\":1e999}".to_vec()),
        (7, b"{\"v\":1,\"since\":1,\"u\":{\"k\":[9,9,9],\"\xff\":[1]}}".to_vec()),
        (
            255,
            format!("{{\"v\":1,\"since\":{s2},\"u\":{{\"k\":[{l2},{d3},5,{d4},1,{d5},7,{d6},9],\"j\":[{l},{d2},1]}}}}")
                .into_bytes(),
        ),
        (255, format!("{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{d2},2]}}}}").into_bytes()),
        (3, format!("{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{d2},5]}}}}").into_bytes()),
    ]);
    for now in [NOW, NOW + DAY, NOW + 89 * DAY, NOW + 400 * DAY, NOW + 731 * DAY] {
        out.push(Case::entry(&mixed, "k", now));
        out.push(Case::entry(&mixed, "j", now));
        out.push(Case::summary(&mixed, now));
    }
    // Months: one use on each side of every boundary, read at each now.
    let mut u = Vec::new();
    for now in BOUNDARY_NOWS {
        let d = now / DAY;
        for x in [d.saturating_sub(1), d, d + 1, d.saturating_sub(31), d.saturating_sub(365)] {
            u.push(x);
        }
    }
    u.sort_unstable();
    u.dedup();
    let cells: Vec<String> = u.iter().map(|d| format!("{d},1")).collect();
    let months = frame::records(&[(
        1u8,
        format!(
            "{{\"v\":1,\"since\":{},\"u\":{{\"k\":[{},{}]}}}}",
            u[0],
            u[u.len() - 1] * DAY,
            cells.join(",")
        ),
    )]);
    for now in BOUNDARY_NOWS {
        out.push(Case::entry(&months, "k", now));
        out.push(Case::summary(&months, now));
    }
    // Ids that need escaping come back as they are.
    let odd = frame::records(&[(
        2u8,
        format!(
            "{{\"v\":1,\"since\":{s},\"u\":{{\"quote\\\"back\\\\slash\":[{l},{d},1],\"caf\u{e9} \u{1f511}\":[{l},{d},2],\"\\u0001\":[{l},{d},3],\"\":[{l},{d},4]}}}}",
            s = today - 10,
            l = NOW - 100,
            d = today,
        ),
    )]);
    out.push(Case::summary(&odd, NOW));
    out.push(Case::entry(&odd, "caf\u{e9} \u{1f511}", NOW));
    out.push(Case::entry(&odd, "quote\"back\\slash", NOW));
    out.push(Case::entry(&odd, "", NOW));

    // ---- entry and summary: the ends of the ranges ----
    // Days at the end of their range are the future; counts add up to the
    // most a count can be and stay there; a clock at its end.
    let far = frame::records(&[
        (
            1u8,
            format!(
                "{{\"v\":1,\"since\":19000,\"u\":{{\"x\":[{NOW},{today},2,{},7,{U32_MAX},9],\"y\":[{},{today},{U32_MAX}]}}}}",
                U32_MAX - 1,
                u64::MAX
            ),
        ),
        (
            2,
            format!(
                "{{\"v\":1,\"since\":{U32_MAX},\"u\":{{\"x\":[{NOW},{},{U32_MAX},{today},1],\"y\":[5,{},{U32_MAX},{today},{U32_MAX}]}}}}",
                today - 1,
                today - 1
            ),
        ),
        (
            2,
            format!("{{\"v\":1,\"since\":0,\"u\":{{\"y\":[{NOW},{today},{}],\"z\":[1,{},4]}}}}", U32_MAX + 1 + 9, U32_MAX + 1 + today),
        ),
    ]);
    for now in [NOW, NOW + DAY, u64::MAX, u64::MAX - DAY, 0, U32_MAX * DAY, (U32_MAX - 1) * DAY, (U32_MAX - 90) * DAY, (U32_MAX + 1) * DAY + 5] {
        for which in ["x", "y", "z"] {
            out.push(Case::entry(&far, which, now));
        }
        out.push(Case::summary(&far, now));
    }

    // ---- entry and summary: generated ----
    for i in 0..70 {
        let now = if i % 7 == 6 {
            BOUNDARY_NOWS[(i / 7) % BOUNDARY_NOWS.len()]
        } else {
            NOW + rng.below(60 * DAY)
        };
        let devices = 1 + rng.below(4) as usize;
        let entries = 1 + rng.below(12) as usize;
        let days = rng.below(30) as usize;
        // Records made for an earlier day, read later: some days age out.
        let made = now - rng.below(200 * DAY);
        let recs = records(&mut rng, devices, entries, days, made);
        let which = id(rng.below(entries as u64 + 2) as usize);
        out.push(Case::entry(&recs, &which, now));
    }
    for i in 0..45 {
        let now = if i % 9 == 8 {
            BOUNDARY_NOWS[(i / 9) % BOUNDARY_NOWS.len()]
        } else {
            NOW + rng.below(60 * DAY)
        };
        let devices = rng.below(5) as usize;
        let entries = rng.below(15) as usize;
        let days = rng.below(20) as usize;
        let made = now - rng.below(200 * DAY);
        let recs = records(&mut rng, devices, entries, days, made);
        out.push(Case::summary(&recs, now));
    }
    out.extend(hardening_cases());
    out
}

/// The cases that show each fix of blood/usage/HARDENING.md: what the
/// reference did wrong before it, at the size a vectors file can hold.
fn hardening_cases() -> Vec<Case> {
    let mut out = Vec::new();
    let today = NOW / DAY;
    let (d1, d2, d3) = (today - 1, today - 2, today - 3);
    let recs = |notes: &str| frame::records(&[(1u8, notes), (2u8, &format!("{{\"v\":1,\"since\":{d3},\"u\":{{\"a\":[{},{d1},1]}}}}", NOW - DAY))]);

    // 1. A damaged number is left out alone, never read as a smaller one.
    let damaged = format!(
        "{{\"v\":1,\"since\":19000,\"u\":{{\"a\":[{l},{today},2,{},7,{d1},{},{d2},3],\
         \"b\":[{l},{d3},1.5,{d2},-1,{d1},\"2\",{today},4],\"c\":[-3,{today},1],\"d\":7,\"e\":[],\
         \"f\":[{l},{today},1],\"g\":[null],\"h\":[{l},{today}],\"i\":[{l},[{today},1],{d1},2,{today},{{}}]}}}}",
        U32_MAX + 1 + today,
        U32_MAX + 2,
        l = NOW - 7_200
    );
    for id in ["a", "b", "c", "d", "e", "f", "g", "h", "i", "new"] {
        out.push(Case::add(&damaged, own1(id, NOW), NOW));
        out.push(Case::entry(recs(&damaged), id, NOW));
    }
    out.push(Case::summary(recs(&damaged), NOW));
    // `since` damaged or missing: no day, set again by the next use.
    for since in ["4294967301", "4294967296", "4294967295", "4294967294", "-1", "\"x\"", "1.5", "null", "[]", "1e3", "18446744073709551616"] {
        for u in [format!("\"a\":[{},{d2},2,{d3},1],\"b\":[1,{},1]", NOW - DAY, today + 900), format!("\"b\":[1,{},1]", today + 900), String::new()] {
            let notes = format!("{{\"v\":1,\"since\":{since},\"u\":{{{u}}}}}");
            out.push(Case::add(&notes, own1("a", NOW), NOW));
            out.push(Case::summary(frame::records(&[(1u8, &notes)]), NOW));
        }
    }
    for notes in [format!("{{\"v\":1,\"u\":{{\"a\":[{},{d2},2]}}}}", NOW - DAY), "{\"v\":1,\"u\":{}}".to_string(), "{\"v\":1,\"since\":5}".to_string(), "{\"v\":1,\"since\":5,\"u\":[]}".to_string()] {
        out.push(Case::add(&notes, own1("a", NOW), NOW));
        out.push(Case::summary(frame::records(&[(1u8, &notes)]), NOW));
    }
    // A time past the last day there is.
    for t in [U32_MAX * DAY + 5, (U32_MAX + 6) * DAY, (U32_MAX + 1 + today) * DAY] {
        out.push(Case::add("", own1("a", t), t));
        out.push(Case::add("", own1("a", t), t.saturating_add(3 * DAY)));
        out.push(Case::add(&damaged, own1("a", t), t));
        out.push(Case::entry(recs(&damaged), "a", t));
    }

    // 2. A day listed twice is one day.
    let twice = format!("{{\"v\":1,\"since\":19000,\"u\":{{\"a\":[{},{today},1,{d1},4,{today},2,{today},{U32_MAX},{d1},1]}}}}", NOW - 7_200);
    out.push(Case::add(&twice, own1("a", NOW), NOW));
    out.push(Case::add(&twice, own1("b", NOW), NOW));
    out.push(Case::entry(recs(&twice), "a", NOW));
    out.push(Case::summary(recs(&twice), NOW));

    // 3. A last use from the future holds nothing back, and is not shown.
    for far in [NOW + 3_599, NOW + 3_600, NOW + 3_601, NOW + 400 * DAY, u64::MAX - 5, u64::MAX] {
        let stuck = format!("{{\"v\":1,\"since\":19000,\"u\":{{\"a\":[{far},{d3},2],\"k\":[{far}]}}}}");
        out.push(Case::add(&stuck, own1("a", NOW), NOW));
        out.push(Case::add(&stuck, own1("k", NOW), NOW));
        out.push(Case::add(&stuck, own1("other", NOW), NOW));
        out.push(Case::add(&stuck, frame::own(&[("a", NOW - 60), ("a", NOW), ("a", NOW + 3_600)]), NOW));
        out.push(Case::entry(recs(&stuck), "a", NOW));
        out.push(Case::entry(frame::records(&[(1u8, &stuck)]), "a", NOW));
        out.push(Case::summary(recs(&stuck), NOW));
        out.push(Case::summary(frame::records(&[(1u8, &stuck)]), NOW));
    }

    // 4 and 5. Over the most a record keeps: exactly as many go as are
    // over, days yet to come first, then the oldest, by id within a day;
    // an entry left with no day keeps its last use and is not counted again.
    let full = full_record();
    for own in [
        frame::own(&[("new", NOW)]),
        frame::own(&[("new", NOW), ("only", (today - 300) * DAY + 7)]),
    ] {
        out.push(Case::add(&full, own, NOW));
    }
    // An entry with a last use and no day: within the two years it stays
    // and holds a repeat back; past them, none or from the future, it goes.
    let bare = format!(
        "{{\"v\":1,\"since\":19000,\"u\":{{\"in\":[{}],\"edge\":[{}],\"old\":[{}],\"none\":[0],\"far\":[{}],\"x\":[{},{d1},1]}}}}",
        NOW - 100,
        (today - 730) * DAY,
        (today - 731) * DAY + DAY - 1,
        NOW + 9 * DAY,
        NOW - DAY
    );
    for own in [own1("in", NOW), own1("in", NOW - 100), own1("in", NOW + 3_500), own1("x", NOW), own1("edge", (today - 730) * DAY), own1("old", NOW), own1("none", NOW), own1("far", NOW)] {
        out.push(Case::add(&bare, own, NOW));
    }
    out.push(Case::add(&bare, own1("in", NOW + 2 * 3_600), NOW + 2 * 3_600));
    for id in ["in", "old", "none", "far", "x"] {
        out.push(Case::entry(recs(&bare), id, NOW));
    }
    out.push(Case::summary(recs(&bare), NOW));

    // 6. The summary is in the order of the ids, whatever the records' order.
    let a = format!("{{\"v\":1,\"since\":{d3},\"u\":{{\"b\":[{NOW},{today},1],\"Z\":[{NOW}],\"\u{00e9}\":[5,{d1},2],\"a\":[9,{d2},3],\"\":[1,{today},1]}}}}");
    let b = format!("{{\"v\":1,\"since\":{d2},\"u\":{{\"z\":[7,{d1},1],\"a\":[{NOW},{today},4],\"B\":[3,{d3},1]}}}}");
    out.push(Case::summary(frame::records(&[(1u8, &a), (2u8, &b)]), NOW));
    out.push(Case::summary(frame::records(&[(2u8, &b), (1u8, &a)]), NOW));
    out.push(Case::summary(frame::records(&[(9u8, &b), (9u8, &b), (1u8, &a)]), NOW));

    // An id written twice, among others and out of order: the last counts,
    // even when it is no list.
    for last in [format!("[{},{d1},2]", NOW - DAY), "7".to_string(), "[]".to_string()] {
        let again = format!("{{\"v\":1,\"since\":19000,\"u\":{{\"b\":[5,{d3},4],\"a\":[{},{today},1],\"c\":[6,{d2},3],\"a\":{last}}}}}", NOW - 7_200);
        out.push(Case::add(&again, own1("b", NOW), NOW));
        out.push(Case::entry(recs(&again), "a", NOW));
        out.push(Case::summary(recs(&again), NOW));
    }
    out
}

/// A record over the most it keeps before anything is added: 2,000
/// entries of ten days each, every entry sharing the oldest day, one
/// entry with only that day, and one with days yet to come.
fn full_record() -> String {
    let today = NOW / DAY;
    let mut u = Map::new();
    for e in 0..2_000usize {
        let mut a = vec![Value::from((today - 300) * DAY + e as u64)];
        // Ten days each; the oldest day is shared by every entry.
        for k in 0..10u64 {
            a.push((today - 300 + k * (1 + e as u64 % 3)).into());
            a.push((1 + e as u64 % 4).into());
        }
        u.insert(id(e), Value::Array(a));
    }
    u.insert("only".into(), json!([(today - 300) * DAY + 7, today - 300, 9]));
    u.insert("ahead".into(), json!([NOW - DAY, today + 1, 1, today + 2, 2, today + 400, 3, U32_MAX, 4]));
    json!({"v": 1, "since": today - 400, "u": u}).to_string()
}

/// Cases too large for the vectors file, for comparing two
/// implementations directly: more entries used on one day than a record
/// keeps, and a full record of entries with one day each.
pub fn heavy_cases() -> Vec<Case> {
    let mut out = Vec::new();
    let today = NOW / DAY;
    let record = |n: usize, day: u64, extra: &[(&str, Value)]| {
        let mut u = Map::new();
        for e in 0..n {
            u.insert(format!("e{e:05}"), json!([day * DAY + e as u64 % 1_000, day, 1 + e as u64 % 3]));
        }
        for (id, v) in extra {
            u.insert(id.to_string(), v.clone());
        }
        json!({"v": 1, "since": today - 500, "u": u}).to_string()
    };
    // The full record of the vectors, with more uses.
    let full = full_record();
    let first = id(0);
    let mut by_id: Vec<String> = (0..2_000).map(id).collect();
    by_id.sort();
    out.push(Case::add(&full, frame::own(&[("n1", NOW), ("n2", NOW - 1), ("n3", NOW - 2), ("n4", NOW - 3), ("n5", NOW - 4), (&first, NOW)]), NOW));
    out.push(Case::add(&full, frame::own(&by_id[..40].iter().map(|i| (i.as_str(), NOW - 9)).collect::<Vec<_>>()), NOW));
    // One over, all on today; then far over.
    out.push(Case::add(record(20_000, today, &[]), own1("x", NOW), NOW));
    out.push(Case::add(record(20_500, today, &[]), own1("x", NOW), NOW));
    // A full record of old days, and uses whose day is about to go.
    let old = record(20_000, today - 200, &[]);
    out.push(Case::add(&old, frame::own(&[("e00000", (today - 200) * DAY), ("x", NOW)]), NOW));
    out.push(Case::add(&old, frame::own(&[("e00003", NOW), ("e00001", NOW - 5), ("x", NOW), ("y", NOW - DAY)]), NOW));
    // Days yet to come, and one that never comes, go before any counted.
    let ahead = record(
        19_996,
        today - 200,
        &[("ahead", json!([NOW - DAY, today - 200, 1, today + 1, 1, today + 2, 2, today + 400, 3, U32_MAX, 4])), ("e00000", json!([5, today - 200, 1, today + 3, 1]))],
    );
    for n in 1..=7u64 {
        let own: Vec<(String, u64)> = (0..n).map(|i| (format!("n{i}"), NOW - i)).collect();
        out.push(Case::add(&ahead, frame::own(&own), NOW));
    }
    // A clock behind the record: every day is yet to come.
    out.push(Case::add(&old, own1("x", 19_000 * DAY), 19_000 * DAY));
    out.push(Case::add(&ahead, own1("x", 19_000 * DAY), 19_000 * DAY));
    out
}

/// What a number in an input is swapped for by [`random_cases`]: the
/// forms two JSON readers most easily disagree on.
const ODD_NUMBERS: [&str; 20] = [
    "0",
    "1.0",
    "1e2",
    "1E+2",
    "-0",
    "-1",
    "01",
    "4294967295",
    "4294967296",
    "18446744073709551615",
    "18446744073709551616",
    "\"5\"",
    "null",
    "true",
    "1.5",
    "[]",
    "1e400",
    "4294967294",
    "4294966566",
    "18446744073709551610",
];

/// One byte range of `s` holding a run of digits, chosen by `rng`.
fn digit_run(rng: &mut Rng, s: &str) -> Option<(usize, usize)> {
    let b = s.as_bytes();
    let mut runs = Vec::new();
    let mut i = 0;
    while i < b.len() {
        if b[i].is_ascii_digit() {
            let from = i;
            while i < b.len() && b[i].is_ascii_digit() {
                i += 1;
            }
            runs.push((from, i));
        } else {
            i += 1;
        }
    }
    if runs.is_empty() {
        None
    } else {
        Some(runs[rng.below(runs.len() as u64) as usize])
    }
}

/// Damages one input the way a bad record or a careless caller would:
/// most often not at all, else a number swapped for an odd one, a cut, a
/// byte changed, spaces added or a member repeated.
fn damage(rng: &mut Rng, s: String) -> String {
    match rng.below(16) {
        0 | 1 => match digit_run(rng, &s) {
            Some((a, b)) => {
                let n = ODD_NUMBERS[rng.below(ODD_NUMBERS.len() as u64) as usize];
                format!("{}{}{}", &s[..a], n, &s[b..])
            }
            None => s,
        },
        2 => {
            // Cut short, on a character boundary.
            let mut at = rng.below(s.len() as u64 + 1) as usize;
            while !s.is_char_boundary(at) {
                at -= 1;
            }
            s[..at].to_string()
        }
        3 => {
            // One ASCII byte changed for another.
            let b = s.as_bytes();
            let spots: Vec<usize> = (0..b.len()).filter(|i| b[*i].is_ascii()).collect();
            if spots.is_empty() {
                return s;
            }
            let at = spots[rng.below(spots.len() as u64) as usize];
            const WITH: &[u8] = b"{}[]\",:0919 \\ntx-e.";
            let with = WITH[rng.below(WITH.len() as u64) as usize];
            let mut v = b.to_vec();
            v[at] = with;
            String::from_utf8(v).unwrap_or(s)
        }
        4 => s.replace(',', " ,\n\t").replace(':', " : "),
        5 => {
            // The whole value twice in an array, or trailing text.
            match rng.below(3) {
                0 => format!("{s}{s}"),
                1 => format!("{s} x"),
                _ => format!(" \n{s}\t "),
            }
        }
        _ => s,
    }
}

/// Bends a record the ways the hardening is about, about one time in
/// three: a last use or a day from the future, a day listed twice, an
/// entry with no day, a `since` out of range or missing.
fn skew(rng: &mut Rng, notes: String, now: u64) -> String {
    if rng.below(3) != 0 {
        return notes;
    }
    let Ok(mut v) = serde_json::from_str::<Value>(&notes) else {
        return notes;
    };
    let today = now / DAY;
    let far = |rng: &mut Rng| match rng.below(5) {
        0 => now.saturating_add(3_600),
        1 => now.saturating_add(3_601),
        2 => now.saturating_add(rng.below(900 * DAY)),
        3 => u64::MAX - rng.below(4_000),
        _ => now.saturating_sub(rng.below(800 * DAY)),
    };
    if let Some(u) = v.get_mut("u").and_then(Value::as_object_mut) {
        for (_, a) in u.iter_mut() {
            let Some(a) = a.as_array_mut() else { continue };
            match rng.below(8) {
                0 => a[0] = far(rng).into(),
                1 => {
                    a.push(today.saturating_add(rng.below(4)).into());
                    a.push((1 + rng.below(3)).into());
                }
                2 => {
                    a.push(today.saturating_add(2 + rng.below(1_000)).into());
                    a.push((1 + rng.below(3)).into());
                }
                3 if a.len() > 2 => {
                    let (d, c) = (a[1].clone(), a[2].clone());
                    a.push(d);
                    a.push(c);
                }
                4 => {
                    a.truncate(1);
                    if rng.one_in(2) {
                        a[0] = far(rng).into();
                    }
                }
                5 => {
                    a.push((u32::MAX as u64 + rng.below(3) * today).into());
                    a.push((u32::MAX as u64 - 1 + rng.below(3)).into());
                }
                _ => {}
            }
        }
    }
    match rng.below(8) {
        0 => v["since"] = (u32::MAX as u64 + rng.below(2)).into(),
        1 => v["since"] = today.saturating_add(rng.below(500)).into(),
        2 => {
            v.as_object_mut().map(|o| o.remove("since"));
        }
        _ => {}
    }
    v.to_string()
}

/// Damages a frame: most often not at all, else cut short, a byte
/// changed, or bytes added.
fn damage_frame(rng: &mut Rng, mut f: Vec<u8>) -> Vec<u8> {
    match rng.below(24) {
        0 => {
            let at = rng.below(f.len() as u64 + 1) as usize;
            f.truncate(at);
        }
        1 if !f.is_empty() => {
            // Most often in the count or a length, where it matters.
            let at = if rng.one_in(2) { rng.below(f.len().min(16) as u64) } else { rng.below(f.len() as u64) } as usize;
            f[at] = rng.next() as u8;
        }
        2 => f.push(rng.next() as u8),
        _ => {}
    }
    f
}

/// A now: most often around the vectors', sometimes at a boundary or at
/// an end of its range.
fn random_now(rng: &mut Rng) -> u64 {
    match rng.below(16) {
        0 | 1 => BOUNDARY_NOWS[rng.below(BOUNDARY_NOWS.len() as u64) as usize],
        2 | 3 => NOW - rng.below(400 * DAY),
        4 => u64::MAX - rng.below(2 * DAY),
        5 => rng.below(1_000 * DAY),
        6 => (u32::MAX as u64 - rng.below(800)) * DAY + rng.below(DAY),
        _ => NOW + rng.below(90 * DAY),
    }
}

/// `n` random cases from `seed`, for comparing two implementations of
/// the seam beyond the vectors file: every operation, sizes from empty to
/// a few hundred cells, about a third of the notes damaged, some frames
/// damaged, and nows and numbers at the ends of their ranges. The same
/// cases for the same seed and `n`.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut rng = Rng::new(seed ^ 0xD1FF_E2E4_71A1_0000);
    let mut out = Vec::with_capacity(n);
    for _ in 0..n {
        let now = random_now(&mut rng);
        let entries = rng.below(20) as usize;
        let days = rng.below(16) as usize;
        // Made for an earlier day, so some of it has aged.
        let made = now.saturating_sub(rng.below(300 * DAY)).max(800 * DAY);
        match rng.below(3) {
            0 => {
                let prev = if rng.one_in(4) {
                    String::new()
                } else {
                    let p = notes(&mut rng, entries, days, made);
                    let p = skew(&mut rng, p, now);
                    damage(&mut rng, p)
                };
                let uses = rng.below(24) as usize;
                let own = frame::own(&own_mixed(&mut rng, uses, entries.max(3), now));
                out.push(Case::add(&prev, damage_frame(&mut rng, own), now));
            }
            op => {
                let devices = rng.below(5) as usize;
                let list: Vec<(u8, String)> = record_list(&mut rng, devices, entries, days, made)
                    .into_iter()
                    .map(|(d, notes)| {
                        let d = if rng.one_in(6) { rng.next() as u8 } else { d };
                        let notes = skew(&mut rng, notes, now);
                        (d, damage(&mut rng, notes))
                    })
                    .collect();
                let recs = damage_frame(&mut rng, frame::records(&list));
                if op == 1 {
                    let which = id(rng.below(entries as u64 + 2) as usize);
                    out.push(Case::entry(&recs, &which, now));
                } else {
                    out.push(Case::summary(&recs, now));
                }
            }
        }
    }
    out
}

/// Bytes as lower-case hex, as the vectors file holds them.
pub fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// [`hex`] back to bytes; `None` for anything else.
pub fn unhex(s: &str) -> Option<Vec<u8>> {
    if s.len() % 2 != 0 || !s.is_ascii() {
        return None;
    }
    (0..s.len() / 2)
        .map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).ok())
        .collect()
}
