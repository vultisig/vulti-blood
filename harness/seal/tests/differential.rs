//! blood/seal against vulti-core's seal.rs and pq_share.rs on random, edge
//! and malformed cases. Every case comes from (VS_SEED, its number) alone,
//! so a failure replays:
//!     VS_SEED=<seed> VS_FIRST=<case> VS_CASES=1 cargo test --offline --release --test differential <test name>
//! VS_PERCENT scales every count (100 by default: the counts of the report).
//!
//! Both sides answer each case with bytes or a refusal code, and with how
//! many random bytes they took; the answers must be the same, refusals
//! included.

use vs_seal::*;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

struct Run {
    name: &'static str,
    salt: u64,
    seed: u64,
    first: u64,
    cases: u64,
    compared: u64,
    mismatches: u64,
    bad: Vec<String>,
    notes: Vec<(String, u64)>,
}

impl Run {
    fn new(name: &'static str, salt: u64, default_cases: u64) -> Self {
        let seed = env("VS_SEED", 0x5653_2d53_4541_4c00) ^ salt;
        let cases = env("VS_CASES", default_cases * env("VS_PERCENT", 100) / 100);
        Run { name, salt, seed, first: env("VS_FIRST", 0), cases, compared: 0, mismatches: 0, bad: vec![], notes: vec![] }
    }

    fn rng(&self, i: u64) -> Rng {
        Rng::for_case(self.seed, i)
    }

    fn count(&mut self, what: impl Into<String>) {
        let what = what.into();
        match self.notes.iter_mut().find(|(w, _)| *w == what) {
            Some((_, n)) => *n += 1,
            None => self.notes.push((what, 1)),
        }
    }

    fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 40 {
            self.bad.push(format!("case {i} (VS_SEED={:#x} VS_FIRST={i} VS_CASES=1): {what}: {detail}", self.seed ^ self.salt));
        }
    }

    /// The two answers are the same bytes or the same refusal. What is
    /// printed of a difference is lengths and codes, never the bytes.
    fn same(&mut self, i: u64, what: &str, b: &Out, r: &Out) {
        self.compared += 1;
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
        // When the bytes ran out Rust's generator goes on (with zeros) and
        // Blood's stops: the counts are compared only when they did not.
        if r.0 != Err(NO_RANDOM) && b.1 != r.1 {
            self.fail(i, what, format!("random bytes taken: blood {} / rust {}", b.1, r.1));
        }
    }

    /// Something that must hold whatever the two sides say.
    fn must(&mut self, i: u64, what: &str, ok: bool) {
        self.compared += 1;
        if !ok {
            self.fail(i, what, "does not hold".into());
        }
    }

    fn done(mut self) {
        self.notes.sort();
        let notes: Vec<String> = self.notes.iter().map(|(w, n)| format!("{w}={n}")).collect();
        println!(
            "{}: cases={} compared={} mismatches={} seed={:#x} first={}\n    {}",
            self.name,
            self.cases,
            self.compared,
            self.mismatches,
            self.seed ^ self.salt,
            self.first,
            notes.join(" ")
        );
        for b in &self.bad {
            println!("  MISMATCH {b}");
        }
        assert_eq!(self.mismatches, 0, "{}: {} mismatches", self.name, self.mismatches);
    }
}

fn label(o: &Out) -> String {
    match o {
        Ok(_) => "ok".into(),
        Err(c) => format!("e{}", -c),
    }
}

// ------------------------------------------------------------------ cases

/// A secret key: 32 bytes of a scalar that is not zero.
fn secret(rng: &mut Rng) -> Vec<u8> {
    let mut s = rng.bytes(32);
    match rng.upto(40) {
        0 => {
            s = vec![0; 32];
            s[31] = 1 + rng.upto(254) as u8;
        }
        1 => {
            // n - 1 .. n - 255
            s = ORDER.to_vec();
            s[31] -= 1 + rng.upto(80) as u8;
        }
        _ => s[0] &= 0x7f,
    }
    s
}

