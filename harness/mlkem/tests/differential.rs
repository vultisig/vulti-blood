//! Blood ML-KEM-768 against libcrux-ml-kem, byte for byte.
//!
//! Counts come from `MLKEM_N` (default 100,000). Each test draws from a
//! fixed seed, so a failure names an iteration that replays. A mismatch is
//! recorded (iteration and field, never the bytes) and the test goes on to
//! the end, then fails with the count and the first few.

use vb_mlkem::reference::Flavor;
use vb_mlkem::{blood, count, reference, Rng, CT_LEN, DK_LEN, EK_LEN, Q};

#[derive(Default)]
struct Tally {
    checks: u64,
    mismatches: u64,
    first: Vec<String>,
}

impl Tally {
    fn same(&mut self, at: usize, field: &str, a: &[u8], b: &[u8]) {
        self.is(at, field, a == b)
    }
    fn is(&mut self, at: usize, field: &str, ok: bool) {
        self.checks += 1;
        if !ok {
            self.mismatches += 1;
            if self.first.len() < 20 {
                self.first.push(format!("iteration {at}: {field}"));
            }
        }
    }
    fn finish(self, name: &str, iterations: usize) {
        println!("{name}: iterations={iterations} comparisons={} mismatches={}", self.checks, self.mismatches);
        assert!(self.mismatches == 0, "{name}: {} mismatches, first: {:#?}", self.mismatches, self.first);
    }
}

#[test]
fn built_for_ml_kem_768() {
    assert_eq!(blood::sizes(), [3, EK_LEN as u32, DK_LEN as u32, CT_LEN as u32]);
}

/// Key generation from a 64-byte seed and encapsulation with 32 bytes of
/// randomness: ek, dk, ct and ss identical; decapsulation across the two.
#[test]
fn random_seeds_agree() {
    let n = count(100_000);
    let mut rng = Rng::new(0x6d6c_6b65_6d5f_0001);
    let mut t = Tally::default();
    for i in 0..n {
        // The first few are fixed patterns, the rest random.
        let (seed, m): ([u8; 64], [u8; 32]) = match i {
            0 => ([0u8; 64], [0u8; 32]),
            1 => ([0xffu8; 64], [0xffu8; 32]),
            2 => ([0u8; 64], [0xffu8; 32]),
            3 => (std::array::from_fn(|j| j as u8), std::array::from_fn(|j| (255 - j) as u8)),
            _ => (rng.bytes(), rng.bytes()),
        };
        let (bek, bdk) = blood::keygen(&seed);
        let (rek, rdk) = reference::keygen(Flavor::Multiplexed, &seed);
        t.same(i, "ek", &bek, &rek);
        t.same(i, "dk", &bdk, &rdk);

        let (bct, bss) = blood::encaps(&bek, &m).expect("a generated key is valid");
        let (rct, rss) = reference::encaps(Flavor::Multiplexed, &rek, &m);
        t.same(i, "ct", &bct, &rct);
        t.same(i, "ss", &bss, &rss);

        // Each decapsulates what the other made, with the other's key.
        let b_of_r = blood::decaps(&rdk, &rct).expect("a generated key is valid");
        let r_of_b = reference::decaps(Flavor::Multiplexed, &bdk, &bct);
        t.same(i, "ss: Blood decapsulating libcrux's ciphertext", &b_of_r, &rss);
        t.same(i, "ss: libcrux decapsulating Blood's ciphertext", &r_of_b, &bss);
        t.same(i, "ss: Blood decapsulating its own", &blood::decaps(&bdk, &bct).unwrap(), &bss);

        t.is(i, "ek accepted by Blood", blood::check_ek(&bek));
        t.is(i, "dk accepted by Blood", blood::check_dk(&bdk));

        // libcrux's portable code too, on one iteration in eight.
        if i % 8 == 0 {
            let (pek, pdk) = reference::keygen(Flavor::Portable, &seed);
            t.same(i, "ek (portable)", &bek, &pek);
            t.same(i, "dk (portable)", &bdk, &pdk);
            let (pct, pss) = reference::encaps(Flavor::Portable, &pek, &m);
            t.same(i, "ct (portable)", &bct, &pct);
            t.same(i, "ss (portable)", &bss, &pss);
            t.same(i, "ss decaps (portable)", &reference::decaps(Flavor::Portable, &bdk, &bct), &bss);
        }
    }
    t.finish("random_seeds_agree", n);
}

