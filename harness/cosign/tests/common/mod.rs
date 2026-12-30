//! What the three test files share: seeds, counting, comparing.
//!
//! Every case comes from (VCO_SEED, its number) alone, so a failure replays:
//!     VCO_SEED=<seed> VCO_FIRST=<case> VCO_CASES=1 cargo test --offline --release --test <file> <test>
//! VCO_PERCENT scales every count (100: the counts of the reports).
#![allow(dead_code)]

use vco_cosign::*;

pub fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

pub struct Run {
    name: String,
    seed: u64,
    salt: u64,
    pub first: u64,
    pub cases: u64,
    compared: u64,
    mismatches: u64,
    refused: u64,
    bad: Vec<String>,
    notes: Vec<(String, u64)>,
}

impl Run {
    pub fn new(name: &str, cases: u64) -> Self {
        // The salt is the name's, so that no two tests have the same cases.
        let salt = name.bytes().fold(0xcbf2_9ce4_8422_2325u64, |h, b| (h ^ b as u64).wrapping_mul(0x100_0000_01b3));
        Run {
            name: name.into(), seed: env("VCO_SEED", 0x5653_482d_3235_3600), salt,
            first: env("VCO_FIRST", 0), cases: env("VCO_CASES", (cases * env("VCO_PERCENT", 100)).div_ceil(100)),
            compared: 0, mismatches: 0, refused: 0, bad: vec![], notes: vec![],
        }
    }
    pub fn rng(&self, i: u64) -> Rng { Rng::for_case(self.seed ^ self.salt, i) }
    pub fn all(&self) -> std::ops::Range<u64> { self.first..self.first + self.cases }

    pub fn count(&mut self, what: &str) { self.add(what, 1) }
    pub fn add(&mut self, what: &str, k: u64) {
        match self.notes.iter_mut().find(|(w, _)| w == what) {
            Some((_, n)) => *n += k,
            None => self.notes.push((what.into(), k)),
        }
    }
    pub fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 20 {
            self.bad.push(format!("case {i} (VCO_SEED={:#x} VCO_FIRST={i} VCO_CASES=1): {what}: {detail}", self.seed));
        }
    }
    /// The same bytes or the same refusal. What is printed of a difference is
    /// lengths and codes, never the bytes.
    pub fn same(&mut self, i: u64, what: &str, b: &Out, r: &Out) {
        self.compared += 1;
        self.count(what);
        if let Err(c) = r {
            self.refused += 1;
            self.count(&format!("  refused: {}", said(*c)));
        }
        if b != r {
            let show = |o: &Out| match o { Ok(v) => format!("{} bytes", v.len()), Err(c) => format!("{} ({c})", said(*c)) };
            self.fail(i, what, format!("blood {} (trap {}), rust {}", show(b), blood::last_trap(), show(r)));
        }
    }
    /// As `same`, and the same number of random bytes taken (not compared
    /// when they ran out: Rust's generator then goes on giving zeros).
    pub fn drawn(&mut self, i: u64, what: &str, b: &(Out, u64), r: &(Out, u64)) {
        self.same(i, what, &b.0, &r.0);
        if r.0 != Err(NO_RANDOM) && b.1 != r.1 {
            self.fail(i, what, format!("random bytes taken: blood {}, rust {}", b.1, r.1));
        }
    }
    pub fn code(&mut self, i: u64, what: &str, b: i64, r: i64) {
        let o = |c: i64| if c < 0 { Err(c) } else { Ok(vec![c as u8]) };
        self.same(i, what, &o(b), &o(r));
    }
    pub fn finish(mut self) {
        println!("{}: seed {:#x}, cases {}..{}", self.name, self.seed, self.first, self.first + self.cases);
        self.notes.sort();
        for (w, n) in &self.notes { println!("  {w:<44} {n}"); }
        println!("  comparisons {}, refused by both {}, mismatches {}", self.compared, self.refused, self.mismatches);
        for b in &self.bad { println!("  MISMATCH {b}"); }
        assert!(self.mismatches == 0, "{}: {} mismatches", self.name, self.mismatches);
    }
}

pub fn said(c: i64) -> &'static str {
    match c {
        TRAPPED => "TRAPPED", OTHER => "OTHER", BAD_ARG => "BAD_ARG", TOO_SMALL => "TOO_SMALL",
        _ => match -c / 1_000_000 {
            1 => "BadDeviceId", 2 => "BadThreshold", 3 => "BadPoint", 4 => "BadDealing(d)", 5 => "BadShare(d)",
            6 => "Missing(d)", 7 => "GroupKeyChanged", 8 => "EpochMismatch", 9 => "NotEnoughDevices",
            10 => "BadScalar", 11 => "JSON refused", 12 => "NoRandom", 13 => "BadPartial(d)", 14 => "Malformed", 15 => "Decrypt", 16 => "DeviceKey", _ => "?",
        },
    }
}

/// Bytes of a scalar.
pub fn len(c: i64) -> usize { if c == 384 { 48 } else { 32 } }

/// A scalar as bytes: mostly random and in range, often an edge of the order
/// (0, 1, n - 1, n - k, n, all ones).
pub fn number(rng: &mut Rng, c: i64) -> Vec<u8> {
    let n = len(c);
    let low = if c == 25519 { 0 } else { n - 1 };
    match rng.upto(23) {
        0 => vec![0; n],
        1 => { let mut v = vec![0; n]; v[low] = 1 + rng.upto(254) as u8; v }
        2 => rust::order_minus(c, 0),
        3 => rust::order_minus(c, 1 + rng.upto(200) as u8),
        4 => vec![0xff; n],
        _ => in_range(rng, c),
    }
}