/// 32 bytes that are a scalar (any, zero rarely).
fn scalar(rng: &mut Rng) -> Vec<u8> {
    if rng.one_in(60) {
        return vec![0; 32];
    }
    secret(rng)
}

/// 32 bytes that are NOT below n.
fn not_scalar(rng: &mut Rng) -> Vec<u8> {
    match rng.upto(3) {
        0 => vec![0xff; 32],
        1 => ORDER.to_vec(),
        2 => {
            let mut b = ORDER.to_vec();
            b[31] += 1 + rng.upto(100) as u8;
            b
        }
        _ => {
            // ffffffff 01.. and up: above n = ffffffff 00000000 ffff..
            let mut b = rng.bytes(32);
            b[..4].fill(0xff);
            b[4] |= 1;
            b
        }
    }
}

/// What a generator gives for `draws` scalars: now and then bytes that are
/// thrown away come first. Says how many blocks it holds.
fn stream(rng: &mut Rng, draws: usize, run: &mut Run) -> Vec<u8> {
    let mut out = Vec::new();
    for _ in 0..draws {
        if rng.one_in(10) {
            for _ in 0..1 + rng.upto(2) {
                out.extend_from_slice(&not_scalar(rng));
                run.count("rejected_block");
            }
        }
        out.extend_from_slice(&scalar_block(rng));
    }
    out
}

fn scalar_block(rng: &mut Rng) -> Vec<u8> {
    let mut s = rng.bytes(32);
    if rng.one_in(3) {
        // Just below n in its high half: the comparison goes to the low limbs.
        s[..16].copy_from_slice(&ORDER[..16]);
        s[16] &= 0x7f;
    } else if rng.one_in(2) {
        s[0] &= 0x7f;
    } else if s[..4] == [0xff; 4] {
        s[0] = 0;
    }
    s
}

fn other_form(p: &[u8]) -> Vec<u8> {
    use p256::elliptic_curve::sec1::ToSec1Point;
    p256::PublicKey::from_sec1_bytes(p).unwrap().to_sec1_point(p.len() != 65).as_bytes().to_vec()
}

fn flip(rng: &mut Rng, b: &mut [u8]) {
    if !b.is_empty() {
        let at = rng.upto(b.len() as u64 - 1) as usize;
        b[at] ^= 1 << rng.upto(7);
    }
}

// --------------------------------------------------------------- seal.rs

