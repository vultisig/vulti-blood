//! EXPERIMENT (reports/crypto/vault3.md). Two sides of the same operations:
//! [`blood`], the functions blood/vault3 exports, and [`rust`], vault3.rs of
//! the core. That module is private to the core: the FILE of the pinned
//! checkout is compiled into this crate unchanged, with group.rs beside it
//! (build.rs); error, pq_identity and seal3 are the core's own public
//! modules. tests/vectors.rs goes through the core itself as well.
//!
//! Nothing here prints a key: a failing case is named by its seed and
//! number, which replay it.

pub use vulti_core::{error, pq_identity, seal3};
#[allow(dead_code, unused_imports)]
mod core_mods {
    include!(concat!(env!("OUT_DIR"), "/core_mods.rs"));
}
use core_mods::{group, vault3};

pub const BAD_ARG: i64 = -101;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const BAD_POINT: i64 = -121;
pub const BAD_SCALAR: i64 = -122;
pub const NO_RANDOM: i64 = -140;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of the core none of these functions
/// should give.
pub const OTHER: i64 = -998;
/// Not a code of the library: a refused unwrap left something in the room.
pub const LEFT: i64 = -997;

/// What `keys` answers: retire_ec (48) ‖ the ML-DSA seed (32) ‖ author (32) ‖
/// codes (32) ‖ m (32) ‖ 1 if k is known (1) ‖ k or zeros (32), then the
/// public parts: entry (1233) ‖ retire_ec (49) ‖ retire_pq (1952).
pub const DUMP: usize = 3443;
pub const SECRETS: usize = 209;
pub const WRAPPED: usize = 98;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

pub mod blood {
    use super::*;

    type P = *const u8;
    extern "C" {
        fn vk3_keys(m: P, ml: usize, r: P, rl: usize, k: P, kl: usize, decoys: i64, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vk3_wrap(m: P, ml: usize, g: P, gl: usize, k: P, kl: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vk3_challenge(w: P, wl: usize, o: *mut u8, ol: usize) -> i64;
        fn vk3_unwrap(w: P, wl: usize, x: P, xl: usize, k: P, kl: usize, g: P, gl: usize, o: *mut u8, ol: usize) -> i64;
        fn vk3_same(a: P, al: usize, b: P, bl: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The room is filled with a pattern first, so bytes that were not
    /// written do not pass for an answer. A 0 is an answer (an empty
    /// plaintext) only when nothing trapped.
    fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        let mut o = vec![0xa5u8; cap];
        let r = f(o.as_mut_ptr(), cap);
        if unsafe { blood_last_trap_code() } != 0 {
            return Err(TRAPPED);
        }
        if r == DECRYPT && o.iter().any(|b| *b != 0) {
            return Err(LEFT);
        }
        if r < 0 {
            return Err(r);
        }
        o.truncate(r as usize);
        Ok(o)
    }

    fn out_used(cap: usize, f: impl FnOnce(*mut u8, usize, *mut u8) -> i64) -> (Out, u64) {
        // Zero: a call refused before the generator is made takes none.
        let mut used = [0u8; 8];
        let u = used.as_mut_ptr();
        let o = out(cap, |o, ol| f(o, ol, u));
        (o, u64::from_le_bytes(used))
    }

    /// `Keys::from_m(m)`, or without it `Keys::random`; `with_k` when `k` is
    /// not empty; `decoy` so many times.
    pub fn keys(m: Option<&[u8]>, random: &[u8], k: &[u8], decoys: i64) -> (Out, u64) {
        let m = m.unwrap_or(&[]);
        out_used(DUMP, |o, ol, u| unsafe {
            vk3_keys(m.as_ptr(), m.len(), random.as_ptr(), random.len(), k.as_ptr(), k.len(), decoys, o, ol, u, 8)
        })
    }

    pub fn wrap(m: &[u8], group: &[u8], k: &[u8], random: &[u8]) -> (Out, u64) {
        out_used(WRAPPED, |o, ol, u| unsafe {
            vk3_wrap(m.as_ptr(), m.len(), group.as_ptr(), group.len(), k.as_ptr(), k.len(), random.as_ptr(), random.len(), o, ol, u, 8)
        })
    }

    pub fn challenge(w: &[u8]) -> Out {
        out(49, |o, ol| unsafe { vk3_challenge(w.as_ptr(), w.len(), o, ol) })
    }

    pub fn unwrap(w: &[u8], x_r: &[u8], k: &[u8], group: &[u8]) -> Out {
        out(32, |o, ol| unsafe {
            vk3_unwrap(w.as_ptr(), w.len(), x_r.as_ptr(), x_r.len(), k.as_ptr(), k.len(), group.as_ptr(), group.len(), o, ol)
        })
    }

    pub fn same(a: &[u8], b: &[u8]) -> Result<bool, i64> {
        let r = unsafe { vk3_same(a.as_ptr(), a.len(), b.as_ptr(), b.len()) };
        if r < 0 { Err(r) } else if r == 0 { Err(TRAPPED) } else { Ok(r == 1) }
    }
}

pub mod rust {
    use super::*;
    use core::convert::Infallible;
    use p256::elliptic_curve::ff::PrimeField;
    use p384::elliptic_curve::sec1::ToSec1Point;
    use rand_core::{TryCryptoRng, TryRng};
    use vault3::Keys;
    use vulti_core::Error;

    /// The caller's random bytes, in order: what blood/vault3's `Given` is.
    /// Rust's generator cannot fail, so when the bytes run out it gives
    /// ones (zeros would be drawn again for ever) and remembers (`dry`): the answer is then NO_RANDOM.
    pub struct Given<'a> {
        bytes: &'a [u8],
        pub at: usize,
        pub dry: bool,
    }

    impl<'a> Given<'a> {
        pub fn new(bytes: &'a [u8]) -> Self {
            Given { bytes, at: 0, dry: false }
        }
    }

    impl TryRng for Given<'_> {
        type Error = Infallible;
        fn try_next_u32(&mut self) -> Result<u32, Infallible> {
            let mut b = [0u8; 4];
            self.try_fill_bytes(&mut b)?;
            Ok(u32::from_le_bytes(b))
        }
        fn try_next_u64(&mut self) -> Result<u64, Infallible> {
            let mut b = [0u8; 8];
            self.try_fill_bytes(&mut b)?;
            Ok(u64::from_le_bytes(b))
        }
        fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
            if self.dry || self.at + dst.len() > self.bytes.len() {
                if !self.dry {
                    // As Blood counts: the bytes that were asked for.
                    self.at += dst.len();
                }
                self.dry = true;
                dst.fill(1);
                return Ok(());
            }
            dst.copy_from_slice(&self.bytes[self.at..self.at + dst.len()]);
            self.at += dst.len();
            Ok(())
        }
    }

