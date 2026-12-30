//! EXPERIMENT (reports/crypto/p384.md). Two sides of the same operations:
//! [`blood`], the functions blood/p384 exports, and [`rust`], the `p384`
//! crate (0.14.0) in the shapes Vulti's core calls it. Both answer with the
//! bytes, or one of the codes below.
//!
//! Nothing here prints a key or a nonce: a failing case is named by its seed
//! and number, which replay it.

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const BAD_POINT: i64 = -121;
pub const BAD_SCALAR: i64 = -122;
pub const BAD_SIG: i64 = -123;
pub const BAD_INPUT: i64 = -124;
/// No inverse or no square root.
pub const NONE: i64 = -130;
pub const VALID: i64 = 1;
pub const INVALID: i64 = 2;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

pub const ADD: i64 = 1;
pub const SUB: i64 = 2;
pub const MUL: i64 = 3;
pub const SQR: i64 = 4;
pub const NEG: i64 = 5;
pub const INV: i64 = 6;
pub const SQRT: i64 = 7;
pub const SAME: i64 = 8;
pub const WIDE: i64 = 9;
/// 48 bytes of any value, less the modulus once if not below it.
pub const ONCE: i64 = 10;

/// The scalar type only.
pub const REDUCE: i64 = 10;
pub const FROM_U64: i64 = 11;
pub const EQ: i64 = 12;
pub const TIMES_G: i64 = 13;

/// Output flags.
pub const COMPRESS: i64 = 1;
pub const KEY: i64 = 2;
pub const DOUBLE: i64 = 4;

/// Signature modes.
pub const MSG_FIXED: i64 = 0;
pub const MSG_DER: i64 = 1;
pub const PREHASH_FIXED: i64 = 2;
pub const PREHASH_DER: i64 = 3;

pub mod blood {
    use super::{Out, EQ, TRAPPED};

