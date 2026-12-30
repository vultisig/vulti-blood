//! blood/seal3 against vulti-core's seal3.rs on random, edge and malformed
//! cases. Every case comes from (VS3_SEED, its number) alone, so a failure
//! replays:
//!     VS3_SEED=<seed> VS3_FIRST=<case> VS3_CASES=1 cargo test --offline --release --test differential <test name>
//! VS3_PERCENT scales every count (100 by default: the counts of the
//! report); VS3_SPLIT=k/n runs every n-th case from the k-th.
//!
//! Both sides answer each case with bytes or a refusal code, and with how
//! many random bytes they took; the answers must be the same, refusals
//! included.

use std::collections::BTreeMap;
use vs3_seal3::*;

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
        let seed = env("VS3_SEED").unwrap_or(0x5653_3353_4541_4c33);
        let first = env("VS3_FIRST").unwrap_or(0);
        let n = env("VS3_CASES").unwrap_or(default_cases * env("VS3_PERCENT").unwrap_or(100) / 100);
        let split = std::env::var("VS3_SPLIT").unwrap_or("0/1".into());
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
            self.bad.push(format!("case {i} (VS3_SEED={:#x} VS3_FIRST={i} VS3_CASES=1): {what}: {detail}", self.seed));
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

fn parts(rng: &mut Rng) -> Vec<u8> {
    let mut p = scalar(rng);
    p.extend(match rng.upto(40) {
        0 => vec![0; 64],
        1 => vec![0xff; 64],
        _ => rng.bytes(64),
    });
    p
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

/// For one seal: a scalar, then ML-KEM's m.
fn for_seal(rng: &mut Rng, run: &mut Run) -> Vec<u8> {
    let mut r = draws(rng, run);
    r.extend(rng.bytes(32));
    r
}

fn flip(rng: &mut Rng, b: &mut [u8]) {
    let at = rng.upto(b.len() as u64 - 1) as usize;
    b[at] ^= 1 << rng.upto(7);
}

/// Puts a 12-bit coefficient into an ML-KEM encapsulation key.
fn coefficient(kem: &mut [u8], i: usize, v: u16) {
    let at = i / 2 * 3;
    if i % 2 == 0 {
        kem[at] = v as u8;
        kem[at + 1] = kem[at + 1] & 0xf0 | (v >> 8) as u8;
    } else {
        kem[at + 1] = kem[at + 1] & 0x0f | (v << 4) as u8;
        kem[at + 2] = (v >> 4) as u8;
    }
}

// ----------------------------------------------------------------- a secret

/// `HybridSecret::random` from the same bytes, short ones included. Its
/// parts are private in Rust: Blood's must be the bytes that were given (the
/// seed first, then the first draw that is a scalar), and make the public
/// key Rust's makes.
#[test]
fn random_secrets() {
    let mut run = Run::new("random_secrets", 0x01, 20_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let mut r = rng.bytes(64);
        r.extend(draws(&mut rng, &mut run));
        let want = [&r[r.len() - 48..], &r[..64]].concat();
        let short = rng.one_in(10);
        if short {
            r.truncate(rng.upto(r.len() as u64 - 1) as usize);
        }
        let (b, taken) = blood::random(&r);
        let rs = rust::random_public(&r);
        run.count(format!("random_{}", label(&rs.0)));
        run.must(i, "short bytes, no secret", short == (b == Err(NO_RANDOM)));
        let bp = b.clone().and_then(|p| blood::public(&p, false));
        run.same_used(i, "public of random", &(bp, taken), &rs);
        if let Ok(b) = b {
            run.must(i, "the parts are the bytes drawn", b == want);
        }
    }
    run.done();
}

/// `from_parts` with scalars in and out of range, `public`, and `Clone`.
#[test]
fn public_keys() {
    let mut run = Run::new("public_keys", 0x02, 40_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let mut p = parts(&mut rng);
        if rng.one_in(8) {
            p[..48].copy_from_slice(&no_scalar(&mut rng));
        }
        let twice = rng.one_in(8);
        let (b, r) = (blood::public(&p, twice), rust::public(&p, twice));
        run.count(format!("public_{}", label(&r)));
        run.same(i, "public", &b, &r);
    }
    run.done();
}

// ------------------------------------------------------- a public key read

#[test]
fn public_keys_read() {
    const KINDS: u64 = 15;
    let mut run = Run::new("public_keys_read", 0x03, 90_000);
    let mut pool = Rng::new(run.seed ^ 0x33);
    let keys: Vec<Vec<u8>> = (0..64).map(|_| rust::public(&parts(&mut pool), false).unwrap()).collect();
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let whole = keys[rng.upto(63) as usize].clone();
        let mut k = whole.clone();
        let name = match i % KINDS {
            0 => "00_unchanged",
            1 => {
                k[0] = rng.u64() as u8;
                "01_any_form_byte"
            }
            2 => {
                k[0] ^= 1;
                "02_the_other_point"
            }
            3 => {
                k[0] = 5;
                "03_compact_form"
            }
            4 => {
                flip(&mut rng, &mut k[1..49]);
                "04_a_bit_of_x"
            }
            5 => {
                // p - 1, p, p + 1 .. and above.
                k[1..49].fill(0xff);
                k[32] = 0xfe;
                k[37..45].fill(0);
                k[48] = 0xf8 + rng.upto(7) as u8;
                if rng.one_in(3) { k[44] = 1 }
                "05_x_near_p"
            }
            6 => {
                let v = rng.bytes(48);
                k[1..49].copy_from_slice(&v);
                "06_random_x"
            }
            7 => {
                let v = 3329 + rng.upto(4095 - 3329) as u16;
                let at = [0, 767, rng.upto(767) as usize][rng.upto(2) as usize];
                coefficient(&mut k[49..], at, v);
                "07_a_coefficient_not_below_q"
            }
            8 => {
                let at = [0, 767, rng.upto(767) as usize][rng.upto(2) as usize];
                coefficient(&mut k[49..], at, 3326 + rng.upto(5) as u16);
                "08_a_coefficient_near_q"
            }
            9 => {
                let v = rng.bytes(32);
                k[EC + 1152..].copy_from_slice(&v);
                "09_another_rho"
            }
            10 => {
                k.truncate(rng.upto(PUBLIC as u64) as usize);
                "10_cut"
            }
            11 => {
                k.extend(rng.some(50));
                "11_longer"
            }
            12 => {
                k = rng.bytes(PUBLIC);
                k[0] = 2 + (k[0] & 1);
                "12_random_bytes"
            }
            13 => {
                // Both halves bad: which is said first.
                k[0] = 9;
                coefficient(&mut k[49..], 5, 4095);
                "13_both_bad"
            }
            _ => {
                flip(&mut rng, &mut k[49..]);
                "14_a_bit_of_the_ml_kem_key"
            }
        };
        let (b, r) = (blood::public_read(&k), rust::public_read(&k));
        run.count(format!("{name}:{}", label(&r)));
        run.same(i, "from_bytes, to_bytes, Debug", &b, &r);
        let (b, r) = (blood::same(&whole, &k), rust::same(&whole, &k));
        run.must(i, "==", b == r);
        if let Ok(e) = r {
            run.count(if e { "same" } else { "different" });
        }
        // What was accepted can be sealed to: also one no secret is known of.
        if i % 8 == 1 && r.is_ok() {
            let random = for_seal(&mut rng, &mut run);
            let (b, r) = (blood::seal(&k, b"a", b"text", &random), rust::seal(&k, b"a", b"text", &random));
            run.count("sealed_to_it");
            run.same_used(i, "seal", &b, &r);
        }
    }
    run.done();
}