/// Damaged ciphertexts: both give the same implicit-rejection secret, which
/// is J(z || c) and not the real secret. No error, no trap.
#[test]
fn damaged_ciphertexts_give_the_same_rejection_secret() {
    let n = count(100_000);
    let mut rng = Rng::new(0x6d6c_6b65_6d5f_0002);
    let mut t = Tally::default();
    let mut kinds = [0u64; 5];
    let mut key = None;
    for i in 0..n {
        // A new key pair and ciphertext every 16 iterations.
        if i % 16 == 0 {
            let seed: [u8; 64] = rng.bytes();
            let m: [u8; 32] = rng.bytes();
            let (ek, dk) = reference::keygen(Flavor::Multiplexed, &seed);
            let (ct, ss) = reference::encaps(Flavor::Multiplexed, &ek, &m);
            key = Some((dk, ct, ss));
        }
        let (dk, good_ct, good_ss) = key.as_ref().unwrap();
        let mut ct = *good_ct;
        let kind = i % 5;
        kinds[kind] += 1;
        match kind {
            // One bit.
            0 => ct[rng.below(CT_LEN)] ^= 1 << rng.below(8),
            // Two to sixteen bits.
            1 => {
                for _ in 0..2 + rng.below(15) {
                    ct[rng.below(CT_LEN)] ^= 1 << rng.below(8);
                }
            }
            // Every byte random.
            2 => rng.fill(&mut ct),
            // A random run of random bytes.
            3 => {
                let a = rng.below(CT_LEN);
                let b = a + 1 + rng.below(CT_LEN - a);
                rng.fill(&mut ct[a..b]);
            }
            // One byte replaced by a constant.
            _ => {
                let at = rng.below(CT_LEN);
                ct[at] = [0x00, 0xff, 0x80, 0x01][rng.below(4)];
            }
        }
        if ct == *good_ct {
            // The damage was a no-op (a run or constant equal to the original).
            ct[0] ^= 1;
        }
        let b = blood::decaps(dk, &ct).expect("no error for a damaged ciphertext");
        let r = reference::decaps(Flavor::Multiplexed, dk, &ct);
        t.same(i, "rejection secret", &b, &r);
        t.same(i, "rejection secret is J(z || c)", &b, &reference::rejection(dk, &ct));
        t.is(i, "not the real secret", b != *good_ss);
        t.same(i, "deterministic", &b, &blood::decaps_internal(dk, &ct));
    }
    println!("damage kinds (one bit, several bits, all random, random run, constant byte): {kinds:?}");
    t.finish("damaged_ciphertexts_give_the_same_rejection_secret", n);
}

fn set_coefficient(ek: &mut [u8; EK_LEN], at: usize, v: u16) {
    let o = (at / 2) * 3;
    if at % 2 == 0 {
        ek[o] = v as u8;
        ek[o + 1] = (ek[o + 1] & 0xf0) | (v >> 8) as u8;
    } else {
        ek[o + 1] = (ek[o + 1] & 0x0f) | ((v & 15) << 4) as u8;
        ek[o + 2] = (v >> 4) as u8;
    }
}
fn coefficient(ek: &[u8; EK_LEN], at: usize) -> u16 {
    let o = (at / 2) * 3;
    if at % 2 == 0 {
        ek[o] as u16 | ((ek[o + 1] as u16 & 15) << 8)
    } else {
        (ek[o + 1] as u16 >> 4) | ((ek[o + 2] as u16) << 4)
    }
}