/// A scalar in range and not zero.
pub fn in_range(rng: &mut Rng, c: i64) -> Vec<u8> {
    let mut v = rng.bytes(len(c));
    if c == 25519 { v[31] &= 0x0f } else { v[0] &= 0x7f }
    v[len(c) / 2] |= 1;
    v
}

/// Random bytes for up to `draws` scalars; one time in `odds` one of them is a
/// number at the edge: refused (n and more, and all ones), or zero.
pub fn stream(rng: &mut Rng, c: i64, draws: usize, odds: u64) -> Vec<u8> {
    let one = if c == 25519 { 64 } else { len(c) };
    // Two draws more, for those thrown away.
    let mut v = rng.bytes(one * (draws + 2));
    if rng.upto(odds - 1) == 0 {
        let at = one * rng.upto(draws as u64 - 1) as usize;
        let e = match rng.upto(3) {
            0 => vec![0u8; one],
            1 => vec![0xff; one],
            2 => rust::order_minus(c, 0),
            _ => rust::order_minus(c, 1),
        };
        v[at..at + one].fill(0);
        v[at..at + e.len()].copy_from_slice(&e);
    }
    v
}

/// `n` different ids that are not 0, in no order; low ones mostly.
pub fn ids(rng: &mut Rng, n: usize) -> Vec<u8> {
    let top = if rng.upto(3) == 0 { 255 } else { (n as u64 + 4).min(255) };
    let mut v: Vec<u8> = vec![];
    while v.len() < n {
        let x = 1 + rng.upto(top - 1) as u8;
        if !v.contains(&x) { v.push(x) }
    }
    v
}

/// The text with one thing wrong or merely odd: a byte changed, taken out,
/// put in or doubled, a digit or the case of a letter changed, cut short, a
/// known word put in, white space, a member taken out or repeated.
pub fn mutate(rng: &mut Rng, text: &[u8]) -> Vec<u8> {
    let mut v = text.to_vec();
    if v.is_empty() { return b" ".to_vec() }
    let at = rng.upto(v.len() as u64 - 1) as usize;
    match rng.upto(17) {
        0 => v[at] = rng.u64() as u8,
        1 => { v.remove(at); }
        2 => { let c = *rng.pick(b" \n\t\",:{}[]0123456789abcdefABCDEF\\-+.eEtfnu\x00\x80\xff"); v.insert(at, c); }
        3 => { let c = v[at]; v.insert(at, c); }
        4 => v.truncate(at),
        5 => { let c = *rng.pick(b"0123456789abcdefABCDEF"); v[at] = c; }
        6 => v[at] = v[at].to_ascii_lowercase(),
        7 => v[at] ^= 0x20,
        8 => v[at] ^= 1 << rng.upto(7),
        9 => {
            let w: &[u8] = rng.pick(&[&b"null"[..], b"0", b"-0", b"1.0", b"1e0", b"01", b"256", b"4294967295", b"4294967296",
                b"[]", b"{}", b"\"\"", b"true", b"\"x\":1,", b",", b"\\u0033", b"\\ud800", b"99999999999999999999", b"-1"]);
            // In the place of a value, or anywhere.
            if rng.upto(1) == 0 {
                if let Some(p) = v[at..].iter().position(|c| *c == b':') {
                    let from = at + p + 1;
                    let to = from + v[from..].iter().position(|c| b",}]".contains(c)).unwrap_or(0);
                    v.splice(from..to, w.iter().copied());
                }
            } else {
                v.splice(at..at, w.iter().copied());
            }
        }
        10 => { let to = (at + 1 + rng.upto(80) as usize).min(v.len()); v.drain(at..to); }
        11 => { let to = (at + 1 + rng.upto(400) as usize).min(v.len()); let p = v[at..to].to_vec(); v.splice(at..at, p); }
        12 => v.extend_from_slice(rng.pick(&[&b" "[..], b"\n\n", b"x", b"{}", b"\0"])),
        // A digit of a text written as an escape: the same text.
        13 => if v[at].is_ascii_alphanumeric() { let e = format!("\\u{:04x}", v[at]); v.splice(at..at + 1, e.bytes()); },
        14 => {
            // All hex in the other case.
            for c in v.iter_mut() { if (b'A'..=b'F').contains(c) { *c |= 0x20 } }
        }
        15 | 16 => {
            // A member nobody knows, before one that is known; its text may
            // be no UTF-8, half a surrogate pair, or no text at all.
            let opens: Vec<usize> = (0..v.len()).filter(|k| v[*k] == b'{').collect();
            if opens.is_empty() { return v }
            let at = *rng.pick(&opens) + 1;
            let mut t: Vec<u8> = vec![];
            for _ in 0..rng.upto(4) {
                match rng.upto(5) {
                    0 => { let b = 1 + rng.upto(3) as usize; t.extend(rng.bytes(b)) }
                    1 => t.extend(b"\\ud800"),
                    2 => t.extend(b"\\u00e9\\n"),
                    3 => t.extend(b"\\u12g4"),
                    4 => t.extend([0xef, 0xe4, 0xb8, 0xad]),
                    _ => t.extend("caf\u{e9}".as_bytes()),
                }
            }
            let m = match rng.upto(4) {
                0 => [&b"\""[..], &t, b"\":1"].concat(),
                1 => [&b"\"zz\":[{\""[..], &t, b"\":1}]"].concat(),
                2 => [&b"\"id\":\""[..], &t, b"\""].concat(),
                _ => [&b"\"zz\":\""[..], &t, b"\""].concat(),
            };
            v.splice(at..at, [&m[..], b","].concat());
        }
        _ => { let a = rng.upto(v.len() as u64 - 1) as usize; v.swap(at, a); }
    }
    v
}