// ---------------------------------------------------------- seal and open

/// Seal on both sides from the same random bytes, then each side opens what
/// the other sealed from others.
#[test]
fn seal_open_round_trips() {
    let mut run = Run::new("seal_open_round_trips", 0x04, 50_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let k = parts(&mut rng);
        let (pb, pr) = (blood::public(&k, false), rust::public(&k, false));
        run.same(i, "public", &pb, &pr);
        let Ok(pk) = pr else { continue };
        let len = if rng.one_in(50) { rng.upto(5000) } else if rng.one_in(10) { 0 } else { rng.upto(300) } as usize;
        let plain = rng.bytes(len);
        let aad = if rng.one_in(8) { vec![] } else { rng.some(64) };

        let mut random = for_seal(&mut rng, &mut run);
        if rng.one_in(30) {
            random.truncate(rng.upto(random.len() as u64 - 1) as usize);
        }
        let (b, r) = (blood::seal(&pk, &aad, &plain, &random), rust::seal(&pk, &aad, &plain, &random));
        run.count(format!("seal_{}", label(&r.0)));
        run.same_used(i, "seal", &b, &r);
        let (Ok(by_blood), Ok(_)) = (b.0, r.0) else { continue };
        run.must(i, "sealed length", by_blood.len() == plain.len() + OVERHEAD);

        // Other random bytes for Rust's own, which Blood opens.
        let other = for_seal(&mut rng, &mut run);
        let Ok(by_rust) = rust::seal(&pk, &aad, &plain, &other).0 else {
            run.fail(i, "rust seal", "refused good random bytes".into());
            continue;
        };
        let want: Out = Ok(plain);
        run.same(i, "rust opens blood's", &rust::open(&k, &aad, &by_blood), &want);
        run.same(i, "blood opens rust's", &blood::open(&k, &aad, &by_rust), &want);
        if i % 8 == 0 {
            run.same(i, "blood opens blood's", &blood::open(&k, &aad, &by_blood), &want);
        }
    }
    run.done();
}

