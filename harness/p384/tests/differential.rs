//! blood/p384 against the `p384` crate on random and edge cases. Every case
//! comes from (VQ_SEED, its number) alone, so a failure replays:
//!     VQ_SEED=<seed> VQ_FIRST=<case> VQ_CASES=1 cargo test --offline --release --test differential <test name>
//! VQ_PERCENT scales every count (100 by default: the counts of the report).
//!
//! Both sides answer each case with bytes or a refusal code; the two answers
//! must be the same, refusals included.

use vq_p384::*;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

struct Run {
    name: &'static str,
    seed: u64,
    first: u64,
    cases: u64,
    compared: u64,
    mismatches: u64,
    bad: Vec<String>,
    /// How many answers were refusals (on both sides).
    refused: u64,
    notes: Vec<(&'static str, u64)>,
}

impl Run {
    fn new(name: &'static str, salt: u64, default_cases: u64) -> Self {
        let seed = env("VQ_SEED", 0x5651_2d50_3338_3400) ^ salt;
        let cases = env("VQ_CASES", default_cases * env("VQ_PERCENT", 100) / 100);
        Run { name, seed, first: env("VQ_FIRST", 0), cases, compared: 0, mismatches: 0, bad: vec![], refused: 0, notes: vec![] }
    }

    fn rng(&self, i: u64) -> Rng {
        Rng::for_case(self.seed, i)
    }

    fn count(&mut self, what: &'static str) {
        match self.notes.iter_mut().find(|(w, _)| *w == what) {
            Some((_, n)) => *n += 1,
            None => self.notes.push((what, 1)),
        }
    }

    fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 50 {
            self.bad.push(format!(
                "case {i} (VQ_SEED={:#x} VQ_FIRST={i} VQ_CASES=1): {what}: {detail}",
                self.seed ^ SALTS.iter().find(|(n, _)| *n == self.name).unwrap().1
            ));
        }
    }

    /// The two answers are the same bytes or the same refusal. What is
    /// printed of a difference is lengths and codes, never the bytes.
    fn same(&mut self, i: u64, what: &'static str, b: &Out, r: &Out) {
        self.compared += 1;
        self.count(what);
        if r.is_err() {
            self.refused += 1;
        }
        if b != r {
            let show = |o: &Out| match o {
                Ok(v) => format!("{} bytes", v.len()),
                Err(c) => format!("code {c}"),
            };
            self.fail(i, what, format!("blood {} (trap {}), rust {}", show(b), blood::last_trap(), show(r)));
        }
    }

    fn same_code(&mut self, i: u64, what: &'static str, b: i64, r: i64) {
        self.compared += 1;
        self.count(what);
        if r < 0 {
            self.refused += 1;
        }
        if b != r {
            self.fail(i, what, format!("blood {b} (trap {}), rust {r}", blood::last_trap()));
        }
    }

    fn finish(self) {
        println!("{}: seed {:#x}, cases {}..{}", self.name, self.seed, self.first, self.first + self.cases);
        for (w, n) in &self.notes {
            println!("  {w:<34} {n}");
        }
        println!("  comparisons {}, refused by both {}, mismatches {}", self.compared, self.refused, self.mismatches);
        for b in &self.bad {
            println!("  MISMATCH {b}");
        }
        assert!(self.mismatches == 0, "{}: {} mismatches", self.name, self.mismatches);
    }
}

const SALTS: [(&str, u64); 10] = [
    ("field", 0x01), ("scalar", 0x02), ("points", 0x03), ("mul", 0x04), ("ecdh", 0x05), ("sign", 0x06),
    ("verify", 0x07), ("random scalar", 0x08), ("scalar-type", 0x09), ("point-eq", 0x0a),
];

fn run(name: &'static str, default_cases: u64) -> Run {
    Run::new(name, SALTS.iter().find(|(n, _)| *n == name).unwrap().1, default_cases)
}

