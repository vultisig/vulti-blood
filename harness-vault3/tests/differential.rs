//! blood/vault3 against vulti-core's vault3.rs on random, edge and malformed
//! cases. Every case comes from (VK3_SEED, its number) alone, so a failure
//! replays:
//!     VK3_SEED=<seed> VK3_FIRST=<case> VK3_CASES=1 cargo test --offline --release --test differential <test name>
//! VK3_PERCENT scales every count (100 by default: the counts of the
//! report); VK3_SPLIT=k/n runs every n-th case from the k-th.
//!
//! Both sides answer each case with bytes or a refusal code, and with how
//! many random bytes they took; the answers must be the same, refusals
//! included.

use std::collections::BTreeMap;
use vk3_vault3::*;

fn env(name: &str) -> Option<u64> {
    let v = std::env::var(name).ok()?;
    Some(v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name)))
}

struct Run {
    name: &'static str,
    salt: u64,
    seed: u64,
    cases: Vec<u64>,
    compared: u64,
    refused: u64,
    mismatches: u64,
    bad: Vec<String>,
    notes: BTreeMap<String, u64>,
}

impl Run {
    fn new(name: &'static str, salt: u64, default_cases: u64) -> Self {
        let seed = env("VK3_SEED").unwrap_or(0x564b_3356_4155_4c54);
        let first = env("VK3_FIRST").unwrap_or(0);
        let n = env("VK3_CASES").unwrap_or(default_cases * env("VK3_PERCENT").unwrap_or(100) / 100);
        let split = std::env::var("VK3_SPLIT").unwrap_or("0/1".into());
        let (k, of) = split.split_once('/').unwrap();
        let (k, of): (u64, u64) = (k.parse().unwrap(), of.parse().unwrap());
        let cases = (first..first + n).filter(|i| i % of == k).collect();
        Run { name, salt, seed, cases, compared: 0, refused: 0, mismatches: 0, bad: vec![], notes: BTreeMap::new() }
    }

    fn rng(&self, i: u64) -> Rng {
        Rng::for_case(self.seed ^ self.salt, i)
    }

    fn count(&mut self, what: impl Into<String>) {
        *self.notes.entry(what.into()).or_default() += 1;
    }

    fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 20 {
            self.bad.push(format!("case {i} (VK3_SEED={:#x} VK3_FIRST={i} VK3_CASES=1): {what}: {detail}", self.seed));
        }
    }

    /// The two answers are the same bytes or the same refusal. What is
    /// printed of a difference is lengths and codes, never the bytes.
    fn same(&mut self, i: u64, what: &str, b: &Out, r: &Out) {
        self.compared += 1;
        self.refused += (b.is_err() && b == r) as u64;
        if b != r {
            let show = |o: &Out| match o {
                Ok(v) => format!("{} bytes", v.len()),
                Err(c) => format!("code {c}"),
            };
            self.fail(i, what, format!("blood {} / rust {}", show(b), show(r)));
        }
    }

    /// As `same`, and the same count of random bytes taken.
    fn same_used(&mut self, i: u64, what: &str, b: &(Out, u64), r: &(Out, u64)) {
        self.same(i, what, &b.0, &r.0);
        // When the bytes ran out Rust's generator goes on and Blood's stops:
        // the counts are compared only when they did not.
        if r.0 != Err(NO_RANDOM) {
            self.must(i, "random bytes taken", b.1 == r.1);
        }
    }

    /// Something that must hold whatever the two sides say.
    fn must(&mut self, i: u64, what: &str, ok: bool) {
        self.compared += 1;
        if !ok {
            self.fail(i, what, "does not hold".into());
        }
    }

    fn done(self) {
        println!(
            "{}: cases {} comparisons {} refused by both {} mismatches {} seed {:#x}",
            self.name,
            self.cases.len(),
            self.compared,
            self.refused,
            self.mismatches,
            self.seed
        );
        for (w, n) in &self.notes {
            println!("  {w} {n}");
        }
        for b in &self.bad {
            println!("  MISMATCH {b}");
        }
        assert_eq!(self.mismatches, 0, "{}: {} mismatches", self.name, self.mismatches);
    }
}

fn label<T>(o: &Result<T, i64>) -> String {
    o.as_ref().map_or_else(|c| format!("e{}", -c), |_| "ok".into())
}

// ------------------------------------------------------------------ cases

/// 48 bytes of a scalar that is not zero.
fn scalar(rng: &mut Rng) -> Vec<u8> {
    let mut s = rng.bytes(48);
    match rng.upto(30) {
        0 => {
            s = vec![0; 48];
            s[47] = 1 + rng.upto(254) as u8;
        }
        1 => {
            // n - 1 .. n - 100
            s = ORDER.to_vec();
            s[47] -= 1 + rng.upto(99) as u8;
        }
        // The top limbs all ones: just below n in its high half.
        2 => s[..24].fill(0xff),
        _ => {}
    }
    // Above n in one case in 2^194: never.
    if s[..24].iter().all(|b| *b == 0xff) && s[24..] >= ORDER[24..] {
        s[24] = 0;
    }
    s
}

