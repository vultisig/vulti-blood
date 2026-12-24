//! Deterministic inputs for the usage seam (seam/usage.h): the same bytes
//! on every run and every machine, so the vectors file is stable and the
//! Blood port can be checked against it without this crate.
//!
//! Days and times stay small enough that `day + KEEP_DAYS` cannot overflow
//! a u32: the reference adds them unchecked.

use crate::usage::Usage;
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
        let last = (last_day * DAY + rng.below(DAY)).min(now);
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

/// `[[device, notes object], ...]`, devices 1, 2, ...
pub fn records(rng: &mut Rng, devices: usize, entries: usize, days: usize, now: u64) -> String {
    let v: Vec<Value> = (0..devices)
        .map(|d| json!([d + 1, notes_value(rng, entries, days, now)]))
        .collect();
    Value::Array(v).to_string()
}

/// `n` uses of the first `pool` entries, all within the last three days.
pub fn own_recent(rng: &mut Rng, n: usize, pool: usize, now: u64) -> String {
    let v: Vec<Value> = (0..n)
        .map(|_| json!([id(rng.below(pool as u64) as usize), now - rng.below(3 * DAY)]))
        .collect();
    Value::Array(v).to_string()
}

/// `n` uses of every kind the reference tells apart: recent, a repeat
/// inside the hour, exactly an hour on, a clock a little ahead, the
/// future, older than kept, an empty id, an entry not in the record.
pub fn own_mixed(rng: &mut Rng, n: usize, pool: usize, now: u64) -> String {
    let mut v: Vec<Value> = Vec::new();
    let mut prev: Option<(String, u64)> = None;
    for _ in 0..n {
        let e = id(rng.below(pool.max(1) as u64) as usize);
        let t = now - rng.below(3 * DAY);
        let (e, t) = match rng.below(12) {
            0 => match &prev {
                Some((pe, pt)) => (pe.clone(), pt + rng.below(3_600)),
                None => (e, t),
            },
            1 => match &prev {
                Some((pe, pt)) => (pe.clone(), pt + 3_600),
                None => (e, t),
            },
            2 => (e, now + rng.below(3_601)),
            3 => (e, now + 3_601 + rng.below(DAY)),
            4 => (e, now - 730 * DAY - rng.below(30 * DAY)),
            5 => (e, now - 729 * DAY + rng.below(DAY)),
            6 => (String::new(), t),
            7 => (id(pool + 1 + rng.below(5) as usize), t),
            _ => (e, t),
        };
        prev = Some((e.clone(), t));
        v.push(json!([e, t]));
    }
    Value::Array(v).to_string()
}

/// One case of the vectors file: the operation and its arguments, all of
/// them the text handed to the seam (so malformed JSON can be a case).
#[derive(Clone, Debug)]
pub struct Case {
    pub op: &'static str,
    pub args: Value,
}

impl Case {
    pub fn add(prev: &str, own: &str, now: u64) -> Case {
        Case {
            op: "add",
            args: json!({"prev": prev, "own": own, "now": now}),
        }
    }

    pub fn entry(records: &str, id: &str, now: u64) -> Case {
        Case {
            op: "entry",
            args: json!({"records": records, "id": id, "now": now}),
        }
    }

    pub fn summary(records: &str, now: u64) -> Case {
        Case {
            op: "summary",
            args: json!({"records": records, "now": now}),
        }
    }
}

/// Runs an operation named as in the vectors file. `Err` for a case that
/// is not one (a damaged file).
pub fn run(u: &dyn Usage, op: &str, args: &Value) -> Result<Option<String>, String> {
    let s = |k: &str| {
        args.get(k)
            .and_then(Value::as_str)
            .ok_or_else(|| format!("no text \"{k}\""))
    };
    let now = args
        .get("now")
        .and_then(Value::as_u64)
        .ok_or("no \"now\"")?;
    match op {
        "add" => Ok(u.add(s("prev")?, s("own")?, now)),
        "entry" => Ok(u.entry(s("records")?, s("id")?, now)),
        "summary" => Ok(u.summary(s("records")?, now)),
        _ => Err(format!("unknown op \"{op}\"")),
    }
}