/// Seal on both sides from the same random bytes, then each side opens what
/// the other sealed, three ways.
#[test]
fn seal_open_round_trips() {
    let mut run = Run::new("seal_open_round_trips", 0x01, 100_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let sk = secret(&mut rng);
        let (pb, pr) = (blood::public_of_secret(&sk), rust::public_of_secret(&sk));
        run.same(i, "public_of_secret", &pb, &pr);
        let Ok(mut pk) = pr else { continue };
        if rng.one_in(4) {
            pk = other_form(&pk);
            run.count("recipient_uncompressed");
        }
        let plain_len = if rng.one_in(50) { rng.upto(5000) } else if rng.one_in(10) { 0 } else { rng.upto(300) } as usize;
        let plain = rng.bytes(plain_len);
        let aad_len = if rng.one_in(8) { 0 } else { rng.upto(64) as usize };
        let aad = rng.bytes(aad_len);

        // The same random bytes on both sides: the same blob, byte for byte.
        let mut a = stream(&mut rng, 1, &mut run);
        match rng.upto(60) {
            0 => {
                // The generator runs dry.
                a.truncate(rng.upto(a.len() as u64 - 1) as usize);
                run.count("stream_short");
            }
            1 => {
                // The scalar zero.
                let n = a.len();
                a[n - 32..].fill(0);
                run.count("scalar_zero");
            }
            _ => {}
        }
        let (b, r) = (blood::seal(&pk, &aad, &plain, &a), rust::seal(&pk, &aad, &plain, &a));
        run.same_used(i, "seal", &b, &r);
        run.count(format!("seal_{}", label(&r.0)));
        let (Ok(by_blood), Ok(_)) = (b.0, r.0) else { continue };
        run.must(i, "sealed length", by_blood.len() == plain.len() + 49);

        // Other random bytes for Rust's own blob, which Blood opens.
        let other = stream(&mut rng, 1, &mut run);
        let (by_rust, _) = rust::seal(&pk, &aad, &plain, &other);
        let Ok(by_rust) = by_rust else {
            run.fail(i, "rust seal", "refused good random bytes".into());
            continue;
        };
        let want: Out = Ok(plain.clone());
        for (who, sealed) in [("blood", &by_blood), ("rust", &by_rust)] {
            let (eb, er) = (blood::ephemeral(sealed), rust::ephemeral(sealed));
            run.same(i, "ephemeral_of", &eb, &er);
            let eph = er.unwrap();
            run.must(i, "ephemeral is the first 33 bytes", eph[..] == sealed[..33]);
            let (ob, or) = match i % 3 {
                0 => {
                    run.count("opened_with_secret");
                    (blood::open_secret(&sk, &aad, sealed), rust::open_secret(&sk, &aad, sealed))
                }
                1 => {
                    run.count("opened_with_x");
                    let x = rust::ecdh_x(&sk, &eph).unwrap();
                    (blood::open_x(&x, &pk, &aad, sealed), rust::open_x(&x, &pk, &aad, sealed))
                }
                _ => {
                    run.count("opened_with_shared");
                    let s = rust::ecdh_point(&sk, &eph).unwrap();
                    (blood::open_shared(&s, &pk, &aad, sealed), rust::open_shared(&s, &pk, &aad, sealed))
                }
            };
            // Each side opens the blob, whoever made it, to the plaintext.
            run.same(i, if who == "blood" { "rust opens blood's" } else { "rust opens rust's" }, &or, &want);
            run.same(i, if who == "blood" { "blood opens blood's" } else { "blood opens rust's" }, &ob, &want);
        }
    }
    run.done();
}

const KINDS: u64 = 22;