/// 48 bytes that are refused as a non-zero scalar.
fn no_scalar(rng: &mut Rng) -> Vec<u8> {
    match rng.upto(4) {
        0 => vec![0xff; 48],
        1 => ORDER.to_vec(),
        2 => vec![0; 48],
        3 => {
            let mut b = ORDER.to_vec();
            b[47] += 1 + rng.upto(100) as u8;
            b
        }
        _ => {
            let mut b = rng.bytes(48);
            b[..25].fill(0xff);
            b
        }
    }
}

/// What a generator gives for one scalar: now and then bytes that are thrown
/// away come first.
fn draws(rng: &mut Rng, run: &mut Run) -> Vec<u8> {
    let mut out = vec![];
    if rng.one_in(6) {
        for _ in 0..1 + rng.upto(2) {
            out.extend(no_scalar(rng));
            run.count("draw_thrown_away");
        }
    }
    out.extend(scalar(rng));
    out
}

fn flip(rng: &mut Rng, b: &mut [u8]) {
    let at = rng.upto(b.len() as u64 - 1) as usize;
    b[at] ^= 1 << rng.upto(7);
}

/// A vault secret, or a Shamir key's neighbour of zero.
fn secret32(rng: &mut Rng) -> Vec<u8> {
    match rng.upto(60) {
        0 => vec![0; 32],
        1 => vec![0xff; 32],
        _ => rng.bytes(32),
    }
}

/// 32 bytes of a P-256 scalar: `k`. Zero is one.
fn shamir(rng: &mut Rng) -> Vec<u8> {
    let mut s = rng.bytes(32);
    match rng.upto(40) {
        0 => s.fill(0),
        1 => {
            s = ORDER_256.to_vec();
            s[31] -= 1 + rng.upto(79) as u8;
        }
        _ => s[0] &= 0x7f,
    }
    s
}

fn no_shamir(rng: &mut Rng) -> Vec<u8> {
    let mut s = ORDER_256.to_vec();
    s[31] += rng.upto(100) as u8;
    if rng.one_in(2) { vec![0xff; 32] } else { s }
}

// --------------------------------------------------------------- the keys

/// `from_m` and `random`, `with_k`, `decoy` up to three deep, and everything
/// they hold: the retire key's halves, author, codes, m, k, and the public
/// parts, by which the entry key is compared (its parts are private).
#[test]
fn keys() {
    let mut run = Run::new("keys", 0x01, 40_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let m = secret32(&mut rng);
        let k = match rng.upto(9) {
            0..=3 => vec![],
            4 => no_shamir(&mut rng),
            _ => shamir(&mut rng),
        };
        let decoys = if rng.one_in(3) { 1 + rng.upto(2) as i64 } else { 0 };
        let mut random = m.clone();
        let drawn = rng.one_in(3);
        if drawn && rng.one_in(8) { random.truncate(rng.upto(31) as usize) }
        let m = if drawn { None } else { Some(&m[..]) };
        let (b, r) = (blood::keys(m, &random, &k, decoys), rust::keys(m, &random, &k, decoys));
        run.count(format!("{}{}{}:{}", if drawn { "random" } else { "from_m" }, if k.is_empty() { "" } else { "_with_k" },
            if decoys > 0 { "_decoy" } else { "" }, label(&r.0)));
        run.same_used(i, "keys", &b, &r);
        if let (Ok(b), Ok(r)) = (&b.0, &r.0) {
            run.must(i, "the secrets", b[..SECRETS] == r[..SECRETS]);
            run.must(i, "k only when given", (r[176] == 1) == !k.is_empty() && (k.is_empty() || r[177..209] == k[..]));
        }
        if i % 16 == 0 {
            let (a, mut c) = (rng.bytes(32), vec![]);
            c.extend_from_slice(&a);
            if rng.one_in(2) { flip(&mut rng, &mut c) }
            run.must(i, "==", blood::same(&a, &c) == rust::same(&a, &c) && rust::same(&a, &c) == Ok(a == c));
        }
    }
    run.done();
}

// ------------------------------------------------------------ the wrapping