    impl TryCryptoRng for Given<'_> {}

    pub fn code(e: Error) -> i64 {
        match e {
            Error::BadPoint => BAD_POINT,
            Error::Malformed => MALFORMED,
            Error::Decrypt => DECRYPT,
            _ => OTHER,
        }
    }

    /// The answer when the generator did not run dry.
    fn with<T>(random: &[u8], f: impl FnOnce(&mut Given) -> Result<T, i64>) -> (Result<T, i64>, u64) {
        let mut rng = Given::new(random);
        let r = f(&mut rng);
        (if rng.dry { Err(NO_RANDOM) } else { r }, rng.at as u64)
    }

    fn scalar(b: &[u8]) -> Result<p256::Scalar, i64> {
        let b: [u8; 32] = b.try_into().map_err(|_| BAD_SCALAR)?;
        Option::<p256::Scalar>::from(p256::Scalar::from_repr(b.into())).ok_or(BAD_SCALAR)
    }

    fn point(b: &[u8]) -> Result<p384::PublicKey, i64> {
        p384::PublicKey::from_sec1_bytes(b).map_err(|_| BAD_POINT)
    }

    fn dump(k: &Keys) -> Vec<u8> {
        let mut v = k.retire_ec.to_bytes().to_vec();
        v.extend_from_slice(k.retire_pq.seed());
        v.extend_from_slice(&k.author);
        v.extend_from_slice(&k.codes);
        v.extend_from_slice(&k.m);
        v.push(k.k.is_some() as u8);
        v.extend_from_slice(&k.k.map_or([0; 32], |k| k.to_repr().into()));
        let p = k.public();
        v.extend_from_slice(&p.entry.to_bytes());
        v.extend_from_slice(p.retire_ec.to_sec1_point(true).as_bytes());
        v.extend_from_slice(&p.retire_pq.0);
        v
    }