/// A sealed blob, or what it is opened with, changed in one way: both sides
/// must say the same of it, and nothing of a refused plaintext stays in the
/// room (`LEFT`).
#[test]
fn mutated_blobs() {
    const KINDS: u64 = 26;
    let mut run = Run::new("mutated_blobs", 0x05, 104_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let mut k = parts(&mut rng);
        let pk = rust::public(&k, false).unwrap();
        let plain = rng.some(80);
        let mut aad = rng.some(24);
        let random = [scalar(&mut rng), rng.bytes(32)].concat();
        let mut s = rust::seal(&pk, &aad, &plain, &random).0.unwrap();
        let another = |rng: &mut Rng| rust::seal(&pk, &aad, &plain, &[scalar(rng), rng.bytes(32)].concat()).0.unwrap();
        let name = match i % KINDS {
            0 => "00_unchanged",
            1 => {
                s[0] = rng.u64() as u8;
                "01_any_version"
            }
            2 => {
                s[1] = rng.u64() as u8;
                "02_any_form_byte"
            }
            3 => {
                s[1] ^= 1;
                "03_ephemeral_negated"
            }
            4 => {
                s[1] = 5;
                "04_ephemeral_compact_form"
            }
            5 => {
                flip(&mut rng, &mut s[2..50]);
                "05_a_bit_of_the_ephemeral_x"
            }
            6 => {
                s[2..50].fill(0xff);
                "06_ephemeral_x_not_below_p"
            }
            7 => {
                let o = another(&mut rng);
                s[1..50].copy_from_slice(&o[1..50]);
                "07_another_ephemeral"
            }
            8 => {
                flip(&mut rng, &mut s[50..1138]);
                "08_a_bit_of_the_ml_kem_ciphertext"
            }
            9 => {
                let at = 50 + rng.upto(1087) as usize;
                let n = (1 + rng.upto(200) as usize).min(1138 - at);
                let v = rng.bytes(n);
                s[at..at + n].copy_from_slice(&v);
                "09_a_run_of_the_ml_kem_ciphertext"
            }
            10 => {
                let o = another(&mut rng);
                s[50..1138].copy_from_slice(&o[50..1138]);
                "10_another_ml_kem_ciphertext"
            }
            11 if !plain.is_empty() => {
                let end = s.len() - 16;
                flip(&mut rng, &mut s[1138..end]);
                "11_a_bit_of_the_body"
            }
            12 => {
                let at = s.len() - 16;
                flip(&mut rng, &mut s[at..]);
                "12_a_bit_of_the_tag"
            }
            13 => {
                s.truncate(rng.upto(s.len() as u64 - 1) as usize);
                "13_cut_anywhere"
            }
            14 => {
                let edge = [0, 1, 49, 50, 51, 1137, 1138, 1139, 1153, 1154][rng.upto(9) as usize];
                s.truncate(edge);
                "14_cut_at_an_edge"
            }
            15 => {
                s.push(rng.u64() as u8);
                s.extend(rng.some(40));
                "15_longer"
            }
            16 => {
                if rng.one_in(2) || aad.is_empty() { aad.push(0) } else { flip(&mut rng, &mut aad) }
                "16_another_aad"
            }
            17 => {
                let v = scalar(&mut rng);
                k[..48].copy_from_slice(&v);
                "17_another_scalar"
            }
            18 => {
                flip(&mut rng, &mut k[48..80]);
                "18_another_d"
            }
            // z is only used when the ciphertext is bad: it still opens.
            19 => {
                flip(&mut rng, &mut k[80..]);
                "19_another_z"
            }
            20 => {
                flip(&mut rng, &mut k[80..]);
                flip(&mut rng, &mut s[50..1138]);
                "20_another_z_and_ml_kem_ciphertext"
            }
            21 => {
                let v = no_scalar(&mut rng);
                k[..48].copy_from_slice(&v);
                "21_no_scalar"
            }
            22 => {
                s = rng.some(1300);
                if !s.is_empty() && rng.one_in(2) { s[0] = 3 }
                "22_random_bytes"
            }
            23 => {
                let o = another(&mut rng);
                s.splice(1138.., o[1138..].iter().copied());
                "23_another_seals_body"
            }
            24 => {
                for _ in 0..2 + rng.upto(4) { flip(&mut rng, &mut s) }
                "24_several"
            }
            _ => {
                s[0] = 2;
                s[1] = 9;
                if rng.one_in(2) { s.truncate(700) }
                "25_version_and_point"
            }
        };
        let (b, r) = (blood::open(&k, &aad, &s), rust::open(&k, &aad, &s));
        run.count(format!("{name}:{}", label(&r)));
        run.same(i, name, &b, &r);
    }
    run.done();
}