/// A 48-byte number: mostly random, often an edge of the modulus `m`
/// (0, 1, 2, m-2, m-1, m, m+1, 2^384-1: the last three are not below m and
/// must be refused), a small number or a power of two.
fn number(rng: &mut Rng, m: &[u8; 48]) -> [u8; 48] {
    let mut x = [0u8; 48];
    match rng.upto(15) {
        0 => match rng.upto(9) {
            0 => {}
            1 => x[47] = 1,
            2 => x[47] = 2,
            3 => x = be_add(m, -2),
            4 => x = be_add(m, -1),
            5 => x = *m,
            6 => x = be_add(m, 1),
            7 => x = [0xff; 48],
            8 => x = be_add(m, rng.upto(1 << 40) as i64),
            _ => x = be_add(m, -(rng.upto(1 << 40) as i64)),
        },
        1 => x[40..].copy_from_slice(&rng.u64().to_be_bytes()),
        2 => {
            let bit = rng.upto(383) as usize;
            x[47 - bit / 8] = 1 << (bit % 8);
        }
        3 => {
            // Limbs of all ones or all zeros: carries across every limb.
            for c in x.chunks_mut(8) {
                c.fill(if rng.upto(1) == 0 { 0 } else { 0xff });
            }
        }
        _ => rng.fill(&mut x),
    }
    x
}

fn arith(name: &'static str, m: [u8; 48], ops: &[(i64, &'static str)],
         b: fn(i64, &[u8], &[u8]) -> Out, r: fn(i64, &[u8], &[u8]) -> Out) {
    let mut t = run(name, 1_000_000);
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let x = number(&mut rng, &m);
        let y = number(&mut rng, &m);
        // Inversion and roots cost about 300 multiplications: one case in
        // ten each. Wide reduction one in ten.
        let (op, what) = match rng.upto(19) {
            0 | 1 => ops[5],
            2 | 3 => ops[6 % ops.len().min(7)],
            4 | 5 => (WIDE, "reduce up to 96 bytes"),
            7 => (ONCE, "48 bytes less the modulus once"),
            6 => (SAME, "decode, encode"),
            k => ops[(k % 5) as usize],
        };
        if op == WIDE {
            let n = match rng.upto(3) { 0 => 72, 1 => 96, _ => rng.upto(96) as usize };
            let mut w = rng.bytes(n);
            if rng.upto(7) == 0 {
                w.fill(0xff);
            }
            t.same(i, what, &b(op, &w, &[]), &r(op, &w, &[]));
        } else if op == ONCE {
            // Any 48 bytes: `number` gives many not below the modulus.
            t.same(i, what, &b(op, &x, &[]), &r(op, &x, &[]));
        } else {
            t.same(i, what, &b(op, &x, &y), &r(op, &x, &y));
        }
    }
    // Wrong lengths are refused alike.
    for n in [0usize, 1, 47, 49, 96] {
        let x = vec![1u8; n];
        t.same(u64::MAX, "wrong length", &b(ADD, &x, &[0u8; 48]), &r(ADD, &x, &[0u8; 48]));
    }
    t.finish();
}

#[test]
fn field() {
    let ops = [(ADD, "add"), (SUB, "sub"), (MUL, "mul"), (SQR, "square"), (NEG, "neg"), (INV, "invert"), (SQRT, "sqrt")];
    arith("field", rust::prime(), &ops, blood::field, rust::field);
}

#[test]
fn scalar() {
    let ops = [(ADD, "add"), (SUB, "sub"), (MUL, "mul"), (SQR, "square"), (NEG, "neg"), (INV, "invert")];
    arith("scalar", rust::order(), &ops, blood::scalar, rust::scalar);
}

/// A scalar: mostly random below 2^384 (so nearly always below n), often an
/// edge of n.
fn a_scalar(rng: &mut Rng) -> [u8; 48] {
    number(rng, &rust::order())
}

/// A valid point as 97 bytes, from the crate: a random multiple of G.
fn a_point(rng: &mut Rng) -> Vec<u8> {
    let mut k = [0u8; 48];
    rng.fill(&mut k);
    k[0] &= 0x7f;
    k[47] |= 1;
    rust::mul_base(&k, 0).unwrap()
}

/// p - y of an uncompressed point: the other point with its x.
fn negated(p: &[u8]) -> Vec<u8> {
    let y: [u8; 48] = p[49..].try_into().unwrap();
    let mut q = p.to_vec();
    q[49..].copy_from_slice(&rust::field(NEG, &y, &[]).unwrap());
    q
}