/// The vectors: about 300 cases, the same every run.
pub fn cases() -> Vec<Case> {
    let mut rng = Rng::new(0x5655_4C54_4942_4C44); // "VULTIBLD"
    let mut out = Vec::new();
    let today = NOW / DAY;

    // ---- add: by hand ----
    let small = notes(&mut rng, 3, 4, NOW);
    let e0 = id(0);
    let recent = format!("[[\"{e0}\",{}]]", NOW - 60);
    // Nothing before, nothing new.
    out.push(Case::add("", "[]", NOW));
    // A first use starts the record.
    out.push(Case::add("", &recent, NOW));
    out.push(Case::add(&small, "[]", NOW));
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
    ] {
        out.push(Case::add(prev, &recent, NOW));
    }
    for own in [
        "{",
        "null",
        "{}",
        "[1]",
        "[[]]",
        "[[\"a\"]]",
        "[[1,2]]",
        "[[\"a\",\"b\"]]",
        "[[\"a\",-5]]",
        "[[\"a\",1.5]]",
        "",
    ] {
        out.push(Case::add(&small, own, NOW));
    }
    // An extra member after the pair is ignored.
    out.push(Case::add("", &format!("[[\"a\",{},\"x\"]]", NOW - 5), NOW));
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
    out.push(Case::add(&loose, &format!("[[\"b\",{}],[\"c\",{}]]", NOW - 30, NOW - 20), NOW));
    out.push(Case::add(&loose, "[]", NOW));
    // The hour: inside it, on it, past it; the same use twice; out of order.
    let base = NOW - 10_000;
    for (a, b) in [(0, 3_599), (0, 3_600), (0, 3_601), (0, 0), (3_600, 0), (7_200, 3_600)] {
        out.push(Case::add(
            "",
            &format!("[[\"k\",{}],[\"k\",{}]]", base + a, base + b),
            NOW,
        ));
    }
    let after = format!("{{\"v\":1,\"since\":{},\"u\":{{\"k\":[{base},{},1]}}}}", today - 5, base / DAY);
    for t in [base - 1, base, base + 3_599, base + 3_600] {
        out.push(Case::add(&after, &format!("[[\"k\",{t}]]"), NOW));
    }
    // The clock: a little ahead is counted, more is not.
    for t in [NOW, NOW + 3_599, NOW + 3_600, NOW + 3_601, NOW + DAY] {
        out.push(Case::add("", &format!("[[\"k\",{t}]]"), NOW));
    }
    // Two years: the last day kept, the first dropped.
    for back in [729, 730, 731] {
        out.push(Case::add("", &format!("[[\"k\",{}]]", NOW - back * DAY), NOW));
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
    out.push(Case::add(&old, "[]", NOW));
    // Empty ids, and ids that need escaping.
    out.push(Case::add("", &format!("[[\"\",{}]]", NOW - 1), NOW));
    out.push(Case::add("", &format!("[[\"\",{}],[\"a\",{}]]", NOW - 1, NOW - 2), NOW));
    let odd_ids = json!([
        ["quote\"back\\slash", NOW - 50],
        ["tab\tline\n", NOW - 40],
        ["caf\u{e9} \u{1f511} \u{65e5}\u{672c}", NOW - 30],
        ["\u{1}\u{7f}", NOW - 20],
        ["Z", NOW - 10],
        ["a", NOW - 9],
        ["A", NOW - 8],
    ])
    .to_string();
    out.push(Case::add("", &odd_ids, NOW));
    // The cap: a record over 20,000 cells loses its oldest days.
    let over = notes(&mut rng, 2_100, 10, NOW);
    out.push(Case::add(&over, &own_recent(&mut rng, 5, 2_100, NOW), NOW));
    let full = notes(&mut rng, 2_000, 10, NOW);
    out.push(Case::add(&full, &own_recent(&mut rng, 40, 2_400, NOW), NOW));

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
        out.push(Case::add(&prev, &own, now));
    }

    // ---- entry and summary: by hand ----
    let three = records(&mut rng, 3, 6, 8, NOW);
    out.push(Case::entry("[]", &e0, NOW));
    out.push(Case::summary("[]", NOW));
    out.push(Case::entry(&three, &id(99), NOW));
    out.push(Case::entry(&three, "", NOW));
    for recs in [
        "{",
        "null",
        "{}",
        "[1]",
        "[[]]",
        "[[1]]",
        "[[256,{\"v\":1,\"since\":20000,\"u\":{}}]]",
        "[[-1,{\"v\":1,\"since\":20000,\"u\":{}}]]",
        "[[\"1\",{\"v\":1,\"since\":20000,\"u\":{}}]]",
        "",
    ] {
        out.push(Case::entry(recs, &e0, NOW));
        out.push(Case::summary(recs, NOW));
    }
    // A record that does not parse is skipped; the others still count.
    // Device 0 and 255; the same device twice; a use only in the future
    // or only past two years.
    let mixed = format!(
        "[[0,{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{d1},2,{d2},3]}}}}],\
         [7,{{\"v\":2,\"since\":1,\"u\":{{\"k\":[9,9,9]}}}}],\
         [7,\"text\"],\
         [255,{{\"v\":1,\"since\":{s2},\"u\":{{\"k\":[{l2},{d3},5,{d4},1,{d5},7,{d6},9],\"j\":[{l},{d2},1]}}}}],\
         [255,{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{d2},2]}}}}],\
         [3,{{\"v\":1,\"since\":{s},\"u\":{{\"k\":[{l},{d2},5]}}}}]]",
        s = today - 100,
        s2 = today - 900,
        l = NOW - 3 * DAY,
        l2 = NOW - 60,
        d1 = today - 91,
        d2 = today - 90,
        d3 = today - 731,
        d4 = today - 730,
        d5 = today + 1,
        d6 = today + 2,
    );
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
    let months = format!(
        "[[1,{{\"v\":1,\"since\":{},\"u\":{{\"k\":[{},{}]}}}}]]",
        u[0],
        u[u.len() - 1] * DAY,
        cells.join(",")
    );
    for now in BOUNDARY_NOWS {
        out.push(Case::entry(&months, "k", now));
        out.push(Case::summary(&months, now));
    }
    // Ids that need escaping come back as keys.
    let odd = format!(
        "[[2,{{\"v\":1,\"since\":{s},\"u\":{{\"quote\\\"back\\\\slash\":[{l},{d},1],\"caf\u{e9} \u{1f511}\":[{l},{d},2],\"\\u0001\":[{l},{d},3],\"\":[{l},{d},4]}}}}]]",
        s = today - 10,
        l = NOW - 100,
        d = today,
    );
    out.push(Case::summary(&odd, NOW));
    out.push(Case::entry(&odd, "caf\u{e9} \u{1f511}", NOW));
    out.push(Case::entry(&odd, "quote\"back\\slash", NOW));
    out.push(Case::entry(&odd, "", NOW));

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
    out
}