/// Encapsulation keys with a coefficient of q or more: both refuse. And the
/// two always give the same verdict, on valid keys and random bytes too.
#[test]
fn malformed_encapsulation_keys_are_refused_by_both() {
    let n = count(100_000);
    let mut rng = Rng::new(0x6d6c_6b65_6d5f_0003);
    let mut t = Tally::default();
    let (mut refused, mut accepted) = (0u64, 0u64);
    let mut base = [0u8; EK_LEN];
    for i in 0..n {
        if i % 64 == 0 {
            base = reference::keygen(Flavor::Multiplexed, &rng.bytes()).0;
        }
        let mut ek = base;
        let expect_valid;
        match i % 8 {
            // One coefficient out of range: q, q + 1, 4095, or random in [q, 4095];
            // the first and the last coefficient included.
            0..=3 => {
                let at = match rng.below(8) {
                    0 => 0,
                    1 => 767,
                    _ => rng.below(768),
                };
                let v = match i % 4 {
                    0 => Q,
                    1 => Q + 1,
                    2 => 4095,
                    _ => Q + rng.below(4096 - Q as usize) as u16,
                };
                set_coefficient(&mut ek, at, v);
                assert_eq!(coefficient(&ek, at), v);
                expect_valid = Some(false);
            }
            // Several out of range.
            4 => {
                for _ in 0..2 + rng.below(30) {
                    set_coefficient(&mut ek, rng.below(768), Q + rng.below(4096 - Q as usize) as u16);
                }
                expect_valid = Some(false);
            }
            // The largest valid coefficient, q - 1: still a valid key.
            5 => {
                set_coefficient(&mut ek, rng.below(768), Q - 1);
                expect_valid = Some(true);
            }
            // Only rho changed: still valid.
            6 => {
                rng.fill(&mut ek[1152..]);
                expect_valid = Some(true);
            }
            // Random bytes: whatever it is, the same verdict from both.
            _ => {
                rng.fill(&mut ek);
                expect_valid = None;
            }
        }
        let b = blood::check_ek(&ek);
        let r = reference::check_ek(Flavor::Multiplexed, &ek);
        t.is(i, "same verdict on the encapsulation key", b == r);
        if let Some(v) = expect_valid {
            t.is(i, "Blood's verdict is the expected one", b == v);
            t.is(i, "libcrux's verdict is the expected one", r == v);
        }
        if i % 8 == 0 {
            t.is(i, "same verdict (portable)", b == reference::check_ek(Flavor::Portable, &ek));
        }
        // Blood's encapsulation refuses exactly the keys the check refuses.
        let m: [u8; 32] = rng.bytes();
        match blood::encaps(&ek, &m) {
            Err(blood::Refused::EncapsKey) => {
                refused += 1;
                t.is(i, "encaps refused a key the check refused", !b);
            }
            Ok((ct, ss)) => {
                accepted += 1;
                t.is(i, "encaps accepted a key the check accepted", b);
                // An accepted key, even one never generated: same ct and ss.
                let (rct, rss) = reference::encaps(Flavor::Multiplexed, &ek, &m);
                t.same(i, "ct for an accepted key", &ct, &rct);
                t.same(i, "ss for an accepted key", &ss, &rss);
            }
            Err(other) => panic!("iteration {i}: {other:?}"),
        }
    }
    println!("encapsulation keys: refused={refused} accepted={accepted}");
    assert!(refused as usize >= n / 2 && accepted as usize >= n / 5);
    t.finish("malformed_encapsulation_keys_are_refused_by_both", n);
}