/// An encoding to decode: valid in each form, or wrong in one way.
fn an_encoding(rng: &mut Rng, t: &mut Run) -> Vec<u8> {
    let p = a_point(rng);
    let compressed = |p: &[u8]| rust::point(p, COMPRESS).unwrap();
    match rng.upto(23) {
        0 | 1 | 2 => { t.count("  valid uncompressed"); p }
        3 | 4 | 5 => { t.count("  valid compressed"); compressed(&p) }
        6 => { t.count("  compact (05)"); let mut c = compressed(&p); c[0] = 5; c }
        7 => { t.count("  identity (00)"); vec![0] }
        8 => { t.count("  random x, compressed"); let mut c = rng.bytes(49); c[0] = 2 + (c[0] & 1); c }
        9 => { t.count("  random x, compact"); let mut c = rng.bytes(49); c[0] = 5; c }
        10 => { t.count("  x not below p"); let mut c = compressed(&p); c[1..].copy_from_slice(&number(rng, &rust::prime())); c }
        11 => { t.count("  random x and y"); let mut c = rng.bytes(97); c[0] = 4; c }
        12 => {
            t.count("  one bit of x or y flipped");
            let mut c = p;
            let bit = rng.upto(767) as usize;
            c[1 + bit / 8] ^= 1 << (bit % 8);
            c
        }
        13 => { t.count("  y not below p"); let mut c = p; c[49..].copy_from_slice(&be_add(&rust::prime(), rng.upto(3) as i64)); c }
        14 => { t.count("  y plus p (not canonical)"); let mut c = p;
                // y + p only fits 384 bits for small y; else this is just a wrong y.
                let y: [u8; 48] = c[49..].try_into().unwrap();
                let mut s = [0u8; 48]; let mut carry = 0u16;
                for i in (0..48).rev() { let v = y[i] as u16 + rust::prime()[i] as u16 + carry; s[i] = v as u8; carry = v >> 8; }
                c[49..].copy_from_slice(&s); c }
        15 => { t.count("  the other y"); negated(&p) }
        16 => { t.count("  hybrid or unknown tag"); let mut c = if rng.upto(1) == 0 { p } else { compressed(&p) };
                c[0] = [1u8, 6, 7, 8, 0x80, 0xff, 0x30][rng.upto(6) as usize]; c }
        17 => { t.count("  truncated or extended"); let mut c = if rng.upto(1) == 0 { p } else { compressed(&p) };
                if rng.upto(1) == 0 { let n = rng.upto(c.len() as u64 - 1) as usize; c.truncate(n); } else { let n = 1 + rng.upto(40) as usize; c.extend(rng.bytes(n)); }
                c }
        18 => { t.count("  tag of the other length"); let mut c = if rng.upto(1) == 0 { p } else { compressed(&p) };
                c[0] = if c.len() == 97 { 2 + rng.upto(1) as u8 } else { 4 }; c }
        19 => { t.count("  identity with more bytes"); let mut c = vec![0u8; 1 + rng.upto(100) as usize]; if rng.upto(1) == 0 { c[0] = 0; c.push(0); } c }
        20 => { t.count("  empty"); vec![] }
        21 => { t.count("  x = 0 or small"); let mut c = vec![0u8; 49]; c[0] = 2 + rng.upto(1) as u8; c[48] = rng.upto(20) as u8; c }
        22 => { t.count("  random bytes, random length"); let n = rng.upto(100) as usize; rng.bytes(n) }
        _ => { t.count("  y = 0 or small"); let mut c = p; c[49..].fill(0); c[96] = rng.upto(3) as u8; c }
    }
}

