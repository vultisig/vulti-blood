//! EXPERIMENT (reports/crypto/p256.md). Two sides of the same operations:
//! [`blood`], the functions blood/p256 exports, and [`rust`], the `p256`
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
        fn vp_field(op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vp_scalar(op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vp_point(p: *const u8, pl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vp_point_add(a: *const u8, al: usize, b: *const u8, bl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vp_mul(k: *const u8, kl: usize, p: *const u8, pl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vp_mul_base(k: *const u8, kl: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vp_ecdh(s: *const u8, sl: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
        fn vp_sign(mode: i64, d: *const u8, dl: usize, m: *const u8, ml: usize, o: *mut u8, ol: usize) -> i64;
        fn vp_verify(mode: i64, k: *const u8, kl: usize, m: *const u8, ml: usize, s: *const u8, sl: usize) -> i64;
        fn vp_sig_der(dir: i64, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
        fn vp_expand_xmd(d: *const u8, dl: usize, m: *const u8, ml: usize, o: *mut u8, ol: usize) -> i64;
        fn vp_hash_to_curve(d: *const u8, dl: usize, m: *const u8, ml: usize, flags: i64, o: *mut u8, ol: usize) -> i64;
        fn vp_scalar_type(op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        #[allow(clippy::too_many_arguments)]
        fn vp_point_eq(a: *const u8, al: usize, b: *const u8, bl: usize, la: *const u8, lal: usize, lb: *const u8, lbl: usize) -> i64;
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
        out(32, |o, ol| unsafe { vp_field(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })
    }

    pub fn scalar(op: i64, a: &[u8], b: &[u8]) -> Out {
        out(32, |o, ol| unsafe { vp_scalar(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })
    }

    /// The scalar type; for EQ the one byte VALID or INVALID.
    pub fn scalar_type(op: i64, a: &[u8], b: &[u8]) -> Out {
        let r = out(33, |o, ol| unsafe { vp_scalar_type(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })?;
        Ok(if op == EQ { vec![r.len() as u8] } else { r })
    }

    /// VALID, INVALID or a code; `la` and `lb` scale the two points'
    /// coordinates.
    pub fn point_eq(a: &[u8], b: &[u8], la: &[u8], lb: &[u8]) -> i64 {
        checked(unsafe {
            vp_point_eq(a.as_ptr(), a.len(), b.as_ptr(), b.len(), la.as_ptr(), la.len(), lb.as_ptr(), lb.len())
        })
    }

    pub fn point(p: &[u8], flags: i64) -> Out {
        out(65, |o, ol| unsafe { vp_point(p.as_ptr(), p.len(), flags, o, ol) })
    }

    pub fn point_add(a: &[u8], b: &[u8], flags: i64) -> Out {
        out(65, |o, ol| unsafe { vp_point_add(a.as_ptr(), a.len(), b.as_ptr(), b.len(), flags, o, ol) })
    }

    pub fn mul(k: &[u8], p: &[u8], flags: i64) -> Out {
        out(65, |o, ol| unsafe { vp_mul(k.as_ptr(), k.len(), p.as_ptr(), p.len(), flags, o, ol) })
    }

    pub fn mul_base(k: &[u8], flags: i64) -> Out {
        out(65, |o, ol| unsafe { vp_mul_base(k.as_ptr(), k.len(), flags, o, ol) })
    }

    pub fn ecdh(secret: &[u8], peer: &[u8]) -> Out {
        out(32, |o, ol| unsafe { vp_ecdh(secret.as_ptr(), secret.len(), peer.as_ptr(), peer.len(), o, ol) })
    }

    pub fn sign(mode: i64, d: &[u8], msg: &[u8]) -> Out {
        out(72, |o, ol| unsafe { vp_sign(mode, d.as_ptr(), d.len(), msg.as_ptr(), msg.len(), o, ol) })
    }

    /// VALID, INVALID or a code.
    pub fn verify(mode: i64, key: &[u8], msg: &[u8], sig: &[u8]) -> i64 {
        checked(unsafe { vp_verify(mode, key.as_ptr(), key.len(), msg.as_ptr(), msg.len(), sig.as_ptr(), sig.len()) })
    }

    pub fn sig_to_der(sig: &[u8]) -> Out {
        out(72, |o, ol| unsafe { vp_sig_der(0, sig.as_ptr(), sig.len(), o, ol) })
    }

    pub fn sig_from_der(der: &[u8]) -> Out {
        out(64, |o, ol| unsafe { vp_sig_der(1, der.as_ptr(), der.len(), o, ol) })
    }

    pub fn expand_xmd(dst: &[u8], msg: &[u8], n: usize) -> Out {
        out(n, |o, ol| unsafe { vp_expand_xmd(dst.as_ptr(), dst.len(), msg.as_ptr(), msg.len(), o, ol) })
    }

    pub fn hash_to_curve(dst: &[u8], msg: &[u8], flags: i64) -> Out {
        out(65, |o, ol| unsafe { vp_hash_to_curve(dst.as_ptr(), dst.len(), msg.as_ptr(), msg.len(), flags, o, ol) })
    }
}

pub mod rust {
    use super::*;
    use hash2curve::{ExpandMsg, ExpandMsgXmd, Expander, GroupDigest};
    use p256::ecdsa::signature::hazmat::{PrehashSigner, PrehashVerifier};
    use p256::ecdsa::signature::{Signer, Verifier};
    use p256::ecdsa::{Signature, SigningKey, VerifyingKey};
    use p256::elliptic_curve::array::Array;
    use p256::elliptic_curve::bigint::{NonZero, U256, U512};
    use p256::elliptic_curve::consts::{U16, U48};
    use p256::elliptic_curve::ops::Reduce;
    use p256::elliptic_curve::point::AffineCoordinates;
    use p256::elliptic_curve::sec1::{FromSec1Point, ToSec1Point};
    use p256::elliptic_curve::{Field, PrimeField};
    use p256::{AffinePoint, NistP256, ProjectivePoint, PublicKey, Scalar};
    use sha2::Sha256;

    /// The field element type: p256 keeps it private, primeorder names it.
    pub type Fe = <NistP256 as p256::elliptic_curve::hazmat::FieldArithmetic>::FieldElement;

    const P_HEX: &str = "ffffffff00000001000000000000000000000000ffffffffffffffffffffffff";
    const N_HEX: &str = "ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551";

    /// Up to 64 big-endian bytes mod `modulus`, by crypto-bigint's division:
    /// nothing of the curve code.
    fn wide_rem(a: &[u8], modulus: &str) -> Vec<u8> {
        let mut w = [0u8; 64];
        w[64 - a.len()..].copy_from_slice(a);
        let m = U512::from_be_hex(&format!("{:0>128}", modulus));
        let r = U512::from_be_slice(&w).rem(&NonZero::new(m).unwrap());
        r.to_be_bytes()[32..].to_vec()
    }

    fn arith<F: PrimeField<Repr = p256::FieldBytes>>(
        op: i64, a: &[u8], b: &[u8], sqrt: bool, modulus: &str, wide48: impl Fn(&Array<u8, U48>) -> F,
    ) -> Out {
        if op == WIDE {
            if a.len() > 64 {
                return Err(BAD_ARG);
            }
            let r = wide_rem(a, modulus);
            if a.len() == 48 {
                // The crate's own reduction of 48 bytes must agree.
                let own = wide48(&Array::try_from(a).unwrap());
                assert_eq!(own.to_repr().as_slice(), &r[..], "crate and bigint disagree");
            }
            return Ok(r);
        }
        let get = |x: &[u8]| -> Result<F, i64> {
            let r: [u8; 32] = x.try_into().map_err(|_| BAD_SCALAR)?;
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
        arith::<Fe>(op, a, b, true, P_HEX, |w| <Fe as Reduce<Array<u8, U48>>>::reduce(w))
    }

    pub fn scalar(op: i64, a: &[u8], b: &[u8]) -> Out {
        arith::<Scalar>(op, a, b, false, N_HEX, |w| <Scalar as Reduce<Array<u8, U48>>>::reduce(w))
    }

    fn put(p: &AffinePoint, flags: i64) -> Out {
        Ok(p.to_sec1_point(flags & COMPRESS != 0).as_bytes().to_vec())
    }

    /// Any SEC1 point, the identity too.
    fn any_point(b: &[u8]) -> Result<AffinePoint, i64> {
        AffinePoint::from_sec1_bytes(b).map_err(|_| BAD_POINT)
    }

    fn any_scalar(k: &[u8]) -> Result<Scalar, i64> {
        let r: [u8; 32] = k.try_into().map_err(|_| BAD_SCALAR)?;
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
            let r: [u8; 32] = a.try_into().map_err(|_| BAD_ARG)?;
            return Ok(<Scalar as Reduce<p256::FieldBytes>>::reduce(&r.into()).to_repr().to_vec());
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

    pub fn expand_xmd(dst: &[u8], msg: &[u8], n: usize) -> Out {
        let len = u16::try_from(n).ok().and_then(std::num::NonZeroU16::new).ok_or(BAD_INPUT)?;
        let dst = [dst];
        let mut e = <ExpandMsgXmd<Sha256> as ExpandMsg<U16>>::expand_message(&[msg], &dst, len)
            .map_err(|_| BAD_INPUT)?;
        let mut o = vec![0u8; n];
        e.fill_bytes(&mut o).map_err(|_| BAD_INPUT)?;
        Ok(o)
    }

    /// quick.rs `blind_z`, crypto-seam's vc_p256_hash_to_point.
    pub fn hash_to_curve(dst: &[u8], msg: &[u8], flags: i64) -> Out {
        let p = NistP256::hash_from_bytes(&[msg], &[dst]).map_err(|_| BAD_INPUT)?;
        put(&p.to_affine(), flags)
    }

    /// n as bytes, for the tests' edges.
    pub fn order() -> [u8; 32] {
        U256::from_be_hex(N_HEX).to_be_bytes().into()
    }

    pub fn prime() -> [u8; 32] {
        U256::from_be_hex(P_HEX).to_be_bytes().into()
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

/// Big-endian a + d (d small, may be negative), wrapping at 2^256.
pub fn be_add(a: &[u8; 32], d: i64) -> [u8; 32] {
    let mut r = *a;
    let mut carry = d as i128;
    for i in (0..32).rev() {
        let v = r[i] as i128 + (carry & 0xff);
        r[i] = v as u8;
        carry = (carry >> 8) + (v >> 8);
    }
    r
}