/// A sealed blob, or what it is opened with, changed in one way: both sides
/// must say the same of it, by every way of opening.
#[test]
fn mutated_blobs() {
    let mut run = Run::new("mutated_blobs", 0x02, 100_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let sk = secret(&mut rng);
        let pk = rust::public_of_secret(&sk).unwrap();
        let plain = rng.some(80);
        let aad = rng.some(24);
        let good = scalar_block(&mut rng);
        let Ok(sealed) = rust::seal(&pk, &aad, &plain, &good).0 else { continue };
        let eph = sealed[..33].to_vec();
        let x = rust::ecdh_x(&sk, &eph).unwrap();
        let shared = rust::ecdh_point(&sk, &eph).unwrap();
        let other_sk = secret(&mut rng);
        let other_pk = rust::public_of_secret(&other_sk).unwrap();

        // What is given to the openers; one of them is changed.
        let (mut s, mut a, mut to, mut k, mut xx, mut sh) = (sealed.clone(), aad.clone(), pk.clone(), sk.clone(), x.clone(), shared.clone());
        let kind = i % KINDS;
        let name = match kind {
            0 => "00_unchanged",
            1 => {
                // The first byte: every value comes up over the cases.
                s[0] = rng.upto(255) as u8;
                "01_sign_byte_any"
            }
            2 => {
                flip(&mut rng, &mut s[1..33]);
                "02_ephemeral_x_bit"
            }
            3 => {
                s[..33].copy_from_slice(&other_pk);
                "03_ephemeral_other_point"
            }
            4 => {
                s[0] ^= 1;
                "04_ephemeral_negated"
            }
            5 => {
                s[0] = 5;
                "05_ephemeral_compact_tag"
            }
            6 => {
                let end = s.len() - 16;
                if end > 33 {
                    flip(&mut rng, &mut s[33..end]);
                } else {
                    flip(&mut rng, &mut s[33..]);
                }
                "06_ciphertext_bit"
            }
            7 => {
                let at = s.len() - 16;
                flip(&mut rng, &mut s[at..]);
                "07_tag_bit"
            }
            8 => {
                s.truncate(rng.upto(s.len() as u64 - 1) as usize);
                "08_cut_anywhere"
            }
            9 => {
                let cuts = [0, 1, 32, 33, 34, 48, 49, s.len() - 1];
                s.truncate(cuts[rng.upto(7) as usize].min(s.len() - 1));
                "09_cut_at_an_edge"
            }
            10 => {
                s.extend_from_slice(&{ let n = 1 + rng.upto(15) as usize; rng.bytes(n) });
                "10_longer"
            }
            11 => {
                match rng.upto(3) {
                    0 if !a.is_empty() => flip(&mut rng, &mut a),
                    1 if !a.is_empty() => a.truncate(a.len() - 1),
                    2 if !a.is_empty() => a.clear(),
                    _ => a.push(rng.upto(255) as u8),
                }
                "11_wrong_aad"
            }
            12 => {
                to = other_pk.clone();
                k = other_sk.clone();
                "12_wrong_recipient"
            }
            13 => {
                flip(&mut rng, &mut xx);
                sh = rust::ecdh_point(&other_sk, &eph).unwrap();
                "13_wrong_shared"
            }
            14 => {
                sh[0] ^= 1;
                "14_shared_negated"
            }
            15 => {
                to = other_form(&to);
                sh = other_form(&sh);
                "15_keys_uncompressed"
            }
            16 => {
                // An x that is not below p, or the largest that is not.
                s[1..33].fill(0xff);
                if rng.one_in(2) {
                    // p itself
                    s[1..33].copy_from_slice(&unhex("ffffffff00000001000000000000000000000000ffffffffffffffffffffffff"));
                }
                "16_ephemeral_x_not_below_p"
            }
            17 => {
                let at = s.len() - 16;
                s[at..].fill(0);
                "17_tag_zero"
            }
            18 => {
                // Two changes at once.
                flip(&mut rng, &mut s);
                flip(&mut rng, &mut a);
                if rng.one_in(2) {
                    s.truncate(rng.upto(s.len() as u64) as usize);
                }
                "18_several"
            }
            19 => {
                s = rng.some(120);
                "19_random_bytes"
            }
            20 => {
                // What is opened with is itself not a key or a point.
                match rng.upto(4) {
                    0 => to = rng.bytes(33),
                    1 => to.truncate(rng.upto(32) as usize),
                    2 => to = vec![0],
                    3 => sh = rng.bytes(33),
                    _ => sh = vec![0],
                }
                k = if rng.one_in(2) { not_scalar(&mut rng) } else if rng.one_in(2) { vec![0; 32] } else { rng.some(40) };
                xx = if rng.one_in(2) { rng.bytes(32) } else { rng.some(40) };
                "20_bad_key_or_point"
            }
            _ => {
                // The blob of another seal to the same key, or its tag here.
                let again = rust::seal(&pk, &aad, &plain, &scalar_block(&mut rng)).0.unwrap();
                if rng.one_in(2) {
                    s = again;
                    // Opened with this blob's own shared point it is a good blob.
                    let e2 = s[..33].to_vec();
                    xx = rust::ecdh_x(&sk, &e2).unwrap();
                    sh = rust::ecdh_point(&sk, &e2).unwrap();
                    "21a_another_seal_right_point"
                } else {
                    let at = s.len() - 16;
                    s[at..].copy_from_slice(&again[at..]);
                    "21b_another_seals_tag"
                }
            }
        };

        let (eb, er) = (blood::ephemeral(&s), rust::ephemeral(&s));
        run.same(i, "ephemeral_of", &eb, &er);
        let (b1, r1) = (blood::open_secret(&k, &a, &s), rust::open_secret(&k, &a, &s));
        run.same(i, "open_with_secret", &b1, &r1);
        let (b2, r2) = (blood::open_x(&xx, &to, &a, &s), rust::open_x(&xx, &to, &a, &s));
        run.same(i, "open_with_x", &b2, &r2);
        let (b3, r3) = (blood::open_shared(&sh, &to, &a, &s), rust::open_shared(&sh, &to, &a, &s));
        run.same(i, "open_with_shared", &b3, &r3);
        run.count(format!("{name}:eph_{}:secret_{}:x_{}:shared_{}", label(&er), label(&r1), label(&r2), label(&r3)));
        // Nothing that opens gives another plaintext than the one sealed.
        for o in [&b1, &b2, &b3, &r1, &r2, &r3] {
            if let Ok(p) = o {
                run.must(i, "an opened blob is the plaintext", *p == plain);
            }
        }
        if kind == 0 || kind == 15 {
            run.must(i, "the unchanged blob opens", b1.is_ok() && b2.is_ok() && b3.is_ok());
        }
    }
    run.done();
}