#[test]
fn points() {
    let mut t = run("points", 100_000);
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let e = an_encoding(&mut rng, &mut t);
        let flags = rng.upto(3) as i64;
        t.same(i, "decode, encode", &blood::point(&e, flags), &rust::point(&e, flags));
        // Sums: of two points, of a point and itself, its negative, the
        // identity; and doubling.
        let p = a_point(&mut rng);
        let (a, b, what) = match rng.upto(7) {
            0 => (p.clone(), p.clone(), "add: P + P"),
            1 => (p.clone(), negated(&p), "add: P + (-P)"),
            2 => (p.clone(), vec![0], "add: P + identity"),
            3 => (vec![0], p.clone(), "add: identity + P"),
            4 => (vec![0], vec![0], "add: identity + identity"),
            _ => (p.clone(), a_point(&mut rng), "add: P + Q"),
        };
        let flags = rng.upto(1) as i64;
        t.same(i, what, &blood::point_add(&a, &b, flags), &rust::point_add(&a, &b, flags));
        let d = if rng.upto(15) == 0 { vec![0] } else { p };
        t.same(i, "double", &blood::point_add(&d, &[], flags | DOUBLE), &rust::point_add(&d, &[], flags | DOUBLE));
    }
    t.finish();
}

#[test]
fn mul() {
    let mut t = run("mul", 100_000);
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let k = a_scalar(&mut rng);
        let flags = rng.upto(1) as i64;
        if rng.upto(2) == 0 {
            t.same(i, "k × G", &blood::mul_base(&k, flags), &rust::mul_base(&k, flags));
        } else {
            let p = match rng.upto(31) {
                0 => vec![0],
                1 => rust::mul_base(&[&[0u8; 47][..], &[1]].concat(), 0).unwrap(),
                2 => an_encoding(&mut rng, &mut t),
                _ => { let p = a_point(&mut rng); if rng.upto(1) == 0 { p } else { rust::point(&p, COMPRESS).unwrap() } }
            };
            t.same(i, "k × P", &blood::mul(&k, &p, flags), &rust::mul(&k, &p, flags));
        }
    }
    t.finish();
}

#[test]
fn ecdh() {
    let mut t = run("ecdh", 100_000);
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let k = a_scalar(&mut rng);
        let peer = match rng.upto(15) {
            0 => an_encoding(&mut rng, &mut t),
            1 => vec![0],
            _ => { let p = a_point(&mut rng); if rng.upto(1) == 0 { p } else { rust::point(&p, COMPRESS).unwrap() } }
        };
        let (b, r) = (blood::ecdh(&k, &peer), rust::ecdh(&k, &peer));
        t.same(i, "ecdh", &b, &r);
        // Both ways round: the other side's secret with this side's public.
        if let (Ok(z), true) = (&r, rng.upto(3) == 0) {
            let k2 = a_scalar(&mut rng);
            if let (Ok(pub1), Ok(pub2)) = (rust::mul_base(&k, 0), rust::mul_base(&k2, COMPRESS)) {
                if pub2.len() == 49 && pub1.len() == 97 && peer.len() > 1 {
                    let _ = z;
                    let ab = blood::ecdh(&k, &pub2);
                    let ba = blood::ecdh(&k2, &pub1);
                    t.compared += 1;
                    t.count("ecdh agrees both ways (blood only)");
                    if ab.is_err() || ab != ba {
                        t.fail(i, "ecdh both ways", "the two sides differ".into());
                    }
                }
            }
        }
    }
    t.finish();
}

fn a_message(rng: &mut Rng) -> Vec<u8> {
    let n = match rng.upto(9) {
        0 => [0u64, 1, 111, 112, 127, 128, 129, 239, 240, 256][rng.upto(9) as usize],
        1 => rng.upto(2000),
        _ => rng.upto(200),
    };
    rng.bytes(n as usize)
}

/// A digest for the prehash modes: mostly 48 bytes, sometimes another
/// length (shorter is padded, longer cut, by both).
fn a_prehash(rng: &mut Rng) -> Vec<u8> {
    let n = match rng.upto(7) { 0 => 1 + rng.upto(95), 1 => [20u64, 32, 64, 96][rng.upto(3) as usize], _ => 48 };
    let mut h = rng.bytes(n as usize);
    match rng.upto(15) {
        0 => h.fill(0),
        1 => h.fill(0xff),
        2 if n == 48 => h.copy_from_slice(&be_add(&rust::order(), rng.upto(2) as i64 - 1)),
        _ => {}
    }
    h
}

