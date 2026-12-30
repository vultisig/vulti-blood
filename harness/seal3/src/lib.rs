//! EXPERIMENT (reports/crypto/seal3.md). Two sides of the same operations:
//! [`blood`], the functions blood/seal3 exports, and [`rust`], the real
//! module `vulti_core::seal3`, driven through its public functions. Both
//! answer with the bytes, or one of the codes below, and say how many random
//! bytes they took.
//!
//! Nothing here prints a key or a plaintext: a failing case is named by its
//! seed and number, which replay it.

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const BAD_POINT: i64 = -121;
pub const NO_RANDOM: i64 = -140;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of vulti-core none of these functions
/// should give.
pub const OTHER: i64 = -998;
/// Not a code of the library: a refused open left something in the room.
pub const LEFT: i64 = -997;

pub const EC: usize = 49;
pub const EK: usize = 1184;
pub const CT: usize = 1088;
pub const PUBLIC: usize = EC + EK;
pub const OVERHEAD: usize = 1 + EC + CT + 16;
/// A secret's parts: the scalar, the ML-KEM seed.
pub const SECRET: usize = 48 + 64;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

pub mod blood {
    use super::*;

    type P = *const u8;
    extern "C" {
        fn vs3_random(r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vs3_public(k: P, kl: usize, twice: i64, o: *mut u8, ol: usize) -> i64;
        fn vs3_public_read(b: P, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs3_same(a: P, al: usize, b: P, bl: usize) -> i64;
        fn vs3_seal(
            to: P, tl: usize, a: P, al: usize, p: P, pl: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize,
        ) -> i64;
        fn vs3_open(k: P, kl: usize, a: P, al: usize, s: P, sl: usize, o: *mut u8, ol: usize) -> i64;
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

    /// `HybridSecret::random`: the parts.
    pub fn random(r: &[u8]) -> (Out, u64) {
        out_used(SECRET, |o, ol, u| unsafe { vs3_random(r.as_ptr(), r.len(), o, ol, u, 8) })
    }

    pub fn public(parts: &[u8], twice: bool) -> Out {
        out(PUBLIC, |o, ol| unsafe { vs3_public(parts.as_ptr(), parts.len(), twice as i64, o, ol) })
    }

    pub fn public_read(b: &[u8]) -> Out {
        out(PUBLIC + 30, |o, ol| unsafe { vs3_public_read(b.as_ptr(), b.len(), o, ol) })
    }

    pub fn same(a: &[u8], b: &[u8]) -> Result<bool, i64> {
        let r = unsafe { vs3_same(a.as_ptr(), a.len(), b.as_ptr(), b.len()) };
        if r < 0 { Err(r) } else if r == 0 { Err(TRAPPED) } else { Ok(r == 1) }
    }

    pub fn seal(to: &[u8], aad: &[u8], plain: &[u8], random: &[u8]) -> (Out, u64) {
        out_used(plain.len() + OVERHEAD, |o, ol, u| unsafe {
            vs3_seal(to.as_ptr(), to.len(), aad.as_ptr(), aad.len(), plain.as_ptr(), plain.len(), random.as_ptr(), random.len(), o, ol, u, 8)
        })
    }

    pub fn open(parts: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        out(sealed.len(), |o, ol| unsafe {
            vs3_open(parts.as_ptr(), parts.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, ol)
        })
    }
}

pub mod rust {
    use super::*;
    use core::convert::Infallible;
    use rand_core::{TryCryptoRng, TryRng};
    use vulti_core::seal3::{self, HybridPublic, HybridSecret};
    use vulti_core::Error;

    /// The caller's random bytes, in order: what blood/seal3's `Given` is.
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

    fn secret(parts: &[u8]) -> Result<HybridSecret, i64> {
        HybridSecret::from_parts(parts[..48].try_into().unwrap(), parts[48..].try_into().unwrap()).map_err(code)
    }

    /// `HybridSecret::random`. Its parts are private: its public key.
    pub fn random_public(r: &[u8]) -> (Out, u64) {
        with(r, |rng| Ok(HybridSecret::random(rng).public().to_bytes()))
    }

    pub fn public(parts: &[u8], twice: bool) -> Out {
        let k = secret(parts)?;
        if twice {
            let d = k.clone();
            drop(k);
            return Ok(d.public().to_bytes());
        }
        Ok(k.public().to_bytes())
    }

    pub fn public_read(b: &[u8]) -> Out {
        let p = HybridPublic::from_bytes(b).map_err(code)?;
        let mut v = p.to_bytes();
        v.extend_from_slice(format!("{p:?}").as_bytes());
        Ok(v)
    }

    pub fn same(a: &[u8], b: &[u8]) -> Result<bool, i64> {
        Ok(HybridPublic::from_bytes(a).map_err(code)? == HybridPublic::from_bytes(b).map_err(code)?)
    }

    pub fn seal(to: &[u8], aad: &[u8], plain: &[u8], random: &[u8]) -> (Out, u64) {
        let to = match HybridPublic::from_bytes(to) {
            Ok(p) => p,
            Err(e) => return (Err(code(e)), 0),
        };
        with(random, |rng| seal3::seal(&to, plain, aad, rng).map_err(code))
    }

    pub fn open(parts: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        seal3::open(&secret(parts)?, sealed, aad).map_err(code)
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