/// share.rs `open_with_key` through its two public callers: the device is
/// the host's, asked the same way by both sides, and asked equally often.
#[test]
fn opening_with_the_device() {
    let mut run = Run::new("opening_with_the_device", 0x03, 20_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let sk = secret(&mut rng);
        let pk = rust::public_of_secret(&sk).unwrap();
        let plain = rng.some(120);
        let which = (i % 2) as u8;
        let aad = if which == 0 { rust::SHARE_AAD } else { rust::DEVICE_PACKAGE_AAD };
        let mut sealed = rust::seal(&pk, aad, &plain, &scalar_block(&mut rng)).0.unwrap();
        let mut own = pk.clone();
        let mut key: [u8; 32] = sk.clone().try_into().unwrap();
        let mut host_key = None;
        let name = match (i / 2) % 9 {
            0 | 1 => "right_key",
            2 => {
                key = secret(&mut rng).try_into().unwrap();
                "another_devices_key"
            }
            3 => {
                host_key = Some(host::Key::Refusing);
                "device_refuses"
            }
            4 => {
                host_key = Some(host::Key::Lying(rng.bytes(32).try_into().unwrap()));
                "device_answers_nonsense"
            }
            5 => {
                sealed.truncate(rng.upto(sealed.len() as u64 - 1) as usize);
                "blob_cut"
            }
            6 => {
                flip(&mut rng, &mut sealed);
                "blob_bit"
            }
            7 => {
                own = rust::public_of_secret(&secret(&mut rng)).unwrap();
                "own_public_wrong"
            }
            _ => {
                own = other_form(&own);
                "own_public_uncompressed"
            }
        };
        let key = host_key.unwrap_or(host::Key::Software(key));
        let (cb, cr) = (host::add(key.clone()), host::add(key));
        let (b, r) = (blood::open_device(cb, &own, aad, &sealed), rust::open_device(cr, &own, which, &sealed));
        run.same(i, "open_with_device", &b, &r);
        run.must(i, "the device is asked as often by both", host::calls(cb) == host::calls(cr));
        run.must(i, "the device is asked at most once", host::calls(cb) <= 1);
        run.count(format!("{name}:{}:asked_{}", label(&r), host::calls(cr)));
        if name == "right_key" || name == "own_public_uncompressed" {
            run.must(i, "the device's own blob opens", b == Ok(plain.clone()));
        }
    }
    run.done();
}

// ----------------------------------------------------------------- rng.rs

#[test]
fn random_scalars() {
    let mut run = Run::new("random_scalars", 0x04, 50_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let mut s = match rng.upto(5) {
            // Any bytes at all: one block in 2^32 is thrown away.
            0 => { let n = 32 * (1 + rng.upto(3) as usize); rng.bytes(n) },
            // Only blocks that are thrown away, then none.
            1 => (0..rng.upto(4)).flat_map(|_| not_scalar(&mut rng)).collect(),
            _ => stream(&mut rng, 1, &mut run),
        };
        if rng.one_in(20) {
            s.truncate(rng.upto(s.len() as u64) as usize);
        }
        // Bytes after the scalar are not touched.
        s.extend_from_slice(&rng.some(40));
        let (b, r) = (blood::random_scalar(&s), rust::random_scalar(&s));
        run.same_used(i, "random_scalar", &b, &r);
        run.count(format!("{}:blocks_{}", label(&r.0), r.1 / 32));
    }
    run.done();
}

// ------------------------------------------------------------ pq_share.rs