    pub fn keys(m: Option<&[u8]>, random: &[u8], k: &[u8], decoys: i64) -> (Out, u64) {
        with(random, |rng| {
            let mut keys = match m {
                Some(m) => Keys::from_m(m.try_into().unwrap()),
                None => Keys::random(rng),
            }
            .map_err(code)?;
            if !k.is_empty() {
                keys = keys.with_k(&scalar(k)?);
            }
            for _ in 0..decoys {
                keys = keys.decoy().map_err(code)?;
            }
            Ok(dump(&keys))
        })
    }

    pub fn wrap(m: &[u8], group: &[u8], k: &[u8], random: &[u8]) -> (Out, u64) {
        let pre = || Ok::<_, i64>((point(group)?, scalar(k)?));
        let (group, k) = match pre() {
            Ok(v) => v,
            Err(c) => return (Err(c), 0),
        };
        with(random, |rng| vault3::wrap(m.try_into().unwrap(), &group, &k, rng).map_err(code))
    }

    pub fn challenge(w: &[u8]) -> Out {
        vault3::challenge(w).map(|p| p.to_sec1_point(true).as_bytes().to_vec()).map_err(code)
    }

    pub fn unwrap(w: &[u8], x_r: &[u8], k: &[u8], group: &[u8]) -> Out {
        let (x_r, group, k) = (point(x_r)?, point(group)?, scalar(k)?);
        vault3::unwrap(w, &x_r, &k, &group).map(|m| m.to_vec()).map_err(code)
    }

    pub fn same(a: &[u8], b: &[u8]) -> Result<bool, i64> {
        let p = |m: &[u8]| Keys::from_m(m.try_into().unwrap()).map(|k| k.public()).map_err(code);
        Ok(p(a)? == p(b)?)
    }

    // ------------------------------------------------- for the cases only

    /// `s` × G on P-384, compressed.
    pub fn base(s: &[u8]) -> Vec<u8> {
        times(s, &p384::PublicKey::from_affine(p384::AffinePoint::GENERATOR).unwrap().to_sec1_point(true).as_bytes().to_vec())
    }

    /// `s` × `p` on P-384, compressed.
    pub fn times(s: &[u8], p: &[u8]) -> Vec<u8> {
        let s = p384::Scalar::from_repr(<[u8; 48]>::try_from(s).unwrap().into()).unwrap();
        let q = p384::PublicKey::from_affine((point(p).unwrap().to_projective() * s).to_affine()).unwrap();
        q.to_sec1_point(true).as_bytes().to_vec()
    }

    /// The same point in SEC1's long form.
    pub fn long(p: &[u8]) -> Vec<u8> {
        point(p).unwrap().to_sec1_point(false).as_bytes().to_vec()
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

    /// 0..=max, near enough to even for test lengths.
    pub fn upto(&mut self, max: u64) -> u64 {
        ((self.u64() as u128 * (max as u128 + 1)) >> 64) as u64
    }

    /// True once in `n`.
    pub fn one_in(&mut self, n: u64) -> bool {
        self.upto(n - 1) == 0
    }

    pub fn fill(&mut self, out: &mut [u8]) {
        for c in out.chunks_mut(8) {
            let w = self.u64().to_le_bytes();
            c.copy_from_slice(&w[..c.len()]);
        }
    }

    /// 0..=max bytes.
    pub fn some(&mut self, max: u64) -> Vec<u8> {
        let n = self.upto(max) as usize;
        self.bytes(n)
    }

    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = vec![0u8; n];
        self.fill(&mut v);
        v
    }
}

/// n, the order of P-384, big-endian.
pub const ORDER: [u8; 48] = [
    0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
    0xff, 0xff, 0xff, 0xff, 0xff, 0xc7, 0x63, 0x4d, 0x81, 0xf4, 0x37, 0x2d, 0xdf, 0x58, 0x1a, 0x0d, 0xb2, 0x48, 0xb0,
    0xa7, 0x7a, 0xec, 0xec, 0x19, 0x6a, 0xcc, 0xc5, 0x29, 0x73,
];

/// n of P-256, big-endian.
pub const ORDER_256: [u8; 32] = [
    0xff, 0xff, 0xff, 0xff, 0x00, 0x00, 0x00, 0x00, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xbc, 0xe6, 0xfa,
    0xad, 0xa7, 0x17, 0x9e, 0x84, 0xf3, 0xb9, 0xca, 0xc2, 0xfc, 0x63, 0x25, 0x51,
];
