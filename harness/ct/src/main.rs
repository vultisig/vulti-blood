//! What the compiled primitives do with secrets, looked at while they run.
//! The method, `paint`, `left_by` and `request` are harness/shares's
//! (src/bin/secrets.rs); the operations are those of one port, chosen by the
//! feature.
//!
//!   secrets list
//!   secrets taint <blood|rust> <operation>    under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them.
//!   secrets plain <blood|rust> <operation>    the same call, nothing marked
//!   secrets residue
//!       Each operation over a stretch of stack filled with a pattern, then a
//!       search there for its secrets.
//!
//!   secrets speed [part of a name]
//!       Blood against Rust for every operation, over 64 sets of inputs.
//!   secrets speed-one-input [part of a name]
//!       The same with one set repeated, which flatters code that branches on
//!       its input.
//!
//! Prints names, counts and offsets, never a secret.

use std::hint::black_box;
use std::ops::Range;

type Bufs = [Vec<u8>];

/// One public call: its inputs, which bytes of them are secret, and the
/// secrets (given and computed on the way) to look for afterwards.
struct Op {
    name: &'static str,
    bufs: Vec<Vec<u8>>,
    secret: Vec<(usize, Range<usize>)>,
    needles: Vec<(&'static str, Vec<u8>)>,
    call: fn(&str, &Bufs) -> i64,
}

/// A fixed stream of test bytes (splitmix64); not a secret.
struct Seq(u64);
impl Seq {
    fn bytes(&mut self, n: usize) -> Vec<u8> {
        (0..n)
            .map(|_| {
                self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
                let z = (self.0 ^ (self.0 >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
                (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb) as u8 ^ (z >> 56) as u8
            })
            .collect()
    }
}

/// Keeps an answer from being optimised away; its value is not looked at.
#[allow(dead_code)]
fn done<T>(x: T) -> i64 {
    black_box(&x);
    1
}

macro_rules! side {
    ($s:expr, $b:expr, $r:expr) => {
        if $s == "blood" { $b } else { $r }
    };
}

#[cfg(feature = "keys")]
mod port {
    use super::*;
    use vk_keys::{blood, rust};
    fn hex(b: &[u8]) -> Vec<u8> {
        b.iter().flat_map(|x| format!("{x:02x}").into_bytes()).collect()
    }
    pub fn ops(v: u64) -> Vec<Op> {
        let mut s = Seq(1 + (v << 32));
        let (key, shared, pass) = (s.bytes(32), s.bytes(32), s.bytes(40));
        let key_hex = hex(&key);
        let k: [u8; 32] = key[..].try_into().unwrap();
        let plain = s.bytes(300);
        let mut stream = rust::Stream::new(b"nonce");
        let mut sealed = vec![0u8; 340];
        rust::seal(&k, &mut stream, b"aad", &plain, &mut sealed);
        let derived = rust::hkdf32(&shared, b"info");
        let mut sealed_d = vec![0u8; 340];
        rust::seal(&derived, &mut stream, b"aad", &plain, &mut sealed_d);
        let long = s.bytes(5000);
        let mut short = vec![0u8; 60];
        rust::seal(&k, &mut stream, b"aad", &plain[..20], &mut short);
        let mut sealed_long = vec![0u8; 5040];
        rust::seal(&k, &mut stream, b"aad", &long, &mut sealed_long);
        let tag = rust::hmac(&key, b"data").to_vec();
        let mut wrong = tag.clone();
        wrong[31] ^= 1;
        let sub = rust::subkey(&k, &sealed[..24]).to_vec();
        let sub_d = rust::subkey(&derived, &sealed_d[..24]).to_vec();
        let prk = rust::hkdf_prk(&shared).to_vec();
        let kn = ("key", key.clone());
        let given = |n| ("plaintext, 32 bytes", { let v: &Vec<u8> = n; v[64..96].to_vec() });
        vec![
            Op { name: "hex_round", bufs: vec![key_hex.clone()], secret: vec![(0, 0..64)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::hex_round(&b[0], &mut [0; 64]), done(rust::hex_round(&b[0]))) },
            Op { name: "hmac", bufs: vec![key_hex.clone()], secret: vec![(0, 0..64)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::hmac(&b[0], b"data", &mut [0; 32]), done(rust::hmac(&rust::key_of(&b[0]), b"data"))) },
            Op { name: "hmac_verify", bufs: vec![key_hex.clone(), tag], secret: vec![(0, 0..64)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::hmac_verify(&b[0], b"data", &b[1]), done(rust::hmac_verify(&rust::key_of(&b[0]), b"data", &b[1]))) },
            Op { name: "hmac_verify_wrong", bufs: vec![key_hex.clone(), wrong], secret: vec![(0, 0..64)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::hmac_verify(&b[0], b"data", &b[1]), done(rust::hmac_verify(&rust::key_of(&b[0]), b"data", &b[1]))) },
            Op { name: "same", bufs: vec![key_hex.clone(), hex(&shared)], secret: vec![(0, 0..64), (1, 0..64)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::same(&b[0], &b[1]), done(rust::key_of(&b[0]))) },
            Op { name: "seal", bufs: vec![key_hex.clone(), plain.clone()], secret: vec![(0, 0..64), (1, 0..300)], needles: vec![kn.clone(), given(&plain)],
                call: |s, b| side!(s, blood::seal(&b[0], b"aad", &b[1], &mut [0; 340]),
                    done(rust::seal(&rust::key_of(&b[0]), &mut rust::Stream::new(b"nonce"), b"aad", &b[1], &mut [0; 340]))) },
            Op { name: "open", bufs: vec![key_hex.clone(), sealed.clone()], secret: vec![(0, 0..64)], needles: vec![kn.clone(), ("XChaCha20 subkey", sub), given(&plain)],
                call: |s, b| side!(s, blood::open(&b[0], b"aad", &b[1], &mut [0; 300]), rust::open(&rust::key_of(&b[0]), b"aad", &b[1], &mut [0; 300])) },
            Op { name: "hkdf_tag", bufs: vec![shared.clone()], secret: vec![(0, 0..32)], needles: vec![("shared secret", shared.clone()), ("HKDF middle key", prk.clone())],
                call: |s, b| side!(s, blood::hkdf_tag(&b[0], b"info", &mut [0; 32]), done(rust::hkdf32(&b[0], b"info"))) },
            Op { name: "hkdf_key_hmac", bufs: vec![shared.clone()], secret: vec![(0, 0..32)], needles: vec![("shared secret", shared.clone()), ("HKDF middle key", prk.clone()), ("derived key", derived.to_vec())],
                call: |s, b| side!(s, blood::hkdf_key_hmac(&b[0], b"info", b"data", &mut [0; 32]), done(rust::hmac(&rust::hkdf32(&b[0], b"info"), b"data"))) },
            Op { name: "hkdf_key_open", bufs: vec![shared.clone(), sealed_d], secret: vec![(0, 0..32)], needles: vec![("shared secret", shared.clone()), ("HKDF middle key", prk), ("derived key", derived.to_vec()), ("XChaCha20 subkey", sub_d)],
                call: |s, b| side!(s, blood::hkdf_key_open(&b[0], b"info", b"aad", &b[1], &mut [0; 300]), rust::open(&rust::hkdf32(&b[0], b"info"), b"aad", &b[1], &mut [0; 300])) },
            Op { name: "pbkdf2", bufs: vec![pass.clone()], secret: vec![(0, 0..40)], needles: vec![("passphrase", pass.clone()), ("result", rust::pbkdf2(&pass, b"salt salt salt s", 50).to_vec())],
                call: |s, b| side!(s, blood::pbkdf2(&b[0], b"salt salt salt s", 50, &mut [0; 32]), done(rust::pbkdf2(&b[0], b"salt salt salt s", 50))) },
            Op { name: "sha256", bufs: vec![plain.clone()], secret: vec![(0, 0..300)], needles: vec![given(&plain)],
                call: |s, b| side!(s, blood::sha256(&b[0], 100, &mut [0; 32]), done(rust::sha256_parts(&b[0], 100))) },
            // The same calls at the lengths where std takes other code.
            Op { name: "seal_short", bufs: vec![key_hex.clone(), plain[..20].to_vec()], secret: vec![(0, 0..64), (1, 0..20)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::seal(&b[0], b"aad", &b[1], &mut [0; 60]),
                    done(rust::seal(&rust::key_of(&b[0]), &mut rust::Stream::new(b"nonce"), b"aad", &b[1], &mut [0; 60]))) },
            Op { name: "open_short", bufs: vec![key_hex.clone(), short], secret: vec![(0, 0..64)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::open(&b[0], b"aad", &b[1], &mut [0; 20]), rust::open(&rust::key_of(&b[0]), b"aad", &b[1], &mut [0; 20])) },
            Op { name: "seal_long", bufs: vec![key_hex.clone(), long.clone()], secret: vec![(0, 0..64), (1, 0..5000)], needles: vec![kn.clone()],
                call: |s, b| side!(s, blood::seal(&b[0], &[7; 700], &b[1], &mut vec![0; 5040]),
                    done(rust::seal(&rust::key_of(&b[0]), &mut rust::Stream::new(b"nonce"), &[7; 700], &b[1], &mut vec![0; 5040]))) },
            Op { name: "open_long", bufs: vec![key_hex.clone(), sealed_long], secret: vec![(0, 0..64)], needles: vec![kn],
                call: |s, b| side!(s, blood::open(&b[0], b"aad", &b[1], &mut vec![0; 5000]), rust::open(&rust::key_of(&b[0]), b"aad", &b[1], &mut vec![0; 5000])) },
            Op { name: "sha256_long", bufs: vec![long.clone()], secret: vec![(0, 0..5000)], needles: vec![],
                call: |s, b| side!(s, blood::sha256(&b[0], 100, &mut [0; 32]), done(rust::sha256_parts(&b[0], 100))) },
            // In one part on both sides; the two rows above in two. For the speed.
            Op { name: "sha256_one_part", bufs: vec![plain.clone()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::sha256(&b[0], u64::MAX, &mut [0; 32]), done(rust::sha256(&b[0]))) },
            Op { name: "sha256_long_one_part", bufs: vec![long.clone()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::sha256(&b[0], u64::MAX, &mut [0; 32]), done(rust::sha256(&b[0]))) },
            Op { name: "pbkdf2_long", bufs: vec![long[..90].to_vec()], secret: vec![(0, 0..90)], needles: vec![],
                call: |s, b| side!(s, blood::pbkdf2(&b[0], b"salt salt salt s", 50, &mut [0; 32]), done(rust::pbkdf2(&b[0], b"salt salt salt s", 50))) },
            Op { name: "hkdf_key_hex", bufs: vec![shared.clone()], secret: vec![(0, 0..32)], needles: vec![("shared secret", shared), ("derived key", derived.to_vec())],
                call: |s, b| side!(s, blood::hkdf_key_hex(&b[0], b"info", &mut [0; 64]), done(rust::hkdf32(&b[0], b"info"))) },
        ]
    }
}

#[cfg(feature = "mlkem")]
mod port {
    use super::*;
    use vb_mlkem::{blood, reference as rust, reference::Flavor::Multiplexed as F};
    /// The secret of a decapsulation key: s, and z. ek and its hash are public.
    const DK_SECRET: [Range<usize>; 2] = [0..1152, 2368..2400];
    fn a<const N: usize>(b: &[u8]) -> &[u8; N] { b.try_into().unwrap() }
    /// The first 16 coefficients of s as the i16 they are computed in.
    fn coefficients(dk: &[u8]) -> Vec<u8> {
        dk[..24].chunks(3).flat_map(|c| {
            let (x, y) = (c[0] as u16 | (c[1] as u16 & 15) << 8, (c[1] >> 4) as u16 | (c[2] as u16) << 4);
            [x.to_le_bytes(), y.to_le_bytes()].concat()
        }).collect()
    }
    pub fn ops(v: u64) -> Vec<Op> {
        let mut s = Seq(2 + (v << 32));
        let (seed, m) = (s.bytes(64), s.bytes(32));
        let (ek, dk) = rust::keygen(F, a(&seed));
        let (ct, ss) = rust::encaps(F, &ek, a(&m));
        let mut bad = ct;
        bad[7] ^= 4;
        let g = libcrux_sha3::sha512(&[&m[..], &libcrux_sha3::sha256(&ek)].concat());
        let gd = libcrux_sha3::sha512(&[&seed[..32], &[3]].concat());
        let dks = || DK_SECRET.map(|r| (0, r)).to_vec();
        let kem = |ss: &[u8]| vec![("m", m.clone()), ("shared secret", ss.to_vec()), ("r", g[32..].to_vec()), ("s, 24 packed bytes", dk[..24].to_vec()), ("s, 16 coefficients", coefficients(&dk)), ("z", dk[2368..].to_vec())];
        let mut rej = kem(&rust::rejection(&dk, &bad));
        rej[1].0 = "rejection secret";
        vec![
            Op { name: "keygen", bufs: vec![seed.clone()], secret: vec![(0, 0..64)],
                needles: vec![("d", seed[..32].to_vec()), ("z", seed[32..].to_vec()), ("sigma", gd[32..].to_vec()), ("s, 24 packed bytes", dk[..24].to_vec()), ("s, 16 coefficients", coefficients(&dk))],
                call: |s, b| side!(s, done(blood::keygen(a(&b[0]))), done(rust::keygen(F, a(&b[0])))) },
            Op { name: "encaps", bufs: vec![ek.to_vec(), m.clone()], secret: vec![(1, 0..32)], needles: kem(&ss)[..3].to_vec(),
                call: |s, b| side!(s, done(blood::encaps(a(&b[0]), a(&b[1])).unwrap()), done(rust::encaps(F, a(&b[0]), a(&b[1])))) },
            Op { name: "decaps", bufs: vec![dk.to_vec(), ct.to_vec()], secret: dks(), needles: kem(&ss),
                call: |s, b| side!(s, done(blood::decaps(a(&b[0]), a(&b[1])).unwrap()), done(rust::decaps(F, a(&b[0]), a(&b[1])))) },
            Op { name: "decaps_rejected", bufs: vec![dk.to_vec(), bad.to_vec()], secret: dks(), needles: rej,
                call: |s, b| side!(s, done(blood::decaps_internal(a(&b[0]), a(&b[1]))), done(rust::decaps(F, a(&b[0]), a(&b[1])))) },
        ]
    }
}

#[cfg(feature = "mldsa")]
mod port {
    use super::*;
    use vd_mldsa::{blood, rust, ML_DSA_65 as P};
    /// Of the signing key: K, s1, s2, t0. rho and tr are public.
    const SK_SECRET: [Range<usize>; 2] = [32..64, 128..4032];
    fn sign(s: &str, b: &Bufs) -> i64 {
        let mut sig = vec![0; P.sig_len];
        side!(s, blood::sign(&b[0], &b[1], b"vulti/id/v3", &b[2], &mut sig), rust::sign(&P, &b[0], &b[1], b"vulti/id/v3", b[2][..].try_into().unwrap(), &mut sig)) as i64
    }
    pub fn ops(v: u64) -> Vec<Op> {
        let mut s = Seq(3 + (v << 32));
        let seed = s.bytes(32);
        let (mut pk, mut sk) = (vec![0; P.pk_len], vec![0; P.sk_len]);
        rust::keygen(&P, seed[..].try_into().unwrap(), &mut pk, &mut sk);
        let expanded = libcrux_sha3::shake256::<128>(&[&seed[..], &[6, 5]].concat());
        // s1's first eight coefficients (eta - nibble) as i32.
        let s1: Vec<u8> = sk[128..132].iter().flat_map(|b| [4 - (b & 15) as i32, 4 - (b >> 4) as i32]).flat_map(|c| c.to_le_bytes()).collect();
        let mut v = vec![Op { name: "keygen", bufs: vec![seed.clone()], secret: vec![(0, 0..32)],
            needles: vec![("seed", seed.clone()), ("rho'", expanded[32..96].to_vec()), ("K", sk[32..64].to_vec()), ("s1, 32 packed bytes", sk[128..160].to_vec()), ("s1, 8 coefficients", s1.clone())],
            call: |s, b| {
                let (mut pk, mut sk) = (vec![0; P.pk_len], vec![0; P.sk_len]);
                side!(s, blood::keygen(&b[0], &mut pk, &mut sk) as i64, done(rust::keygen(&P, b[0][..].try_into().unwrap(), &mut pk, &mut sk)))
            } }];
        // Several messages, so that signatures with refused attempts are among them.
        for name in ["sign_a", "sign_b", "sign_c", "sign_d"] {
            let (msg, rnd) = (s.bytes(97), s.bytes(32));
            let mu = libcrux_sha3::shake256::<64>(&[&sk[64..128], &[0, 11], b"vulti/id/v3", &msg].concat());
            let mask = libcrux_sha3::shake256::<64>(&[&sk[32..64], &rnd, &mu].concat());
            v.push(Op { name, bufs: vec![sk.clone(), msg, rnd], secret: SK_SECRET.map(|r| (0, r)).into_iter().chain([(2, 0..32)]).collect(),
                needles: vec![("K", sk[32..64].to_vec()), ("rho''", mask.to_vec()), ("s1, 32 packed bytes", sk[128..160].to_vec()), ("s1, 8 coefficients", s1.clone())], call: sign });
        }
        // Public data only: for the speed.
        let (msg, mut sig) = (s.bytes(97), vec![0; P.sig_len]);
        rust::sign(&P, &sk, &msg, b"vulti/id/v3", [0; 32], &mut sig);
        let mut bad = sig.clone();
        bad[0] ^= 1;
        for (name, sig) in [("verify", sig), ("verify_refused", bad)] {
            v.push(Op { name, bufs: vec![pk.clone(), msg.clone(), sig], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::verify(&b[0], &b[1], b"vulti/id/v3", &b[2]) as i64, rust::verify(&P, &b[0], &b[1], b"vulti/id/v3", &b[2]) as i64) });
        }
        v
    }
}

#[cfg(feature = "frost")]
mod port {
    use super::*;
    use vf_frost::{blood, rust, Member, Rng, Signer};
    fn a<const N: usize>(b: &[u8]) -> &[u8; N] { b.try_into().unwrap() }
    fn sign(s: &str, b: &Bufs) -> i64 {
        // 0 nonces, 1 share, 2 both commitments, 3 verifying share, 4 key
        let me = Member { id: 1, secret: *a(&b[1]), verifying_share: *a(&b[3]) };
        let list: [Signer; 2] = [(1, *a(&b[2][..64])), (2, *a(&b[2][64..]))];
        let (n, c, k) = (a(&b[0]), a(&b[2][..64]), a(&b[4]));
        side!(s, done(blood::sign(n, c, &me, k, 2, &list, b"message").unwrap()), done(rust::sign(n, c, &me, k, 2, &list, b"message").unwrap()))
    }
    pub fn ops(v: u64) -> Vec<Op> {
        let mut s = Seq(4 + (v << 32));
        let (key, m) = rust::deal(&[1, 2, 3], 2, &mut Rng(9 + (v << 32)));
        let (r1, r2, id) = (s.bytes(64), s.bytes(64), s.bytes(16));
        let share = m[0].secret.to_vec();
        let (n1, c1) = rust::commit(&m[0].secret, a(&r1)).unwrap();
        let (n2, c2) = rust::commit(&m[1].secret, a(&r2)).unwrap();
        let point = rust::pt(5, &[0; 32], &[0; 32], a(&s.bytes(32))).1.to_vec();
        let moved = rust::key_package(1, &m[0].secret, &key, &m[0].verifying_share, a(&id)).unwrap().0.to_vec();
        let mut wide = s.bytes(64);
        wide[63] &= 15;
        let nonces = vec![("hiding nonce", n1[..32].to_vec()), ("binding nonce", n1[32..].to_vec()), ("signing share", share.clone())];
        // Public data only: for the speed.
        let msg = b"message".to_vec();
        let signers: [Signer; 2] = [(1, c1), (2, c2)];
        let me = |i: usize| Member { id: m[i].id, secret: m[i].secret, verifying_share: m[i].verifying_share };
        let z1 = rust::sign(&n1, &c1, &me(0), &key, 2, &signers, &msg).unwrap();
        let z2 = rust::sign(&n2, &c2, &me(1), &key, 2, &signers, &msg).unwrap();
        let vs = [m[0].verifying_share, m[1].verifying_share].concat();
        // What signing makes on the way. z, rho, c and lambda are public (lambda
        // is 2 for signer 1 of 1 and 2), so lambda s and lambda c s each give the
        // share; rho e gives the binding nonce, and d + rho e the share with z.
        let sc = |op, x: &[u8], y: &[u8]| { let (r, v) = rust::sc(op, x, y); assert_eq!(r, 1); v.to_vec() };
        let two = |n: u32| { let mut b = [0u8; 32]; b[(n / 8) as usize] = 1 << (n % 8); b };
        let rho = rust::binding_factors(&signers, &key, &msg).unwrap()[0];
        let rho_e = sc(2, &rho, &n1[32..]);
        let d_rho_e = sc(0, &n1[..32], &rho_e);
        let lambda_c_s = sc(1, &z1, &d_rho_e);
        let lambda_s = sc(2, &two(1), &share);
        // Each as Blood and Rust hold it: the number, in 8-byte words or 52-bit
        // limbs (dalek), and what Montgomery's product gives first, a b / R, with
        // R = 2^256 here and 2^260 there.
        let limbs = |x: &[u8]| -> Vec<u8> {
            let w = |i: usize| x.get(8 * i..8 * i + 8).map_or(0, |b| u64::from_le_bytes(b.try_into().unwrap()));
            (0..5).flat_map(|i| { let (at, sh) = (52 * i / 64, 52 * i % 64); (((w(at) as u128 | (w(at + 1) as u128) << 64) >> sh) as u64 & ((1 << 52) - 1)).to_le_bytes() }).collect()
        };
        let r256 = sc(3, &sc(2, &two(128), &two(128)), &[0; 32]);
        let r260 = sc(3, &sc(2, &two(130), &two(130)), &[0; 32]);
        let mut searched = vec![];
        for (n, x) in [(["hiding nonce", "hiding nonce / R", "hiding nonce, 52-bit limbs", "hiding nonce / R, 52-bit limbs"], n1[..32].to_vec()),
            (["binding nonce", "binding nonce / R", "binding nonce, 52-bit limbs", "binding nonce / R, 52-bit limbs"], n1[32..].to_vec()),
            (["signing share", "signing share / R", "signing share, 52-bit limbs", "signing share / R, 52-bit limbs"], share.clone()),
            (["rho e", "rho e / R", "rho e, 52-bit limbs", "rho e / R, 52-bit limbs"], rho_e),
            (["d + rho e", "d + rho e / R", "d + rho e, 52-bit limbs", "d + rho e / R, 52-bit limbs"], d_rho_e),
            (["lambda s", "lambda s / R", "lambda s, 52-bit limbs", "lambda s / R, 52-bit limbs"], lambda_s),
            (["lambda c s", "lambda c s / R", "lambda c s, 52-bit limbs", "lambda c s / R, 52-bit limbs"], lambda_c_s)] {
            searched.extend([(n[0], x.clone()), (n[1], sc(2, &x, &r256)), (n[2], limbs(&x)), (n[3], limbs(&sc(2, &x, &r260)))]);
        }
        let sig = rust::aggregate(&signers, &msg, &[(1, z1), (2, z2)], &key, &[(1, m[0].verifying_share), (2, m[1].verifying_share)], 2).unwrap();
        let both = [c1, c2].concat();
        let public = vec![
            Op { name: "check_point", bufs: vec![point.clone()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::pt(0, &b[0], &[0; 32], &[0; 32], &mut [0; 32]), done(rust::pt(0, a(&b[0]), &[0; 32], &[0; 32]))) },
            Op { name: "point_add", bufs: vec![point.clone(), key.to_vec()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::pt(1, &b[0], &b[1], &[0; 32], &mut [0; 32]), done(rust::pt(1, a(&b[0]), a(&b[1]), &[0; 32]))) },
            Op { name: "a_P_plus_b_B", bufs: vec![point.clone(), z1.to_vec(), z2.to_vec()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::pt(6, &b[0], &b[1], &b[2], &mut [0; 32]), done(rust::pt(6, a(&b[0]), a(&b[1]), a(&b[2])))) },
            Op { name: "ed25519_verify", bufs: vec![key.to_vec(), msg.clone(), sig.to_vec()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::ed_verify(&b[0], &b[1], &b[2]), rust::ed_verify(a(&b[0]), &b[1], &b[2]) as i64) },
            Op { name: "frost_verify", bufs: vec![key.to_vec(), msg.clone(), sig.to_vec()], secret: vec![], needles: vec![],
                call: |s, b| side!(s, blood::verify(a(&b[0]), &b[1], a(&b[2])).unwrap() as i64, rust::verify(a(&b[0]), &b[1], a(&b[2])).unwrap() as i64) },
            Op { name: "verify_share", bufs: vec![key.to_vec(), msg.clone(), both.clone(), z1.to_vec(), vs.clone()], secret: vec![], needles: vec![],
                call: |s, b| {
                    let list: [Signer; 2] = [(1, *a(&b[2][..64])), (2, *a(&b[2][64..]))];
                    side!(s, blood::verify_share(1, a(&b[4][..32]), a(&b[3]), &list, a(&b[0]), &b[1]).unwrap() as i64, rust::verify_share(1, a(&b[4][..32]), a(&b[3]), &list, a(&b[0]), &b[1]).unwrap() as i64)
                } },
            Op { name: "aggregate", bufs: vec![key.to_vec(), msg, both, [z1, z2].concat(), vs], secret: vec![], needles: vec![],
                call: |s, b| {
                    let list: [Signer; 2] = [(1, *a(&b[2][..64])), (2, *a(&b[2][64..]))];
                    let two = |b: &[u8]| [(1, *a(&b[..32])), (2, *a(&b[32..]))];
                    side!(s, done(blood::aggregate(&list, &b[1], &two(&b[3]), a(&b[0]), &two(&b[4]), 2).unwrap()), done(rust::aggregate(&list, &b[1], &two(&b[3]), a(&b[0]), &two(&b[4]), 2).unwrap()))
                } },
        ];
        let mut v = vec![
            Op { name: "scalar_mul", bufs: vec![share.clone(), n1[..32].to_vec()], secret: vec![(0, 0..32), (1, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::sc(2, &b[0], &b[1], &mut [0; 32]), done(rust::sc(2, &b[0], &b[1]))) },
            Op { name: "scalar_invert", bufs: vec![share.clone()], secret: vec![(0, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::sc(3, &b[0], &[0; 32], &mut [0; 32]), done(rust::sc(3, &b[0], &[0; 32]))) },
            Op { name: "scalar_add", bufs: vec![share.clone(), n1[..32].to_vec()], secret: vec![(0, 0..32), (1, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::sc(0, &b[0], &b[1], &mut [0; 32]), done(rust::sc(0, &b[0], &b[1]))) },
            Op { name: "scalar_sub", bufs: vec![share.clone(), n1[..32].to_vec()], secret: vec![(0, 0..32), (1, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::sc(1, &b[0], &b[1], &mut [0; 32]), done(rust::sc(1, &b[0], &b[1]))) },
            Op { name: "scalar_neg", bufs: vec![share.clone()], secret: vec![(0, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::sc(4, &b[0], &[0; 32], &mut [0; 32]), done(rust::sc(4, &b[0], &[0; 32]))) },
            Op { name: "scalar_wide", bufs: vec![wide], secret: vec![(0, 0..64)], needles: vec![],
                call: |s, b| side!(s, blood::sc(6, &b[0], &[0; 32], &mut [0; 32]), done(rust::sc(6, &b[0], &[0; 32]))) },
            Op { name: "mul_point", bufs: vec![point, share.clone()], secret: vec![(1, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::pt(4, &b[0], &[0; 32], &b[1], &mut [0; 32]), done(rust::pt(4, a(&b[0]), &[0; 32], a(&b[1])))) },
            Op { name: "mul_base", bufs: vec![share.clone()], secret: vec![(0, 0..32)], needles: vec![("scalar", share.clone())],
                call: |s, b| side!(s, blood::pt(5, &[0; 32], &[0; 32], &b[0], &mut [0; 32]), done(rust::pt(5, &[0; 32], &[0; 32], a(&b[0])))) },
            Op { name: "commit", bufs: vec![share.clone(), r1.clone()], secret: vec![(0, 0..32), (1, 0..64)], needles: [&nonces[..], &[("random bytes", r1.clone())]].concat(),
                call: |s, b| side!(s, done(blood::commit(a(&b[0]), a(&b[1])).unwrap()), done(rust::commit(a(&b[0]), a(&b[1])).unwrap())) },
            Op { name: "sign", bufs: vec![n1.to_vec(), share.clone(), [c1, c2].concat(), m[0].verifying_share.to_vec(), key.to_vec()], secret: vec![(0, 0..64), (1, 0..32)], needles: searched, call: sign },
            Op { name: "key_package", bufs: vec![share.clone(), key.to_vec(), m[0].verifying_share.to_vec(), id], secret: vec![(0, 0..32)], needles: vec![("root share", share), ("moved share", moved)],
                call: |s, b| side!(s, done(blood::key_package(1, a(&b[0]), a(&b[1]), a(&b[2]), a(&b[3])).unwrap()), done(rust::key_package(1, a(&b[0]), a(&b[1]), a(&b[2]), a(&b[3])).unwrap())) },
        ];
        v.extend(public);
        v
    }
}

#[cfg(any(feature = "p256", feature = "p384"))]
mod port {
    use super::*;
    #[cfg(feature = "p256")]
    use vp_p256::{blood, rust, ADD, INV, MSG_FIXED, MUL, NEG, SUB, TIMES_G, COMPRESS, MSG_DER};
    #[cfg(feature = "p384")]
    use vq_p384::{blood, rust, ADD, INV, MSG_FIXED, MUL, NEG, SUB, TIMES_G, COMPRESS, MSG_DER};
    const N: usize = if cfg!(feature = "p256") { 32 } else { 48 };
    fn sc(op: i64, x: &[u8], y: &[u8]) -> Vec<u8> { rust::scalar(op, x, y).unwrap() }
    /// A scalar as it is held: big-endian bytes, limbs, Montgomery limbs.
    fn forms(names: [&'static str; 3], x: &[u8]) -> Vec<(&'static str, Vec<u8>)> {
        let mut m = x.to_vec();
        for _ in 0..8 * N { m = sc(ADD, &m, &m) }
        let rev = |v: &[u8]| v.iter().rev().copied().collect::<Vec<u8>>();
        vec![(names[0], x.to_vec()), (names[1], rev(x)), (names[2], rev(&m))]
    }
    /// A coordinate as the field holds it: times 2^(8 N) mod p, little-endian.
    fn coordinate(x: &[u8]) -> Vec<u8> {
        const P: &str = if cfg!(feature = "p256") {
            "ffffffff00000001000000000000000000000000ffffffffffffffffffffffff"
        } else {
            "fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000ffffffff"
        };
        let mut p: Vec<u16> = (0..N).map(|i| u16::from_str_radix(&P[2 * i..2 * i + 2], 16).unwrap()).collect();
        p.reverse();
        let mut v: Vec<u16> = x.iter().rev().map(|b| u16::from(*b)).collect();
        for _ in 0..8 * N {
            let mut carry = 0;
            for b in &mut v { let t = *b * 2 + carry; *b = t & 0xff; carry = t >> 8; }
            let (mut less, mut borrow) = (v.clone(), 0i32);
            for (b, q) in less.iter_mut().zip(&p) {
                let t = i32::from(*b) - i32::from(*q) - borrow;
                borrow = i32::from(t < 0);
                *b = (t & 0xff) as u16;
            }
            if carry == 1 || borrow == 0 { v = less }
        }
        v.into_iter().map(|b| b as u8).collect()
    }
    const KEY: [&str; 3] = ["key, bytes", "key, limbs", "key, Montgomery"];
    const NONCE: [&str; 3] = ["nonce, bytes", "nonce, limbs", "nonce, Montgomery"];
    fn run(r: Result<Vec<u8>, i64>) -> i64 { match r { Ok(v) => done(v), Err(e) => e } }
    pub fn ops(v: u64) -> Vec<Op> {
        let mut s = Seq(5 + (v << 32));
        let mut scalar = || { let mut k = s.bytes(N); k[0] &= 0x7f; k };
        let (d, peer) = (scalar(), rust::mul_base(&scalar(), 0).unwrap());
        let msg = b"a message".to_vec();
        // The nonce, from the signature: k = (z + r d) / s, z the digest.
        let sig = rust::sign(MSG_FIXED, &d, &msg).unwrap();
        let z = digest(&msg);
        let k = sc(MUL, &sc(ADD, &z, &sc(MUL, &sig[..N], &d)), &sc(INV, &sig[N..], &d));
        assert_eq!(rust::mul_base(&k, 0).unwrap()[1..1 + N], sig[..N], "the nonce");
        // What signing makes of the two on the way: with the signature, each of
        // these gives the key.
        let rd = sc(MUL, &sig[..N], &d);
        let derived = [
            forms(["r d, bytes", "r d, limbs", "r d, Montgomery"], &rd),
            forms(["z + r d, bytes", "z + r d, limbs", "z + r d, Montgomery"], &sc(ADD, &z, &rd)),
            forms(["1 / nonce, bytes", "1 / nonce, limbs", "1 / nonce, Montgomery"], &sc(INV, &k, &k)),
        ].concat();
        let x = rust::ecdh(&d, &peer).unwrap();
        let mut ecdh = forms(KEY, &d);
        ecdh.push(("shared secret, bytes", x.clone()));
        ecdh.push(("shared secret, limbs", x.iter().rev().copied().collect()));
        ecdh.push(("shared secret, Montgomery", coordinate(&x)));
        let key = || vec![(0, 0..N)];
        #[allow(unused_mut)]
        let mut v = vec![
            // What the way through C costs: refused for its length, and on
            // Rust's side nothing at all.
            Op { name: "c_call_alone", bufs: vec![d[1..].to_vec()], secret: vec![], needles: vec![],
                call: |s, b| run(side!(s, blood::scalar_type(ADD, &b[0], &b[0]), Err(1))) },
            Op { name: "scalar_mul", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar(MUL, &b[0], &b[1]), rust::scalar(MUL, &b[0], &b[1]))) },
            Op { name: "scalar_invert", bufs: vec![d.clone()], secret: key(), needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar(INV, &b[0], &b[0]), rust::scalar(INV, &b[0], &b[0]))) },
            Op { name: "type_add", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar_type(ADD, &b[0], &b[1]), rust::scalar_type(ADD, &b[0], &b[1]))) },
            Op { name: "type_sub", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar_type(SUB, &b[0], &b[1]), rust::scalar_type(SUB, &b[0], &b[1]))) },
            Op { name: "type_neg", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar_type(NEG, &b[0], &b[1]), rust::scalar_type(NEG, &b[0], &b[1]))) },
            Op { name: "type_mul", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar_type(MUL, &b[0], &b[1]), rust::scalar_type(MUL, &b[0], &b[1]))) },
            Op { name: "type_invert", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar_type(INV, &b[0], &b[1]), rust::scalar_type(INV, &b[0], &b[1]))) },
            Op { name: "type_times_g", bufs: vec![d.clone(), k.clone()], secret: vec![(0, 0..N), (1, 0..N)], needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::scalar_type(TIMES_G, &b[0], &b[1]), rust::scalar_type(TIMES_G, &b[0], &b[1]))) },
            Op { name: "mul_base", bufs: vec![d.clone()], secret: key(), needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::mul_base(&b[0], 0), rust::mul_base(&b[0], 0))) },
            Op { name: "mul_point", bufs: vec![d.clone(), peer.clone()], secret: key(), needles: forms(KEY, &d),
                call: |s, b| run(side!(s, blood::mul(&b[0], &b[1], 0), rust::mul(&b[0], &b[1], 0))) },
            Op { name: "ecdh", bufs: vec![d.clone(), peer], secret: key(), needles: ecdh,
                call: |s, b| run(side!(s, blood::ecdh(&b[0], &b[1]), rust::ecdh(&b[0], &b[1]))) },
            Op { name: "sign", bufs: vec![d.clone(), msg], secret: key(), needles: [forms(KEY, &d), forms(NONCE, &k), derived].concat(),
                call: |s, b| run(side!(s, blood::sign(MSG_FIXED, &b[0], &b[1]), rust::sign(MSG_FIXED, &b[0], &b[1]))) },
        ];
        let der = rust::sign(MSG_DER, &d, b"a message").unwrap();
        let public = rust::mul_base(&d, COMPRESS).unwrap();
        let long = rust::mul_base(&d, 0).unwrap();
        for (name, bufs, call) in [
            ("sign_der", vec![d.clone(), b"a message".to_vec()], (|s, b| run(side!(s, blood::sign(MSG_DER, &b[0], &b[1]), rust::sign(MSG_DER, &b[0], &b[1])))) as fn(&str, &Bufs) -> i64),
            ("verify", vec![long.clone(), b"a message".to_vec(), sig.clone()], |s, b| side!(s, blood::verify(MSG_FIXED, &b[0], &b[1], &b[2]), rust::verify(MSG_FIXED, &b[0], &b[1], &b[2]))),
            ("verify_der", vec![public.clone(), b"a message".to_vec(), der], |s, b| side!(s, blood::verify(MSG_DER, &b[0], &b[1], &b[2]), rust::verify(MSG_DER, &b[0], &b[1], &b[2]))),
            ("point_compressed", vec![public.clone()], |s, b| run(side!(s, blood::point(&b[0], 0), rust::point(&b[0], 0)))),
            ("point_uncompressed", vec![long.clone()], |s, b| run(side!(s, blood::point(&b[0], COMPRESS), rust::point(&b[0], COMPRESS)))),
            ("point_add", vec![long.clone(), public], |s, b| run(side!(s, blood::point_add(&b[0], &b[1], 0), rust::point_add(&b[0], &b[1], 0)))),
            ("field_mul", vec![x.clone(), long[1..1 + N].to_vec()], |s, b| run(side!(s, blood::field(MUL, &b[0], &b[1]), rust::field(MUL, &b[0], &b[1])))),
            ("field_invert", vec![x.clone()], |s, b| run(side!(s, blood::field(INV, &b[0], &b[0]), rust::field(INV, &b[0], &b[0])))),
        ] {
            v.push(Op { name, bufs, secret: vec![], needles: vec![], call });
        }
        #[cfg(feature = "p256")]
        {
            let input = s.bytes(40);
            v.push(Op { name: "hash_to_curve", bufs: vec![input.clone()], secret: vec![(0, 0..40)], needles: vec![("input", input)],
                call: |s, b| run(side!(s, blood::hash_to_curve(b"tag", &b[0], 0), rust::hash_to_curve(b"tag", &b[0], 0))) });
        }
        #[cfg(feature = "p384")]
        v.push(Op { name: "random_scalar", bufs: vec![k.clone()], secret: key(), needles: forms(["scalar, bytes", "scalar, limbs", "scalar, Montgomery"], &k),
            call: |s, b| run(side!(s, blood::random_scalar(&b[0], 0), rust::random_scalar(&b[0], 0))) });
        v
    }
    /// SHA-256 or SHA-384 of `b"a message"` from build.rs, checked by the assert in `ops`.
    fn digest(_: &[u8]) -> Vec<u8> {
        let h = if N == 32 { env!("VCT_SHA256") } else { env!("VCT_SHA384") };
        (0..N).map(|i| u8::from_str_radix(&h[2 * i..2 * i + 2], 16).unwrap()).collect()
    }
}