// ---------------------------------------------------------- made by hand

fn hmac(key: &[u8], parts: &[&[u8]]) -> Vec<u8> {
    use sha2::{Digest, Sha256};
    let mut k = [0u8; 64];
    k[..key.len()].copy_from_slice(key);
    let mut inner = Sha256::new().chain_update(k.map(|b| b ^ 0x36));
    for p in parts { inner.update(p) }
    Sha256::new().chain_update(k.map(|b| b ^ 0x5c)).chain_update(inner.finalize()).finalize().to_vec()
}

/// A sealed blob put together here from its parts, by the layout and the
/// combiner written at the top of seal3.rs: whatever `ct`, `ss` and form of
/// the ephemeral point (`sent`; `bound` is what goes into the key).
fn by_hand(pk: &[u8], r: &[u8], sent: &[u8], bound: &[u8], ct: &[u8], ss: &[u8], aad: &[u8], plain: &[u8]) -> Vec<u8> {
    use chacha20poly1305::aead::{Aead, KeyInit, Payload};
    use p384::elliptic_curve::{ff::PrimeField, sec1::ToSec1Point};
    use sha2::{Digest, Sha256};
    let r = p384::Scalar::from_repr(<[u8; 48]>::try_from(r).unwrap().into()).unwrap();
    let to = p384::PublicKey::from_sec1_bytes(&pk[..EC]).unwrap();
    let z = p384::PublicKey::from_affine((to.to_projective() * r).to_affine()).unwrap();
    let prk = hmac(&[0; 32], &[z.to_sec1_point(true).as_bytes(), ss]);
    let key = hmac(&prk, &[b"vulti/seal/v3", bound, ct, &pk[..EC], &Sha256::digest(&pk[EC..]), &[1]]);
    let body = chacha20poly1305::ChaCha20Poly1305::new(key.as_slice().into())
        .encrypt(&Default::default(), Payload { msg: plain, aad })
        .unwrap();
    [&[3], sent, ct, &body].concat()
}