/// Every 12-bit value at every place of the key: `check_ek` compares each
/// coefficient with q, libcrux decodes, reduces, encodes again and compares.
/// 3,145,728 keys (a part of the values when MLKEM_N is small).
#[test]
fn every_coefficient_value_at_every_place() {
    let step = if count(100_000) < 100_000 { 61 } else { 1 };
    let mut rng = Rng::new(0x6d6c_6b65_6d5f_0008);
    let base = reference::keygen(Flavor::Multiplexed, &rng.bytes()).0;
    let mut t = Tally::default();
    for at in 0..768 {
        let mut ek = base;
        for v in (at as u16 % step as u16..4096).step_by(step).chain([Q - 1, Q, 4095]) {
            set_coefficient(&mut ek, at, v);
            let b = blood::check_ek(&ek);
            t.is(at, "verdict", b == (v < Q) && b == reference::check_ek(Flavor::Multiplexed, &ek));
            t.is(at, "verdict (portable)", b == reference::check_ek(Flavor::Portable, &ek));
        }
    }
    t.finish("every_coefficient_value_at_every_place", 768);
}

/// The decapsulation key's hash check: the same verdict as libcrux's
/// `validate_private_key`, and Blood's checked decapsulation refuses.
#[test]
fn decapsulation_key_check_agrees() {
    let n = count(100_000) / 10;
    let mut rng = Rng::new(0x6d6c_6b65_6d5f_0004);
    let mut t = Tally::default();
    let (mut refused, mut accepted) = (0u64, 0u64);
    let mut base = None;
    for i in 0..n {
        if i % 32 == 0 {
            let (ek, dk) = reference::keygen(Flavor::Multiplexed, &rng.bytes());
            let (ct, _) = reference::encaps(Flavor::Multiplexed, &ek, &rng.bytes());
            base = Some((dk, ct));
        }
        let (dk0, ct) = base.as_ref().unwrap();
        let mut dk = *dk0;
        // Where the damage goes: s, the embedded ek, the stored hash, z, or nowhere.
        let (lo, hi) = match i % 5 {
            0 => (0, 1152),
            1 => (1152, 2336),
            2 => (2336, 2368),
            3 => (2368, 2400),
            _ => (0, 0),
        };
        if hi > lo {
            dk[lo + rng.below(hi - lo)] ^= 1 << rng.below(8);
        }
        let b = blood::check_dk(&dk);
        let r = reference::check_dk(&dk, ct);
        t.is(i, "same verdict on the decapsulation key", b == r);
        t.is(i, "refused exactly when ek or its hash was damaged", b == !matches!(i % 5, 1 | 2));
        match blood::decaps(&dk, ct) {
            Err(blood::Refused::DecapsKey) => {
                refused += 1;
                t.is(i, "decaps refused a key the check refused", !b);
            }
            Ok(ss) => {
                accepted += 1;
                t.is(i, "decaps accepted a key the check accepted", b);
                t.same(i, "ss with an accepted key", &ss, &reference::decaps(Flavor::Multiplexed, &dk, ct));
            }
            Err(other) => panic!("iteration {i}: {other:?}"),
        }
    }
    println!("decapsulation keys: refused={refused} accepted={accepted}");
    t.finish("decapsulation_key_check_agrees", n);
}

/// Outside FIPS 203's promises, kept apart: a decapsulation key that was
/// never generated (random bytes, so secret coefficients up to 4095 and a
/// wrong hash) through the unchecked decapsulation of both. Agreement here
/// means the arithmetic is the same modulo q even off the expected ranges.
#[test]
fn unchecked_decapsulation_agrees_on_arbitrary_keys() {
    let n = count(100_000) / 10;
    let mut rng = Rng::new(0x6d6c_6b65_6d5f_0005);
    let mut t = Tally::default();
    for i in 0..n {
        let mut dk = [0u8; DK_LEN];
        let mut ct = [0u8; CT_LEN];
        match i % 3 {
            // Everything random.
            0 => rng.fill(&mut dk),
            // A real key with random s (keeps a valid ek, so re-encryption is meaningful).
            1 => {
                dk = reference::keygen(Flavor::Multiplexed, &rng.bytes()).1;
                rng.fill(&mut dk[..1152]);
            }
            // Every 12-bit secret coefficient at its maximum, 4095.
            _ => {
                dk = reference::keygen(Flavor::Multiplexed, &rng.bytes()).1;
                dk[..1152].fill(0xff);
            }
        }
        rng.fill(&mut ct);
        let b = blood::decaps_internal(&dk, &ct);
        t.same(i, "ss (multiplexed)", &b, &reference::decaps(Flavor::Multiplexed, &dk, &ct));
        t.same(i, "ss (portable)", &b, &reference::decaps(Flavor::Portable, &dk, &ct));
    }
    t.finish("unchecked_decapsulation_agrees_on_arbitrary_keys", n);
}