// ----------------------------------------------------------------- taint

/// A memcheck client request (valgrind.h, amd64); nothing when not under it.
#[cfg(target_arch = "x86_64")]
fn request(what: u64, p: *const u8, n: usize) {
    let args: [u64; 6] = [what, p as u64, n as u64, 0, 0, 0];
    let mut _r: u64 = 0;
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") _r, inout("rdi") 0u64 => _,
        );
    }
}
#[cfg(not(target_arch = "x86_64"))]
fn request(_: u64, _: *const u8, _: usize) {
    panic!("only written for x86-64");
}

/// The one call that is watched: tools/taint.py turns callgrind on in it.
#[inline(never)]
#[no_mangle]
extern "C" fn vct_watched(op: &Op, side: u64) -> i64 {
    black_box((op.call)(if side == 0 { "blood" } else { "rust" }, &op.bufs))
}

/// Which set of inputs `taint`, `plain` and `needles` use: VCT_SET, else 0.
fn set() -> u64 {
    std::env::var("VCT_SET").map_or(0, |v| v.parse().expect("VCT_SET is a number"))
}

fn once(side: &str, name: &str, mark: bool) {
    let op = black_box(port::ops(set()).into_iter().find(|o| o.name == name).unwrap_or_else(|| panic!("no operation {name}")));
    if mark {
        for (b, r) in &op.secret {
            // VG_USERREQ__MAKE_MEM_UNDEFINED
            request(0x4d43_0001, op.bufs[*b][r.clone()].as_ptr(), r.len());
        }
    }
    let r = vct_watched(&op, (side != "blood") as u64);
    // VG_USERREQ__MAKE_MEM_DEFINED
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {name}: answer {}", black_box(r));
}