#[test]
fn sign() {
    let mut t = run("sign", 50_000);
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let d = a_scalar(&mut rng);
        let mode = rng.upto(3) as i64;
        let msg = if mode >= 2 { a_prehash(&mut rng) } else { a_message(&mut rng) };
        let what = ["sign message, r ‖ s", "sign message, DER", "sign digest, r ‖ s", "sign digest, DER"][mode as usize];
        let (b, r) = (blood::sign(mode, &d, &msg), rust::sign(mode, &d, &msg));
        t.same(i, what, &b, &r);
        // And what Blood signed, the crate verifies under the crate's key.
        if let Ok(sig) = &b {
            let key = rust::mul_base(&d, 0).unwrap();
            t.compared += 1;
            t.count("rust verifies blood's signature");
            if rust::verify(mode, &key, &msg, sig) != VALID {
                t.fail(i, "rust verifies blood's signature", "it does not".into());
            }
        }
    }
    t.finish();
}

/// One way of spoiling a DER signature (or leaving it be).
fn mangle_der(rng: &mut Rng, t: &mut Run, der: &[u8]) -> Vec<u8> {
    let mut d = der.to_vec();
    match rng.upto(13) {
        0 => { t.count("  DER: trailing bytes"); let n = 1 + rng.upto(3) as usize; d.extend(rng.bytes(n)); }
        1 => { t.count("  DER: truncated"); let n = rng.upto(d.len() as u64 - 1) as usize; d.truncate(n); }
        2 => { t.count("  DER: one byte changed"); let at = rng.upto(d.len() as u64 - 1) as usize; d[at] ^= 1 << rng.upto(7); }
        3 => { t.count("  DER: header byte changed"); let at = [0usize, 1, 2, 3][rng.upto(3) as usize]; d[at] = rng.u64() as u8; }
        4 => { t.count("  DER: long-form length"); d.splice(1..2, [0x81, der[1]]); }
        5 => { t.count("  DER: a zero byte put before r");
               let rl = d[3] as usize; d.insert(4, 0); d[3] = (rl + 1) as u8; d[1] += 1; }
        6 => { t.count("  DER: outer length off by one"); d[1] = d[1].wrapping_add(if rng.upto(1) == 0 { 1 } else { 0xff }); }
        7 => { t.count("  DER: r length off by one"); d[3] = d[3].wrapping_add(if rng.upto(1) == 0 { 1 } else { 0xff }); }
        8 => { t.count("  DER: s swapped for r"); let rl = d[3] as usize; let r = d[2..4 + rl].to_vec(); let s = d[4 + rl..].to_vec();
               d.truncate(2); d.extend(s); d.extend(r); }
        9 => { t.count("  DER: indefinite or empty"); d = [vec![0x30, 0x80], d[2..].to_vec(), vec![0, 0]].concat(); if rng.upto(3) == 0 { d = vec![0x30, 0]; } }
        10 => { t.count("  DER: random bytes"); let n = rng.upto(120) as usize; d = rng.bytes(n); }
        11 => { t.count("  DER: empty integer"); d = vec![0x30, 2 + d.len() as u8 - 4 - d[3], 0x02, 0x00]; let rl = der[3] as usize; d.extend(&der[4 + rl..]); }
        _ => { t.count("  DER: as signed"); }
    }
    d
}

