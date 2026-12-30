//! What the public entries do with inputs no honest party makes: verification
//! keys, signing keys and signatures of any bytes. power2round, decompose and
//! use_hint are written for residues in [0, q) and for hints of 0 or 1, and
//! differ from libcrux outside that: here is that no input takes them there.
//! `guards.sh` runs all of this on a copy of the port that stops when one of them
//! is called outside its domain.

use std::collections::BTreeMap;
use vd_mldsa::{blood, count, params, plain, rust, Params, Rng, Tally, MALFORMED_HINT, MISMATCH, OK, Q, REJECTION, Z_BOUND};

fn keypair(p: &Params, seed: [u8; 32]) -> (Vec<u8>, Vec<u8>) {
    let (mut pk, mut sk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    rust::keygen(p, seed, &mut pk, &mut sk);
    (pk, sk)
}

/// Every residue, every hint: 8,380,417 values.
#[test]
fn rounding_is_right_on_all_of_its_domain() {
    let g2 = params().gamma2 as i64;
    let pack = |(hi, lo): (i64, i64)| Some((hi << 32) | (lo & 0xffff_ffff));
    let step = if count(100) < 100 { 97 } else { 1 };
    let (mut n, mut wrong) = (0u64, 0u64);
    for a in (0..Q).step_by(step) {
        let ok = blood::field(5, a, 0) == pack(plain::power2round(a))
            && blood::field(6, a, 0) == pack(plain::decompose(a, g2))
            && (0..2).all(|h| blood::field(8, a, h) == Some(plain::use_hint(h, a, g2)));
        wrong += !ok as u64;
        n += 1;
    }
    println!("{n} residues, {wrong} wrong");
    assert_eq!(wrong, 0);
}

/// A well-formed hint with any number of bits, up to OMEGA, anywhere.
fn any_hint(p: &Params, rng: &mut Rng, out: &mut [u8]) {
    out.fill(0);
    let total = if rng.upto(3) == 0 { p.omega } else { rng.upto(p.omega as u64) as usize };
    let mut ends: Vec<usize> = (0..p.k - 1).map(|_| rng.upto(total as u64) as usize).collect();
    ends.push(total);
    ends.sort_unstable();
    let mut start = 0;
    for (row, &end) in ends.iter().enumerate() {
        let mut set = std::collections::BTreeSet::new();
        while set.len() < end - start {
            set.insert(rng.upto(255) as u8);
        }
        for (i, v) in set.into_iter().enumerate() {
            out[start + i] = v;
        }
        out[p.omega + row] = end as u8;
        start = end;
    }
}

#[test]
fn verification_with_any_key_and_signature() {
    let p = params();
    let n = count(100_000);
    let mut t = Tally::default();
    let mut codes = BTreeMap::<i32, usize>::new();
    let (z_at, h_at) = (p.ctilde_len, p.hint_at());
    for i in 0..n {
        let mut rng = Rng::for_case(0x6d6c_6473_615f_0021, i as u64);
        let (mut pk, sk) = keypair(&p, rng.arr32());
        let msg = rng.bytes(32);
        let mut sig = vec![0u8; p.sig_len];
        assert_eq!(rust::sign(&p, &sk, &msg, b"", rng.arr32(), &mut sig), OK);
        // The key: t1 of any bytes, its largest, zero, or all of it random.
        match i % 5 {
            0 => rng.fill(&mut pk[32..]),
            1 => pk[32..].fill(0xff),
            2 => pk[32..].fill(0),
            3 => rng.fill(&mut pk),
            _ => {}
        }
        // The signature: z of any allowed or any at all value, any hint, any c~.
        match rng.upto(5) {
            0 => {}
            1 => any_hint(&p, &mut rng, &mut sig[h_at..]),
            2 => {
                // z at the ends of what is allowed: gamma1 - beta - 1 and its negative.
                let edge = |neg: bool| -> u32 {
                    let (g1, b) = (1u32 << p.gamma1_bits, p.beta() as u32);
                    if neg { 2 * g1 - b - 1 } else { b + 1 }
                };
                let zb = p.z_bits();
                sig[z_at..h_at].fill(0);
                for c in 0..p.l * 256 {
                    let v = edge(rng.upto(1) == 0);
                    for b in 0..zb {
                        let at = c * zb + b;
                        sig[z_at + at / 8] |= (((v >> b) & 1) as u8) << (at % 8);
                    }
                }
                any_hint(&p, &mut rng, &mut sig[h_at..]);
            }
            3 => rng.fill(&mut sig[z_at..h_at]),
            4 => rng.fill(&mut sig[..z_at]),
            _ => rng.fill(&mut sig),
        }
        let (b, r) = (blood::verify(&pk, &msg, b"", &sig), rust::verify(&p, &pk, &msg, b"", &sig));
        t.is(i, "verdict", b == r);
        *codes.entry(r).or_default() += 1;
    }
    println!("libcrux's answers by code: {codes:?}");
    if n >= 1000 {
        for c in [OK, MALFORMED_HINT, Z_BOUND, MISMATCH] {
            assert!(codes.get(&c).copied().unwrap_or(0) > 0, "no case with result {c}");
        }
    }
    t.finish("any key, any signature", n);
}

/// A signing key of any bytes: s1 and s2 outside [-eta, eta], any t0, any seed.
/// The signature is the same bytes, or the same refusal.
#[test]
fn signing_with_any_key() {
    let p = params();
    let n = count(20_000);
    let mut t = Tally::default();
    let mut codes = BTreeMap::<(&'static str, i32), usize>::new();
    let eta_len = 32 * if p.eta == 4 { 4 } else { 3 };
    let (s2_at, t0_at) = (128 + p.l * eta_len, 128 + (p.l + p.k) * eta_len);
    for i in 0..n {
        let mut rng = Rng::for_case(0x6d6c_6473_615f_0022, i as u64);
        let (_, mut sk) = keypair(&p, rng.arr32());
        // Keys of large secrets run into the end of the attempts: few of those.
        let what = match i % 64 {
            0 => {
                rng.fill(&mut sk);
                "all of it random"
            }
            1 => {
                sk[128..t0_at].fill(0xff);
                "s1, s2 at -11"
            }
            2 => {
                rng.fill(&mut sk[s2_at..t0_at]);
                "s2 random"
            }
            3 => {
                sk[t0_at..].fill(0);
                "t0 at 4096"
            }
            4 => {
                sk[t0_at..].fill(0xff);
                "t0 at -4095"
            }
            x if x % 3 == 0 => {
                rng.fill(&mut sk[t0_at..]);
                "t0 random"
            }
            x if x % 3 == 1 => {
                // One secret coefficient or two of any nibble.
                let at = 128 + rng.upto((t0_at - 129) as u64) as usize;
                sk[at] = rng.upto(255) as u8;
                "one byte of s1, s2"
            }
            _ => {
                rng.fill(&mut sk[..128]);
                "the seeds random"
            }
        };
        let (msg, rnd) = (rng.bytes(32), rng.arr32());
        let (mut b, mut r) = (vec![0x5au8; p.sig_len], vec![0x5au8; p.sig_len]);
        let bc = blood::sign(&sk, &msg, b"", &rnd, &mut b);
        let rc = rust::sign(&p, &sk, &msg, b"", rnd, &mut r);
        t.is(i, what, bc == rc);
        if rc == OK {
            t.same(i, what, &b, &r);
        }
        assert!(rc == OK || rc == REJECTION);
        *codes.entry((what, rc)).or_default() += 1;
    }
    println!("libcrux's answers: {codes:?}");
    t.finish("any signing key", n);
}