// --------------------------------------------------------------- residue

const AREA: usize = 256 * 1024;
const PAD: usize = 8192;
const PATTERN: u8 = 0xa5;

/// Fills AREA bytes of stack below the caller with the pattern.
#[inline(never)]
fn paint() {
    let mut a = [0u8; AREA + PAD];
    for b in a.iter_mut() {
        unsafe { std::ptr::write_volatile(b, PATTERN) };
    }
    black_box(&mut a);
}

/// Calls `f` PAD bytes further down, out of the way of what looks later.
#[inline(never)]
fn deeper(f: &mut dyn FnMut()) {
    let mut pad = [0u8; PAD];
    black_box(&mut pad);
    f();
    black_box(&mut pad);
}

/// What `f` left on the stack.
#[inline(never)]
fn left_by(f: &mut dyn FnMut(), copy: &mut [u8]) {
    let here = 0u8;
    let top = black_box(&here as *const u8 as usize) - PAD;
    paint();
    deeper(f);
    // Dead stack of this thread, painted above; nothing between runs there.
    unsafe { std::ptr::copy_nonoverlapping((top - AREA + PAD) as *const u8, copy.as_mut_ptr(), copy.len()) };
}

/// Whole copies; the longest run of its bytes, of 8 or more; and how many of
/// its bytes can be put together from all such runs, which is what tells how
/// bad it is (as harness/passkey counts).
fn find(hay: &[u8], needle: &[u8]) -> (usize, usize, usize) {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let (mut longest, mut seen, mut i) = (0, vec![false; needle.len()], 0);
    while i + 8 <= hay.len() {
        let Some(at) = needle.windows(8).position(|x| x == &hay[i..i + 8]) else { i += 1; continue };
        let n = hay[i..].iter().zip(&needle[at..]).take_while(|(x, y)| x == y).count();
        longest = longest.max(n);
        seen[at..at + n].fill(true);
        i += n;
    }
    (whole, longest, seen.iter().filter(|x| **x).count())
}