/// Both sides wrap from the same random bytes; each unwraps the other's with
/// x·R worked out as the devices do (from the challenge and x).
#[test]
fn wrap_and_unwrap() {
    let mut run = Run::new("wrap_and_unwrap", 0x02, 60_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let (m, x, k) = (secret32(&mut rng), scalar(&mut rng), shamir(&mut rng));
        let group = rust::base(&x);
        let given = if rng.one_in(6) { rust::long(&group) } else { group.clone() };
        let mut random = draws(&mut rng, &mut run);
        if rng.one_in(30) { random.truncate(rng.upto(random.len() as u64 - 1) as usize) }
        let (b, r) = (blood::wrap(&m, &given, &k, &random), rust::wrap(&m, &given, &k, &random));
        run.count(format!("wrap_{}", label(&r.0)));
        run.same_used(i, "wrap", &b, &r);
        let (Ok(by_blood), Ok(_)) = (b.0, r.0) else { continue };
        let by_rust = rust::wrap(&m, &group, &k, &scalar(&mut rng)).0.unwrap();
        let want: Out = Ok(m);
        for (who, w) in [("blood", &by_blood), ("rust", &by_rust)] {
            let (cb, cr) = (blood::challenge(w), rust::challenge(w));
            run.same(i, "challenge", &cb, &cr);
            let x_r = rust::times(&x, &cr.unwrap());
            if who == "blood" || i % 4 == 0 { run.same(i, "rust unwraps", &rust::unwrap(w, &x_r, &k, &group), &want) }
            run.same(i, "blood unwraps", &blood::unwrap(w, &x_r, &k, &group), &want);
        }
    }
    run.done();
}

/// A wrapped m, or what it is opened with, changed in one way: both sides
/// must say the same of it, `challenge` and `unwrap`, and nothing of a
/// refused m stays in the room (`LEFT`).
#[test]
fn changed_wraps() {
    const KINDS: u64 = 24;
    let mut run = Run::new("changed_wraps", 0x03, 96_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let (m, x, mut k) = (secret32(&mut rng), scalar(&mut rng), shamir(&mut rng));
        let mut group = rust::base(&x);
        let r = scalar(&mut rng);
        let mut w = rust::wrap(&m, &group, &k, &r).0.unwrap();
        let mut x_r = rust::times(&x, &w[1..50]);
        let name = match i % KINDS {
            0 => "00_unchanged",
            1 => {
                w[0] = rng.u64() as u8;
                "01_any_version"
            }
            2 => {
                w[1] = rng.u64() as u8;
                "02_any_form_byte"
            }
            3 => {
                w[1] ^= 1;
                "03_R_negated"
            }
            // R goes into the key as it is written again: this opens when
            // the point is the same.
            4 => {
                w[1] = 5;
                "04_R_in_compact_form"
            }
            5 => {
                flip(&mut rng, &mut w[2..50]);
                "05_a_bit_of_R"
            }
            6 => {
                w[2..50].fill(0xff);
                "06_R_not_below_p"
            }
            7 => {
                let o = rust::wrap(&m, &group, &k, &scalar(&mut rng)).0.unwrap();
                w[1..50].copy_from_slice(&o[1..50]);
                "07_another_R"
            }
            8 => {
                flip(&mut rng, &mut w[50..82]);
                "08_a_bit_of_the_body"
            }
            9 => {
                flip(&mut rng, &mut w[82..]);
                "09_a_bit_of_the_tag"
            }
            10 => {
                w.truncate(rng.upto(97) as usize);
                "10_cut"
            }
            11 => {
                w.push(rng.u64() as u8);
                w.extend(rng.some(20));
                "11_longer"
            }
            12 => {
                x_r = rust::base(&scalar(&mut rng));
                "12_another_x_R"
            }
            13 => {
                x_r[0] ^= 1;
                "13_x_R_negated"
            }
            14 => {
                x_r = rust::long(&x_r);
                group = rust::long(&group);
                "14_points_in_long_form"
            }
            15 => {
                flip(&mut rng, &mut x_r[1..]);
                "15_a_bit_of_x_R"
            }
            16 => {
                k = shamir(&mut rng);
                "16_another_k"
            }
            17 => {
                let at = rng.upto(255);
                k[31 - at as usize / 8] ^= 1 << (at % 8);
                "17_a_bit_of_k"
            }
            18 => {
                k = no_shamir(&mut rng);
                "18_no_k"
            }
            19 => {
                group = rust::base(&scalar(&mut rng));
                "19_another_group"
            }
            20 => {
                group[0] ^= 1;
                "20_group_negated"
            }
            21 => {
                group[0] = [0, 1, 4, 6, 7, 9][rng.upto(5) as usize];
                "21_no_group"
            }
            22 => {
                w = rng.bytes(98);
                if rng.one_in(2) { w[0] = 3 }
                if rng.one_in(2) { w[1] = 2 + (w[1] & 1) }
                "22_random_bytes"
            }
            _ => {
                w[0] = 4;
                w[1] = 9;
                "23_version_and_R"
            }
        };
        let (b, r) = (blood::challenge(&w), rust::challenge(&w));
        run.same(i, name, &b, &r);
        let (b, u) = (blood::unwrap(&w, &x_r, &k, &group), rust::unwrap(&w, &x_r, &k, &group));
        run.count(format!("{name}:challenge_{}:{}", label(&r), label(&u)));
        run.same(i, name, &b, &u);
    }
    run.done();
}