#[test]
fn verify() {
    let mut t = run("verify", 100_000);
    let n = rust::order();
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let mut d = [0u8; 48];
        rng.fill(&mut d);
        d[0] &= 0x7f;
        d[47] |= 1;
        let mode = rng.upto(3) as i64;
        let mut msg = if mode >= 2 { a_prehash(&mut rng) } else { a_message(&mut rng) };
        // The signature the crate makes, as r ‖ s.
        let mut sig = rust::sign(mode & 2, &d, &msg).unwrap();
        let mut key = rust::mul_base(&d, if rng.upto(1) == 0 { 0 } else { COMPRESS }).unwrap();
        let what: &'static str = match rng.upto(19) {
            0 | 1 | 2 | 3 => "verify: as signed",
            4 | 5 => { let bit = rng.upto(767) as usize; sig[bit / 8] ^= 1 << (bit % 8); "verify: one bit of r or s flipped" }
            6 => { if msg.is_empty() { msg.push(0) } else { let bit = rng.upto(msg.len() as u64 * 8 - 1) as usize; msg[bit / 8] ^= 1 << (bit % 8); }
                   "verify: one bit of the message flipped" }
            7 => { let bit = 8 + rng.upto((key.len() as u64 - 1) * 8 - 1) as usize; key[bit / 8] ^= 1 << (bit % 8); "verify: one bit of the key flipped" }
            8 => { let mut d2 = d; d2[5] ^= 0x10; key = rust::mul_base(&d2, 0).unwrap(); "verify: another key" }
            9 | 10 => {
                // n - s: the other signature of the same message. Valid.
                let s: [u8; 48] = sig[48..].try_into().unwrap();
                sig[48..].copy_from_slice(&rust::scalar(NEG, &s, &[]).unwrap());
                "verify: s replaced by n - s"
            }
            11 => { let at = 48 * rng.upto(1) as usize; sig[at..at + 48].fill(0); "verify: r or s zero" }
            12 => { let at = 48 * rng.upto(1) as usize; sig[at..at + 48].copy_from_slice(&be_add(&n, rng.upto(2) as i64)); "verify: r or s not below n" }
            13 => { let at = 48 * rng.upto(1) as usize; let x: [u8; 48] = sig[at..at + 48].try_into().unwrap();
                    // r + n or s + n, where it fits 384 bits: the same number mod n, written otherwise.
                    let mut s = [0u8; 48]; let mut carry = 0u16;
                    for j in (0..48).rev() { let v = x[j] as u16 + n[j] as u16 + carry; s[j] = v as u8; carry = v >> 8; }
                    sig[at..at + 48].copy_from_slice(&s); "verify: r or s plus n (wrapped)" }
            14 => { key = an_encoding(&mut rng, &mut t); "verify: key is any encoding" }
            15 => { key = vec![0]; "verify: key is the identity" }
            16 => { let at = 48 * rng.upto(1) as usize; sig[at..at + 48].copy_from_slice(&number(&mut rng, &n)); "verify: r or s an edge number" }
            17 => { let n2 = rng.upto(130) as usize; sig = rng.bytes(n2); "verify: signature of random length" }
            18 => { sig.swap(0, 48); let (a, b) = sig.split_at_mut(48); a.swap_with_slice(b); "verify: r and s swapped" }
            _ => { msg = a_message(&mut rng); "verify: another message" }
        };
        if mode & 1 == 1 {
            // To DER (if it still is a signature), then perhaps spoiled.
            let (bd, rd) = (blood::sig_to_der(&sig), rust::sig_to_der(&sig));
            t.same(i, "r ‖ s to DER", &bd, &rd);
            let der = match rd { Ok(der) => mangle_der(&mut rng, &mut t, &der), Err(_) => sig.clone() };
            t.same(i, "DER to r ‖ s", &blood::sig_from_der(&der), &rust::sig_from_der(&der));
            sig = der;
        }
        let verdict = rust::verify(mode, &key, &msg, &sig);
        t.count(match verdict { VALID => "= valid", INVALID => "= not valid", BAD_POINT => "= key refused", _ => "= signature refused" });
        t.same_code(i, what, blood::verify(mode, &key, &msg, &sig), verdict);
    }
    t.finish();
}

/// `Scalar::random` and `NonZeroScalar::generate_from_rng` on a generator
/// that hands out the bytes of a stream: both sides must take the same
/// scalar from the same stream, after the same number of draws. Draws not
/// below n (or zero, where zero is refused) are put first in one stream in
/// four, since chance gives none.
#[test]
fn random_scalar() {
    let mut t = run("random scalar", 100_000);
    let n = rust::order();
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let flags = rng.upto(1) as i64;
        let mut stream = vec![];
        if rng.upto(3) == 0 {
            for _ in 0..rng.upto(3) {
                match rng.upto(3) {
                    0 => stream.extend(be_add(&n, rng.upto(1 << 30) as i64)),
                    1 => stream.extend([0xffu8; 48]),
                    2 => stream.extend([0u8; 48]),
                    _ => stream.extend(n),
                }
            }
        }
        match rng.upto(15) {
            0 => {}
            1 => { let k = rng.upto(47) as usize; stream.extend(rng.bytes(k)); }
            2 => stream.extend(be_add(&n, -1)),
            _ => stream.extend(number(&mut rng, &n)),
        }
        let k = rng.upto(60) as usize;
        stream.extend(rng.bytes(k));
        let what = if flags == 1 { "NonZeroScalar::generate_from_rng" } else { "Scalar::random" };
        let (b, r) = (blood::random_scalar(&stream, flags), rust::random_scalar(&stream, flags));
        if let Ok(v) = &r {
            t.count(["  taken at draw 1", "  taken at draw 2", "  taken at draw 3", "  taken at draw 4 or later"][(v[48] as usize - 1).min(3)]);
        }
        t.same(i, what, &b, &r);
    }
    t.finish();
}