/// How deep each operation goes: from the call down to the last byte of the
/// painted stack that it changed.
fn stack() {
    let mut copy = vec![0u8; AREA];
    left_by(&mut || {}, &mut copy);
    let used = |copy: &[u8]| AREA - copy.iter().position(|b| *b != PATTERN).unwrap_or(AREA);
    let own = used(&copy);
    println!("| Operation | Blood, KiB of stack | Rust |\n|---|---|---|");
    for op in port::ops(0) {
        let [b, r] = ["blood", "rust"].map(|side| {
            (op.call)(side, &op.bufs);
            left_by(&mut || { black_box((op.call)(side, &op.bufs)); }, &mut copy);
            (used(&copy) - own) as f64 / 1024.0
        });
        println!("| {} | {b:.1} | {r:.1} |", op.name);
    }
}

fn residue() {
    let mut copy = vec![0u8; AREA];
    let known = Seq(77).bytes(32);
    // Controls: a secret left there is found, one wiped is not.
    for wiped in [false, true] {
        let mut leave = || {
            let mut a: [u8; 32] = known.clone().try_into().unwrap();
            black_box(&mut a);
            if wiped { a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &known).0);
        assert_eq!(find(&copy, &known).0 == 0, wiped);
    }
    println!("\n| operation | secret | Blood: whole copies / longest run / bytes in all | Rust |\n|---|---|---|---|");
    for op in port::ops(0) {
        let got = ["blood", "rust"].map(|side| {
            // Twice: the first call of a thread sets things up.
            (op.call)(side, &op.bufs);
            left_by(&mut || { black_box((op.call)(side, &op.bufs)); }, &mut copy);
            // The harness itself touched the stack, so the search can work.
            assert!(copy.iter().any(|b| *b != PATTERN));
            // Deepest byte that is not the pattern: it must not be the edge.
            assert!(copy[0] == PATTERN && copy[1] == PATTERN, "{}: used more than AREA", op.name);
            op.needles.iter().map(|(_, s)| find(&copy, s)).collect::<Vec<_>>()
        });
        for (i, (name, _)) in op.needles.iter().enumerate() {
            let (b, r) = (got[0][i], got[1][i]);
            println!("| {} | {name}, {} bytes | {} / {} / {} | {} / {} / {} |", op.name, op.needles[i].1.len(), b.0, b.1, b.2, r.0, r.1, r.2);
        }
    }
}