/// Seals whose parts no honest sealer puts together, but whose tag is right
/// (or right for a port that forgot something). A damaged ML-KEM ciphertext
/// under the secret libcrux decapsulates it to OPENS: this is how the value
/// of the implicit rejection is compared, which `mutated_blobs` cannot see.
#[test]
fn made_by_hand() {
    use libcrux_ml_kem::mlkem768::{self, MlKem768Ciphertext, MlKem768PublicKey};
    const KINDS: u64 = 7;
    let mut run = Run::new("made_by_hand", 0x06, 42_000);
    for i in run.cases.clone() {
        let mut rng = run.rng(i);
        let k = parts(&mut rng);
        let pk = rust::public(&k, false).unwrap();
        let (r, m) = (scalar(&mut rng), rng.bytes(32));
        let (plain, aad) = (rng.some(80), rng.some(24));
        let honest = rust::seal(&pk, &aad, &plain, &[&r[..], &m].concat()).0.unwrap();
        let eph = honest[1..50].to_vec();
        let kem: [u8; EK] = pk[EC..].try_into().unwrap();
        let (ct, ss) = mlkem768::encapsulate(&MlKem768PublicKey::from(kem), m.try_into().unwrap());
        let ct = ct.as_slice().to_vec();
        let mut bad = ct.clone();
        // Half of them one bit: most often it decrypts to the same m still.
        if rng.one_in(2) { flip(&mut rng, &mut bad) } else { bad = rng.bytes(CT) }
        let pair = mlkem768::generate_key_pair(k[48..].try_into().unwrap());
        let rejection = mlkem768::decapsulate(pair.private_key(), &MlKem768Ciphertext::from(<[u8; CT]>::try_from(&bad[..]).unwrap()));
        let compact = [&[5], &eph[1..]].concat();
        let make = |sent: &[u8], bound: &[u8], ct: &[u8], ss: &[u8]| by_hand(&pk, &r, sent, bound, ct, ss, &aad, &plain);
        let (name, opens, s) = match i % KINDS {
            0 => {
                let s = make(&eph, &eph, &ct, &ss);
                run.must(i, "by hand as Rust seals", s == honest);
                ("0_honest", Some(true), s)
            }
            1 => ("1_bad_ciphertext_under_its_rejection_secret", Some(true), make(&eph, &eph, &bad, &rejection)),
            2 => ("2_bad_ciphertext_under_the_real_secret", Some(false), make(&eph, &eph, &bad, &ss)),
            // The point's other encoding. Its parity is lost, so it is the
            // same point in half of the cases.
            3 => ("3_compact_ephemeral_bound_as_sent", None, make(&compact, &compact, &ct, &ss)),
            4 => ("4_compact_ephemeral_bound_as_written_again", Some(false), make(&compact, &eph, &ct, &ss)),
            5 => ("5_no_ml_kem_secret", Some(false), make(&eph, &eph, &ct, &[0; 32])),
            _ => ("6_no_ciphertext_bound", Some(false), {
                let mut s = make(&eph, &eph, &[0; CT], &ss);
                s[50..1138].copy_from_slice(&ct);
                s
            }),
        };
        let (b, r) = (blood::open(&k, &aad, &s), rust::open(&k, &aad, &s));
        run.count(format!("{name}:{}", label(&r)));
        if let Some(opens) = opens { run.must(i, "what Rust says of it", r.is_ok() == opens) }
        run.same(i, name, &b, &r);
    }
    run.done();
}