/// Device ids: distinct and not zero, unless a fault is put in.
fn ids(rng: &mut Rng, n: usize, run: &mut Run) -> Vec<u8> {
    let mut all: Vec<u8> = (1..=255).collect();
    for j in 0..n.min(255) {
        let k = j + rng.upto((254 - j) as u64) as usize;
        all.swap(j, k);
    }
    all.truncate(n.min(255));
    match rng.upto(24) {
        0 if !all.is_empty() => {
            let at = rng.upto(all.len() as u64 - 1) as usize;
            all[at] = 0;
            run.count("ids_with_zero");
        }
        1 if all.len() > 1 => {
            let (at, from) = (rng.upto(all.len() as u64 - 1) as usize, rng.upto(all.len() as u64 - 1) as usize);
            if at != from {
                all[at] = all[from];
                run.count("ids_with_double");
            }
        }
        _ => {}
    }
    all
}

fn count_of(rng: &mut Rng) -> usize {
    match rng.upto(40) {
        0 => rng.upto(255) as usize,
        1 => 0,
        _ => 1 + rng.upto(7) as usize,
    }
}

fn threshold(rng: &mut Rng, n: usize) -> i64 {
    match rng.upto(9) {
        0 => rng.upto(255) as i64,
        1 => [0, 1, n as i64 + 1, 255][rng.upto(3) as usize],
        _ if n >= 2 => 2 + rng.upto(n as u64 - 2) as i64,
        _ => 2,
    }
}

/// A scalar as a caller gives it: now and then bytes that are none.
fn given_scalar(rng: &mut Rng, run: &mut Run) -> Vec<u8> {
    match rng.upto(50) {
        0 => {
            run.count("k_not_a_scalar");
            not_scalar(rng)
        }
        1 => {
            run.count("k_wrong_length");
            rng.some(40)
        }
        _ => scalar(rng),
    }
}

fn draws(rng: &mut Rng, t: i64, run: &mut Run) -> Vec<u8> {
    let mut s = stream(rng, (t.max(1) - 1) as usize, run);
    if rng.one_in(25) && !s.is_empty() {
        s.truncate(rng.upto(s.len() as u64 - 1) as usize);
        run.count("stream_short");
    }
    s
}

/// `n` of the records (33 bytes each) of a deal, in any order.
fn pick(rng: &mut Rng, shares: &[u8], n: usize) -> Vec<u8> {
    let mut recs: Vec<&[u8]> = shares.chunks(33).collect();
    for j in 0..n.min(recs.len()) {
        let k = j + rng.upto((recs.len() - 1 - j) as u64) as usize;
        recs.swap(j, k);
    }
    recs[..n.min(recs.len())].concat()
}

#[test]
fn pq_deal() {
    let mut run = Run::new("pq_deal", 0x05, 50_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let n = count_of(&mut rng);
        let members = ids(&mut rng, n, &mut run);
        let t = threshold(&mut rng, members.len());
        let k = given_scalar(&mut rng, &mut run);
        let s = draws(&mut rng, t, &mut run);
        let (b, r) = (blood::deal(&k, t, &members, &s), rust::deal(&k, t, &members, &s));
        run.same_used(i, "deal", &b, &r);
        run.count(format!("deal_{}", label(&r.0)));
        let (Ok(bs), Ok(rs)) = (b.0, r.0) else { continue };
        // Each side puts together what the other dealt: `t` shares give k,
        // and both say the same of fewer.
        let some = pick(&mut rng, &bs, t as usize);
        run.same(i, "rust interpolates blood's deal", &rust::interpolate(&some), &Ok(k.clone()));
        let some = pick(&mut rng, &rs, t as usize);
        run.same(i, "blood interpolates rust's deal", &blood::interpolate(&some), &Ok(k.clone()));
        let few = pick(&mut rng, &bs, t as usize - 1);
        let (fb, fr) = (blood::interpolate(&few), rust::interpolate(&few));
        run.same(i, "interpolate too few", &fb, &fr);
    }
    run.done();
}