// ----------------------------------------------------------------- speed

/// Every operation, both sides, run by run in turn: the median of the runs
/// of each, and of the ratio within a run (which a change of the machine's
/// speed between runs does not move). Calls go through `sets` sets of keys,
/// seeds and nonces in turn, the same on both sides: with one set repeated the
/// processor learns the branches that depend on it, and code with such
/// branches looks faster than it is for a key used once.
fn speed(only: &str, runs: usize, sets: usize) {
    use std::time::Instant;
    let median = |v: &mut Vec<f64>| { v.sort_by(|a, b| a.total_cmp(b)); v[v.len() / 2] };
    let all: Vec<Vec<Op>> = (0..sets as u64).map(port::ops).collect();
    println!("| Operation | Blood | Rust | Blood / Rust |\n|---|---|---|---|");
    for (at, op) in all[0].iter().enumerate().filter(|(_, o)| o.name.contains(only)) {
        // Goes on where the last run of that side stopped.
        let next = [std::cell::Cell::new(0), std::cell::Cell::new(0)];
        let time = |side: &str, n: u32| {
            let c = &next[(side == "blood") as usize];
            let from = c.get();
            c.set(from + n as usize);
            let t = Instant::now();
            for i in from..from + n as usize { black_box((op.call)(side, black_box(&all[i % sets][at].bufs))); }
            t.elapsed().as_nanos() as f64 / n as f64
        };
        time("blood", 3);
        time("rust", 3);
        // Runs of about 2 ms, or once through the sets, the same number of
        // calls on both sides.
        let n = (2e6 / time("blood", 5).max(time("rust", 5))).clamp(1.0, 20000.0) as u32;
        let n = n.next_multiple_of(sets as u32);
        let (mut b, mut r, mut q) = (vec![], vec![], vec![]);
        for i in 0..runs {
            let (x, y) = if i % 2 == 0 { let x = time("blood", n); (x, time("rust", n)) } else { let y = time("rust", n); (time("blood", n), y) };
            b.push(x);
            r.push(y);
            q.push(x / y);
        }
        let show = |ns: f64| if ns < 1e4 { format!("{ns:.0} ns") } else { format!("{:.1} us", ns / 1e3) };
        println!("| {} | {} | {} | {:.2} |", op.name, show(median(&mut b)), show(median(&mut r)), median(&mut q));
    }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["list"] => port::ops(0).iter().for_each(|o| println!("{}", o.name)),
        ["taint", side, op] => once(side, op, true),
        ["plain", side, op] => once(side, op, false),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        ["stack"] => std::thread::Builder::new().stack_size(8 << 20).spawn(stack).unwrap().join().unwrap(),
        // For tools/at_return.py: what to look for, each as length and bytes,
        // name then value. Test inputs, never a real secret.
        ["needles", name] => {
            use std::io::Write;
            let op = port::ops(set()).into_iter().find(|o| o.name == name).expect("no such operation");
            for (n, v) in &op.needles {
                for part in [n.as_bytes(), &v[..]] {
                    std::io::stdout().write_all(&[&(part.len() as u32).to_le_bytes()[..], part].concat()).unwrap();
                }
            }
        }
        ["speed"] => speed("", 101, 64),
        ["speed", only] => speed(only, 101, 64),
        ["speed-one-input"] => speed("", 101, 1),
        ["speed-one-input", only] => speed(only, 101, 1),
        _ => panic!("speed [part of a name] | speed-one-input [part of a name] | list | taint|plain <blood|rust> <operation> | residue | stack"),
    }
}