#[test]
fn wrong_lengths_are_refused() {
    use blood::Refused::Length;
    let seed = [7u8; 64];
    let (ek, dk) = blood::keygen(&seed);
    let (ct, _) = blood::encaps(&ek, &[1u8; 32]).unwrap();
    let mut ss = [0u8; 32];
    let mut out_ek = [0u8; EK_LEN + 1];
    let mut out_dk = [0u8; DK_LEN + 1];
    let mut out_ct = [0u8; CT_LEN + 1];
    for bad in [0usize, 1, 32, 63, 65] {
        assert_eq!(blood::keygen_into(&[0u8; 65][..bad], &mut out_ek[..EK_LEN], &mut out_dk[..DK_LEN]), Err(Length));
    }
    assert_eq!(blood::keygen_into(&seed, &mut out_ek[..EK_LEN - 1], &mut out_dk[..DK_LEN]), Err(Length));
    assert_eq!(blood::keygen_into(&seed, &mut out_ek[..EK_LEN + 1], &mut out_dk[..DK_LEN]), Err(Length));
    assert_eq!(blood::keygen_into(&seed, &mut out_ek[..EK_LEN], &mut out_dk[..DK_LEN + 1]), Err(Length));
    assert_eq!(blood::keygen_into(&seed, &mut out_ek[..EK_LEN], &mut out_dk[..0]), Err(Length));
    for bad in [0usize, EK_LEN - 1] {
        assert!(!blood::check_ek(&ek[..bad]));
        assert_eq!(blood::encaps_into(&ek[..bad], &[1u8; 32], &mut out_ct[..CT_LEN], &mut ss), Err(Length));
    }
    assert!(!blood::check_ek(&out_ek));
    assert_eq!(blood::encaps_into(&ek, &[1u8; 31], &mut out_ct[..CT_LEN], &mut ss), Err(Length));
    assert_eq!(blood::encaps_into(&ek, &[1u8; 33], &mut out_ct[..CT_LEN], &mut ss), Err(Length));
    assert_eq!(blood::encaps_into(&ek, &[1u8; 32], &mut out_ct[..CT_LEN - 1], &mut ss), Err(Length));
    assert_eq!(blood::encaps_into(&ek, &[1u8; 32], &mut out_ct[..CT_LEN], &mut ss[..31]), Err(Length));
    for bad in [0usize, DK_LEN - 1] {
        assert!(!blood::check_dk(&dk[..bad]));
        assert_eq!(blood::decaps_into(&dk[..bad], &ct, &mut ss), Err(Length));
    }
    assert_eq!(blood::decaps_into(&dk, &ct[..CT_LEN - 1], &mut ss), Err(Length));
    assert_eq!(blood::decaps_into(&dk, &out_ct, &mut ss), Err(Length));
    assert_eq!(blood::decaps_into(&dk, &ct, &mut ss[..31]), Err(Length));
    // Nothing was written by the refused calls.
    assert_eq!(ss, [0u8; 32]);
    assert!(out_ek.iter().chain(&out_dk).chain(&out_ct).all(|&b| b == 0));
}