#[test]
fn pq_reshare_part() {
    let mut run = Run::new("pq_reshare_part", 0x06, 50_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let n = count_of(&mut rng);
        let participants = ids(&mut rng, n, &mut run);
        let me = if rng.one_in(8) || participants.is_empty() {
            run.count("me_any");
            rng.upto(255) as i64
        } else {
            participants[rng.upto(participants.len() as u64 - 1) as usize] as i64
        };
        let n = count_of(&mut rng);
        let members = ids(&mut rng, n, &mut run);
        let t = threshold(&mut rng, members.len());
        let k = given_scalar(&mut rng, &mut run);
        let s = draws(&mut rng, t, &mut run);
        let b = blood::reshare_part(me, &k, &participants, t, &members, &s);
        let r = rust::reshare_part(me, &k, &participants, t, &members, &s);
        run.same_used(i, "reshare_part", &b, &r);
        run.count(format!("reshare_part_{}", label(&r.0)));
    }
    run.done();
}

#[test]
fn pq_poly() {
    let mut run = Run::new("pq_poly", 0x07, 100_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        // Half `Poly::new`, half `Poly::reshare`.
        let mode = (i % 2) as i64;
        let n = count_of(&mut rng);
        let participants = ids(&mut rng, n, &mut run);
        let me = if rng.one_in(8) || participants.is_empty() {
            rng.upto(255) as i64
        } else {
            participants[rng.upto(participants.len() as u64 - 1) as usize] as i64
        };
        // No member set bounds a Poly's threshold.
        let t = match rng.upto(12) {
            0 => rng.upto(255) as i64,
            1 => rng.upto(1) as i64,
            2 => 255,
            _ => 2 + rng.upto(5) as i64,
        };
        let k = given_scalar(&mut rng, &mut run);
        let s = draws(&mut rng, t, &mut run);
        // Ids to ask shares for: any byte, zero among them.
        let mut queries = rng.some(6);
        if rng.one_in(6) {
            queries.push(0);
        }
        let b = blood::poly(mode, me, &k, &participants, t, &s, &queries);
        let r = rust::poly(mode, me, &k, &participants, t, &s, &queries);
        run.same_used(i, if mode == 0 { "Poly::new" } else { "Poly::reshare" }, &b, &r);
        run.count(format!("{}_{}", if mode == 0 { "new" } else { "reshare" }, label(&r.0)));
        if let (Ok(o), 0) = (&r.0, mode) {
            run.must(i, "the constant is the one given", o[..32] == k[..]);
        }
    }
    run.done();
}

#[test]
fn pq_sum() {
    let mut run = Run::new("pq_sum", 0x08, 50_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let n = match rng.upto(50) {
            0 => rng.upto(255),
            1 => 0,
            _ => 1 + rng.upto(9),
        };
        let mut parts: Vec<u8> = (0..n).flat_map(|_| scalar(&mut rng)).collect();
        if rng.one_in(25) && n > 0 {
            let at = 32 * rng.upto(n - 1) as usize;
            parts[at..at + 32].copy_from_slice(&not_scalar(&mut rng));
            run.count("part_not_a_scalar");
        }
        let (b, r) = (blood::sum(&parts), rust::sum(&parts));
        run.same(i, "sum", &b, &r);
        run.count(format!("sum_{}", label(&r)));
    }
    run.done();
}

#[test]
fn pq_interpolate() {
    let mut run = Run::new("pq_interpolate", 0x09, 50_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let shares: Vec<u8> = match rng.upto(100) {
            // More shares than there are ids.
            0 => {
                run.count("more_than_255");
                (0..256 + rng.upto(44)).flat_map(|_| [vec![rng.upto(255) as u8], scalar(&mut rng)].concat()).collect()
            }
            1 => {
                run.count("up_to_255");
                let n = rng.upto(255) as usize;
                ids(&mut rng, n, &mut run).into_iter().flat_map(|id| [vec![id], scalar(&mut rng)].concat()).collect()
            }
            _ => {
                let n = rng.upto(7) as usize;
                let mut v: Vec<u8> = ids(&mut rng, n, &mut run).into_iter().flat_map(|id| [vec![id], scalar(&mut rng)].concat()).collect();
                if rng.one_in(30) && !v.is_empty() {
                    let at = 33 * rng.upto(v.len() as u64 / 33 - 1) as usize + 1;
                    v[at..at + 32].copy_from_slice(&not_scalar(&mut rng));
                    run.count("share_not_a_scalar");
                }
                v
            }
        };
        let (b, r) = (blood::interpolate(&shares), rust::interpolate(&shares));
        run.same(i, "interpolate", &b, &r);
        run.count(format!("interpolate_{}", label(&r)));
    }
    run.done();
}