/// What a number in an input is swapped for by [`random_cases`]: the
/// forms two JSON readers most easily disagree on.
const ODD_NUMBERS: [&str; 16] = [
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

/// `n` random cases from `seed`, for comparing two implementations of
/// the seam beyond the vectors file: every operation, sizes from empty to
/// a few hundred cells, and about a third of the inputs damaged. The same
/// cases for the same seed and `n`.
///
/// Unlike [`cases`], these may carry numbers past what the reference's
/// unchecked arithmetic takes (a day near `u32::MAX`): a caller must be
/// ready for the reference to panic on one.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut rng = Rng::new(seed ^ 0xD1FF_E2E4_71A1_0000);
    let mut out = Vec::with_capacity(n);
    for _ in 0..n {
        let now = match rng.below(8) {
            0 => BOUNDARY_NOWS[rng.below(BOUNDARY_NOWS.len() as u64) as usize],
            1 => NOW - rng.below(400 * DAY),
            _ => NOW + rng.below(90 * DAY),
        };
        let entries = rng.below(20) as usize;
        let days = rng.below(16) as usize;
        match rng.below(3) {
            0 => {
                let prev = if rng.one_in(4) {
                    String::new()
                } else {
                    // Made for an earlier day, so some of it has aged.
                    let made = now - rng.below(300 * DAY);
                    let p = notes(&mut rng, entries, days, made);
                    damage(&mut rng, p)
                };
                let uses = rng.below(24) as usize;
                let own = own_mixed(&mut rng, uses, entries.max(3), now);
                out.push(Case::add(&prev, &damage(&mut rng, own), now));
            }
            op => {
                let devices = rng.below(5) as usize;
                let made = now - rng.below(300 * DAY);
                let recs = records(&mut rng, devices, entries, days, made);
                let recs = damage(&mut rng, recs);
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