/// The scalar as a type (blood/p384/scalar.blood).
#[test]
fn scalar_type() {
    let mut t = run("scalar-type", 1_000_000);
    let n = rust::order();
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let x = number(&mut rng, &n);
        let mut y = number(&mut rng, &n);
        let (op, what) = match rng.upto(31) {
            0..=4 => (ADD, "add"),
            5..=9 => (SUB, "sub"),
            10..=14 => (MUL, "mul"),
            15..=17 => (SQR, "square"),
            18..=20 => (NEG, "neg"),
            21 | 22 => (INV, "invert"),
            23 | 24 => (SAME, "from_repr, to_repr"),
            25 | 26 => (REDUCE, "reduce once"),
            27 => (FROM_U64, "from u64"),
            28 | 29 => (EQ, "eq"),
            30 => (TIMES_G, "(a b + a) G"),
            _ => { let len = rng.upto(60) as usize; if len == 48 { continue } let z = vec![1u8; len];
                   t.same(i, "wrong length", &blood::scalar_type(ADD, &z, &y), &rust::scalar_type(ADD, &z, &y)); continue }
        };
        if op == EQ {
            // Half the time the same number, a quarter one bit off.
            match rng.upto(3) {
                0 | 1 => y = x,
                2 => { y = x; let bit = rng.upto(383) as usize; y[bit / 8] ^= 1 << (bit % 8); }
                _ => {}
            }
            let r = rust::scalar_type(op, &x, &y);
            if r == Ok(vec![VALID as u8]) { t.count("  equal"); }
            t.same(i, what, &blood::scalar_type(op, &x, &y), &r);
            continue;
        }
        let a = if op == FROM_U64 { &x[40..] } else { &x[..] };
        t.same(i, what, &blood::scalar_type(op, a, &y), &rust::scalar_type(op, a, &y));
    }
    t.finish();
}

#[test]
fn point_eq() {
    let mut t = run("point-eq", 100_000);
    let mut equal = 0u64;
    for i in t.first..t.first + t.cases {
        let mut rng = t.rng(i);
        let p = a_point(&mut rng);
        let (a, b, what) = match rng.upto(9) {
            0 | 1 | 2 => (p.clone(), p, "P, P"),
            3 => { let c = rust::point(&p, COMPRESS).unwrap(); (p, c, "P, P compressed") }
            4 | 5 => { let q = negated(&p); (p, q, "P, -P (the same x)") }
            6 => (vec![0], vec![0], "identity, identity"),
            7 => if rng.upto(1) == 0 { (p, vec![0], "P, identity") } else { (vec![0], p, "P, identity") },
            _ => { let q = a_point(&mut rng); (p, q, "P, Q") }
        };
        // Blood: coordinates times a random number; Rust: moved and back.
        let l = |rng: &mut Rng| loop {
            let mut x = [0u8; 48];
            rng.fill(&mut x);
            if x < rust::prime() && x != [0u8; 48] { break x }
        };
        let (la, lb) = (l(&mut rng), l(&mut rng));
        let (ta, tb) = (a_point(&mut rng), a_point(&mut rng));
        let r = rust::point_eq(&a, &b, &ta, &tb);
        equal += (r == VALID) as u64;
        t.same_code(i, what, blood::point_eq(&a, &b, &la, &lb), r);
    }
    println!("  equal: {equal}");
    t.finish();
}