/// A whole reshare, each step done by one side with what the other made:
/// deal, every participant's part, the sums, and `k` again.
#[test]
fn pq_reshare_across() {
    let mut run = Run::new("pq_reshare_across", 0x0a, 5_000);
    for i in run.first..run.first + run.cases {
        let mut rng = run.rng(i);
        let blood_first = i % 2 == 0;
        let n = 2 + rng.upto(4) as usize;
        let old = ids(&mut Rng::new(rng.u64() | 1 << 63), n, &mut Run::new("", 0, 0)).into_iter().filter(|x| *x != 0).collect::<Vec<_>>();
        let mut old = old;
        old.sort();
        old.dedup();
        if old.len() < 2 {
            continue;
        }
        let t = 2 + rng.upto(old.len() as u64 - 2) as i64;
        let k = secret(&mut rng);
        let s = stream(&mut rng, t as usize - 1, &mut run);
        let dealt = if blood_first { blood::deal(&k, t, &old, &s).0 } else { rust::deal(&k, t, &old, &s).0 };
        let Ok(dealt) = dealt else {
            run.fail(i, "deal", "refused".into());
            continue;
        };
        // `t` of the old members reshare to new ones.
        let chosen = pick(&mut rng, &dealt, t as usize);
        let participants: Vec<u8> = chosen.chunks(33).map(|c| c[0]).collect();
        let m = 2 + rng.upto(4) as usize;
        let new: Vec<u8> = {
            let mut v: Vec<u8> = (0..m).map(|_| 1 + rng.upto(254) as u8).collect();
            v.sort();
            v.dedup();
            v
        };
        if new.len() < 2 {
            continue;
        }
        let t2 = 2 + rng.upto(new.len() as u64 - 2) as i64;
        let mut parts: Vec<Vec<u8>> = vec![];
        for (j, c) in chosen.chunks(33).enumerate() {
            let s = stream(&mut rng, t2 as usize - 1, &mut run);
            // The participants take turns between the two sides.
            let by_blood = (j % 2 == 0) != blood_first;
            let (b, r) = (
                blood::reshare_part(c[0] as i64, &c[1..], &participants, t2, &new, &s),
                rust::reshare_part(c[0] as i64, &c[1..], &participants, t2, &new, &s),
            );
            run.same_used(i, "reshare_part", &b, &r);
            let Ok(p) = (if by_blood { b.0 } else { r.0 }) else {
                run.fail(i, "reshare_part", "refused".into());
                continue;
            };
            parts.push(p);
        }
        if parts.len() != participants.len() {
            continue;
        }
        let mut fresh = Vec::new();
        for (j, id) in new.iter().enumerate() {
            let mine: Vec<u8> = parts.iter().flat_map(|p| p[33 * j + 1..33 * j + 33].to_vec()).collect();
            run.must(i, "parts are in order of id", parts.iter().all(|p| p[33 * j] == *id));
            let (b, r) = (blood::sum(&mine), rust::sum(&mine));
            run.same(i, "sum", &b, &r);
            fresh.push(*id);
            fresh.extend_from_slice(&if blood_first { r.unwrap() } else { b.unwrap() });
        }
        let some = pick(&mut rng, &fresh, t2 as usize);
        let want: Out = Ok(k.clone());
        run.same(i, "blood: the reshared shares give k", &blood::interpolate(&some), &want);
        run.same(i, "rust: the reshared shares give k", &rust::interpolate(&some), &want);
        run.count(if blood_first { "blood_dealt" } else { "rust_dealt" });
    }
    run.done();
}