    extern "C" {
        fn vq_field(op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_scalar(op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_point(p: *const u8, pl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vq_point_add(a: *const u8, al: usize, b: *const u8, bl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vq_mul(k: *const u8, kl: usize, p: *const u8, pl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vq_mul_base(k: *const u8, kl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vq_ecdh(s: *const u8, sl: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_sign(mode: i64, d: *const u8, dl: usize, m: *const u8, ml: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_verify(mode: i64, k: *const u8, kl: usize, m: *const u8, ml: usize, s: *const u8, sl: usize) -> i64;
        fn vq_sig_der(dir: i64, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_random_scalar(s: *const u8, sl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vq_scalar_type(op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        #[allow(clippy::too_many_arguments)]
        fn vq_point_eq(a: *const u8, al: usize, b: *const u8, bl: usize, la: *const u8, lal: usize, lb: *const u8, lbl: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The trap code of the last call on this thread (0: none).
    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    /// A count of bytes written, a code, or TRAPPED. No function of the
    /// library answers 0, so a 0 without a trap code is reported as a trap
    /// too.
    fn checked(r: i64) -> i64 {
        if last_trap() != 0 || r == 0 { TRAPPED } else { r }
    }

    /// The room is filled with a pattern first, so bytes that were not
    /// written do not pass for an answer.
    fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        let mut o = vec![0xa5u8; cap];
        let r = checked(f(o.as_mut_ptr(), cap));
        if r < 0 {
            return Err(r);
        }
        o.truncate(r as usize);
        Ok(o)
    }

    pub fn field(op: i64, a: &[u8], b: &[u8]) -> Out {
        out(48, |o, ol| unsafe { vq_field(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })
    }

    pub fn scalar(op: i64, a: &[u8], b: &[u8]) -> Out {
        out(48, |o, ol| unsafe { vq_scalar(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })
    }

    /// The scalar type; for EQ the one byte VALID or INVALID.
    pub fn scalar_type(op: i64, a: &[u8], b: &[u8]) -> Out {
        let r = out(49, |o, ol| unsafe { vq_scalar_type(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })?;
        Ok(if op == EQ { vec![r.len() as u8] } else { r })
    }

    /// VALID, INVALID or a code; `la` and `lb` scale the two points'
    /// coordinates.
    pub fn point_eq(a: &[u8], b: &[u8], la: &[u8], lb: &[u8]) -> i64 {
        checked(unsafe {
            vq_point_eq(a.as_ptr(), a.len(), b.as_ptr(), b.len(), la.as_ptr(), la.len(), lb.as_ptr(), lb.len())
        })
    }

    pub fn point(p: &[u8], flags: i64) -> Out {
        out(97, |o, ol| unsafe { vq_point(p.as_ptr(), p.len(), flags, o, ol) })
    }

    pub fn point_add(a: &[u8], b: &[u8], flags: i64) -> Out {
        out(97, |o, ol| unsafe { vq_point_add(a.as_ptr(), a.len(), b.as_ptr(), b.len(), flags, o, ol) })
    }

    pub fn mul(k: &[u8], p: &[u8], flags: i64) -> Out {
        out(97, |o, ol| unsafe { vq_mul(k.as_ptr(), k.len(), p.as_ptr(), p.len(), flags, o, ol) })
    }

    pub fn mul_base(k: &[u8], flags: i64) -> Out {
        out(97, |o, ol| unsafe { vq_mul_base(k.as_ptr(), k.len(), flags, o, ol) })
    }

    pub fn ecdh(secret: &[u8], peer: &[u8]) -> Out {
        out(48, |o, ol| unsafe { vq_ecdh(secret.as_ptr(), secret.len(), peer.as_ptr(), peer.len(), o, ol) })
    }

    pub fn sign(mode: i64, d: &[u8], msg: &[u8]) -> Out {
        out(104, |o, ol| unsafe { vq_sign(mode, d.as_ptr(), d.len(), msg.as_ptr(), msg.len(), o, ol) })
    }

    /// VALID, INVALID or a code.
    pub fn verify(mode: i64, key: &[u8], msg: &[u8], sig: &[u8]) -> i64 {
        checked(unsafe { vq_verify(mode, key.as_ptr(), key.len(), msg.as_ptr(), msg.len(), sig.as_ptr(), sig.len()) })
    }

    pub fn sig_to_der(sig: &[u8]) -> Out {
        out(104, |o, ol| unsafe { vq_sig_der(0, sig.as_ptr(), sig.len(), o, ol) })
    }

    pub fn sig_from_der(der: &[u8]) -> Out {
        out(96, |o, ol| unsafe { vq_sig_der(1, der.as_ptr(), der.len(), o, ol) })
    }

    /// The scalar (48 bytes) and the number of draws used (1 byte).
    pub fn random_scalar(stream: &[u8], flags: i64) -> Out {
        out(49, |o, ol| unsafe { vq_random_scalar(stream.as_ptr(), stream.len(), flags, o, ol) })
    }
}

pub mod rust {
    use super::*;
    use p384::ecdsa::signature::hazmat::{PrehashSigner, PrehashVerifier};
    use p384::ecdsa::signature::{Signer, Verifier};
    use p384::ecdsa::{Signature, SigningKey, VerifyingKey};
    use p384::elliptic_curve::bigint::{NonZero, U384, U768};
    use p384::elliptic_curve::ops::Reduce;
    use p384::elliptic_curve::point::AffineCoordinates;
    use p384::elliptic_curve::sec1::{FromSec1Point, ToSec1Point};
    use p384::elliptic_curve::{Field, PrimeField};
    use p384::elliptic_curve::Generate;
    use p384::{AffinePoint, NistP384, NonZeroScalar, ProjectivePoint, PublicKey, Scalar};

    /// The field element type: p384 keeps it private, primeorder names it.
    pub type Fe = <NistP384 as p384::elliptic_curve::hazmat::FieldArithmetic>::FieldElement;

    const P_HEX: &str = "fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000ffffffff";
    const N_HEX: &str = "ffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973";

    /// Up to 96 big-endian bytes mod `modulus`, by crypto-bigint's division:
    /// nothing of the curve code.
    fn wide_rem(a: &[u8], modulus: &str) -> Vec<u8> {
        let mut w = [0u8; 96];
        w[96 - a.len()..].copy_from_slice(a);
        let m = U768::from_be_hex(&format!("{:0>192}", modulus));
        let r = U768::from_be_slice(&w).rem(&NonZero::new(m).unwrap());
        r.to_be_bytes()[48..].to_vec()
    }

    fn arith<F: PrimeField<Repr = p384::FieldBytes>>(
        op: i64, a: &[u8], b: &[u8], sqrt: bool, modulus: &str, once: Option<fn(&p384::FieldBytes) -> F>,
    ) -> Out {
        if op == WIDE {
            if a.len() > 96 {
                return Err(BAD_ARG);
            }
            return Ok(wide_rem(a, modulus));
        }
        if op == ONCE {
            let w: [u8; 48] = a.try_into().map_err(|_| BAD_ARG)?;
            let r = wide_rem(a, modulus);
            if let Some(once) = once {
                // group.rs `hash_to_scalar`: the crate's own reduction of 48
                // bytes is the answer; division must agree with it.
                let own = once(&w.into());
                assert_eq!(own.to_repr().as_slice(), &r[..], "crate and bigint disagree");
                return Ok(own.to_repr().to_vec());
            }
            return Ok(r);
        }
        let get = |x: &[u8]| -> Result<F, i64> {
            let r: [u8; 48] = x.try_into().map_err(|_| BAD_SCALAR)?;
            Option::<F>::from(F::from_repr(r.into())).ok_or(BAD_SCALAR)
        };
        let x = get(a)?;
        let r = match op {
            ADD => x + get(b)?,
            SUB => x - get(b)?,
            MUL => x * get(b)?,
            SQR => x.square(),
            NEG => -x,
            INV => Option::<F>::from(x.invert()).ok_or(NONE)?,
            SQRT if sqrt => Option::<F>::from(x.sqrt()).ok_or(NONE)?,
            SAME => x,
            _ => return Err(BAD_ARG),
        };
        Ok(r.to_repr().to_vec())
    }

    pub fn field(op: i64, a: &[u8], b: &[u8]) -> Out {
        arith::<Fe>(op, a, b, true, P_HEX, None)
    }

    pub fn scalar(op: i64, a: &[u8], b: &[u8]) -> Out {
        arith::<Scalar>(op, a, b, false, N_HEX, Some(|w| <Scalar as Reduce<p384::FieldBytes>>::reduce(w)))
    }

    fn put(p: &AffinePoint, flags: i64) -> Out {
        Ok(p.to_sec1_point(flags & COMPRESS != 0).as_bytes().to_vec())
    }

    /// Any SEC1 point, the identity too.
    fn any_point(b: &[u8]) -> Result<AffinePoint, i64> {
        AffinePoint::from_sec1_bytes(b).map_err(|_| BAD_POINT)
    }

    fn any_scalar(k: &[u8]) -> Result<Scalar, i64> {
        let r: [u8; 48] = k.try_into().map_err(|_| BAD_SCALAR)?;
        Option::<Scalar>::from(Scalar::from_repr(r.into())).ok_or(BAD_SCALAR)
    }

    pub fn point(b: &[u8], flags: i64) -> Out {
        if flags & KEY != 0 {
            // group.rs `decode`, ssh.rs, crypto-seam's `point`.
            let k = PublicKey::from_sec1_bytes(b).map_err(|_| BAD_POINT)?;
            return Ok(k.to_sec1_point(flags & COMPRESS != 0).as_bytes().to_vec());
        }
        put(&any_point(b)?, flags)
    }

    /// The operators the shares use on a `Scalar`.
    pub fn scalar_type(op: i64, a: &[u8], b: &[u8]) -> Out {
        if op == REDUCE {
            let r: [u8; 48] = a.try_into().map_err(|_| BAD_ARG)?;
            return Ok(<Scalar as Reduce<p384::FieldBytes>>::reduce(&r.into()).to_repr().to_vec());
        }
        if op == FROM_U64 {
            let v = u64::from_be_bytes(a.try_into().map_err(|_| BAD_ARG)?);
            return Ok(Scalar::from(v).to_repr().to_vec());
        }
        if op == EQ {
            let same = any_scalar(a)? == any_scalar(b)?;
            return Ok(vec![if same { VALID } else { INVALID } as u8]);
        }
        if op == TIMES_G {
            let (x, y) = (any_scalar(a)?, any_scalar(b)?);
            return put(&(ProjectivePoint::GENERATOR * (x * y + x)).to_affine(), COMPRESS);
        }
        scalar(op, a, b)
    }

    /// `ProjectivePoint`'s `==`, each side first moved by a point of its own
    /// and back, so that its Z is not 1.
    pub fn point_eq(a: &[u8], b: &[u8], ta: &[u8], tb: &[u8]) -> i64 {
        let get = |p: &[u8], t: &[u8]| -> Result<ProjectivePoint, i64> {
            let (p, t) = (ProjectivePoint::from(any_point(p)?), ProjectivePoint::from(any_point(t)?));
            Ok((p + t) - t)
        };
        match (get(a, ta), get(b, tb)) {
            (Err(c), _) | (_, Err(c)) => c,
            (Ok(p), Ok(q)) => if p == q { VALID } else { INVALID },
        }
    }

    pub fn point_add(a: &[u8], b: &[u8], flags: i64) -> Out {
        let p = ProjectivePoint::from(any_point(a)?);
        if flags & DOUBLE != 0 {
            return put(&(p + p).to_affine(), flags);
        }
        let q = ProjectivePoint::from(any_point(b)?);
        put(&(p + q).to_affine(), flags)
    }

    /// k G by the crate's own table for G (`Group::mul_by_generator`, what
    /// `PublicKey::from_secret_scalar` and signing use). For the bench.
    pub fn mul_by_generator(k: &[u8], flags: i64) -> Out {
        use p384::elliptic_curve::group::Group;
        let k = any_scalar(k)?;
        put(&ProjectivePoint::mul_by_generator(&k).to_affine(), flags)
    }

    pub fn mul(k: &[u8], p: &[u8], flags: i64) -> Out {
        let k = any_scalar(k)?;
        let p = ProjectivePoint::from(any_point(p)?);
        put(&(p * k).to_affine(), flags)
    }

    pub fn mul_base(k: &[u8], flags: i64) -> Out {
        let k = any_scalar(k)?;
        put(&(ProjectivePoint::GENERATOR * k).to_affine(), flags)
    }

    /// quick.rs `SoftwareKey::ecdh`, seal.rs: the x of secret × peer.
    pub fn ecdh(secret: &[u8], peer: &[u8]) -> Out {
        let k = any_scalar(secret)?;
        if bool::from(k.is_zero()) {
            return Err(BAD_SCALAR);
        }
        let peer = PublicKey::from_sec1_bytes(peer).map_err(|_| BAD_POINT)?;
        let shared = PublicKey::from_affine((peer.to_projective() * k).to_affine()).map_err(|_| BAD_POINT)?;
        Ok(shared.as_affine().x().to_vec())
    }

    /// passkey.rs: `SigningKey::sign`, `to_der`.
    pub fn sign(mode: i64, d: &[u8], msg: &[u8]) -> Out {
        let key = SigningKey::from_slice(d).map_err(|_| BAD_SCALAR)?;
        let sig: Signature = if mode >= 2 {
            if msg.is_empty() {
                return Err(BAD_INPUT);
            }
            key.sign_prehash(msg).map_err(|_| BAD_INPUT)?
        } else {
            key.sign(msg)
        };
        Ok(if mode & 1 == 1 { sig.to_der().as_bytes().to_vec() } else { sig.to_bytes().to_vec() })
    }

    pub fn verify(mode: i64, key: &[u8], msg: &[u8], sig: &[u8]) -> i64 {
        let Ok(key) = VerifyingKey::from_sec1_bytes(key) else { return BAD_POINT };
        let sig = if mode & 1 == 1 { Signature::from_der(sig) } else { Signature::from_slice(sig) };
        let Ok(sig) = sig else { return BAD_SIG };
        let ok = if mode >= 2 {
            if msg.is_empty() {
                return BAD_INPUT;
            }
            key.verify_prehash(msg, &sig).is_ok()
        } else {
            key.verify(msg, &sig).is_ok()
        };
        if ok { VALID } else { INVALID }
    }

    pub fn sig_to_der(sig: &[u8]) -> Out {
        let sig = Signature::from_slice(sig).map_err(|_| BAD_SIG)?;
        Ok(sig.to_der().as_bytes().to_vec())
    }

    pub fn sig_from_der(der: &[u8]) -> Out {
        let sig = Signature::from_der(der).map_err(|_| BAD_SIG)?;
        Ok(sig.to_bytes().to_vec())
    }

    /// A generator that hands out a stream's bytes and fails when it is
    /// spent.
    struct Stream<'a>(&'a [u8]);

    #[derive(Debug)]
    pub struct Spent;
    impl std::fmt::Display for Spent {
        fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
            f.write_str("the stream is spent")
        }
    }
    impl std::error::Error for Spent {}

    impl p384::elliptic_curve::rand_core::TryRng for Stream<'_> {
        type Error = Spent;
        fn try_next_u32(&mut self) -> Result<u32, Spent> {
            let mut b = [0u8; 4];
            self.try_fill_bytes(&mut b)?;
            Ok(u32::from_le_bytes(b))
        }
        fn try_next_u64(&mut self) -> Result<u64, Spent> {
            let mut b = [0u8; 8];
            self.try_fill_bytes(&mut b)?;
            Ok(u64::from_le_bytes(b))
        }
        fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Spent> {
            if self.0.len() < dst.len() {
                return Err(Spent);
            }
            let (now, rest) = self.0.split_at(dst.len());
            dst.copy_from_slice(now);
            self.0 = rest;
            Ok(())
        }
    }

    impl p384::elliptic_curve::rand_core::TryCryptoRng for Stream<'_> {}

    /// sharing.rs, unlock.rs, cosign.rs, pairing.rs, emergency.rs:
    /// `Scalar::random(rng)`; seal3.rs: `NonZeroScalar::generate_from_rng`.
    /// The scalar and how many 48-byte draws it took.
    pub fn random_scalar(stream: &[u8], flags: i64) -> Out {
        let mut rng = Stream(stream);
        let k: Scalar = if flags & 1 == 1 {
            *NonZeroScalar::try_generate_from_rng(&mut rng).map_err(|_| NONE)?
        } else {
            Scalar::try_random(&mut rng).map_err(|_| NONE)?
        };
        let used = (stream.len() - rng.0.len()) / 48;
        let mut o = k.to_repr().to_vec();
        o.push(used as u8);
        Ok(o)
    }

    /// n as bytes, for the tests' edges.
    pub fn order() -> [u8; 48] {
        U384::from_be_hex(N_HEX).to_be_bytes().into()
    }

    pub fn prime() -> [u8; 48] {
        U384::from_be_hex(P_HEX).to_be_bytes().into()
    }
}

/// xoshiro256** seeded by splitmix64: the cases, not a secret.
pub struct Rng([u64; 4]);

impl Rng {
    pub fn new(seed: u64) -> Self {
        let mut z = seed;
        let mut next = || {
            z = z.wrapping_add(0x9e37_79b9_7f4a_7c15);
            let mut x = z;
            x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
            x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
            x ^ (x >> 31)
        };
        Rng([next(), next(), next(), next()])
    }

    /// The generator of case `i` under `seed`: any case replays alone.
    pub fn for_case(seed: u64, i: u64) -> Self {
        Rng::new(seed ^ i.wrapping_mul(0xd6e8_feb8_6659_fd93).rotate_left(17))
    }

    pub fn u64(&mut self) -> u64 {
        let s = &mut self.0;
        let r = s[1].wrapping_mul(5).rotate_left(7).wrapping_mul(9);
        let t = s[1] << 17;
        s[2] ^= s[0];
        s[3] ^= s[1];
        s[1] ^= s[2];
        s[0] ^= s[3];
        s[2] ^= t;
        s[3] = s[3].rotate_left(45);
        r
    }

    /// 0..=max, near enough to even for test choices.
    pub fn upto(&mut self, max: u64) -> u64 {
        ((self.u64() as u128 * (max as u128 + 1)) >> 64) as u64
    }

    pub fn fill(&mut self, out: &mut [u8]) {
        for c in out.chunks_mut(8) {
            let w = self.u64().to_le_bytes();
            c.copy_from_slice(&w[..c.len()]);
        }
    }

    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = vec![0u8; n];
        self.fill(&mut v);
        v
    }
}

pub fn unhex(s: &str) -> Vec<u8> {
    assert!(s.len() % 2 == 0);
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

pub fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// Big-endian a + d (d small, may be negative), wrapping at 2^384.
pub fn be_add(a: &[u8; 48], d: i64) -> [u8; 48] {
    let mut r = *a;
    let mut carry = d as i128;
    for i in (0..48).rev() {
        let v = r[i] as i128 + (carry & 0xff);
        r[i] = v as u8;
        carry = (carry >> 8) + (v >> 8);
    }
    r
}
