//! EXPERIMENT (reports/crypto/pqid.md). Two sides of the same operations:
//! [`blood`], the functions blood/pqid exports, and [`rust`], the Vulti
//! core's own `pq_identity` called in the same shapes (bytes in, a result
//! code and bytes out; the randomness supplied).
//!
//! Nothing here prints a key, a seed or a message: a failing case is named
//! by its seed and number, which replay it.

pub const SEED_LEN: usize = 32;
pub const PUBLIC_LEN: usize = 1952;
pub const SIG_LEN: usize = 3309;
pub const ID_CONTEXT: &[u8] = b"vulti/id/v3";
pub const RETIRE_CONTEXT: &[u8] = b"vulti/retire/v3";

/// Result codes of the Blood functions (seam.blood), and of [`rust`].
pub const OK: i32 = 1;
pub const MALFORMED: i32 = 2;
pub const HANDSHAKE_FAILED: i32 = 3;
pub const BAD_RETIREMENT: i32 = 4;
pub const DEVICE_KEY: i32 = 5;
/// `same`: two public keys that differ.
pub const DIFFERENT: i32 = 6;
/// A buffer of the seam itself has the wrong length (Blood only).
pub const LENGTH: i32 = -1;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i32 = -999;
/// An error of the core that this module should never give.
pub const OTHER: i32 = 99;

pub mod blood {
    use super::TRAPPED;

    extern "C" {
        fn vq_generate(r: *mut u8, rl: usize, s: *mut u8, sl: usize) -> i32;
        fn vq_public(s: *const u8, sl: usize, pk: *mut u8, pkl: usize) -> i32;
        fn vq_sign(
            s: *const u8, sl: usize, m: *const u8, ml: usize, r: *mut u8, rl: usize,
            sig: *mut u8, sigl: usize,
        ) -> i32;
        fn vq_sign_in(
            s: *const u8, sl: usize, c: *const u8, cl: usize, m: *const u8, ml: usize,
            r: *mut u8, rl: usize, sig: *mut u8, sigl: usize,
        ) -> i32;
        fn vq_verify(pk: *const u8, pkl: usize, m: *const u8, ml: usize, sig: *const u8, sigl: usize) -> i32;
        fn vq_verify_in(
            pk: *const u8, pkl: usize, c: *const u8, cl: usize, m: *const u8, ml: usize,
            sig: *const u8, sigl: usize,
        ) -> i32;
        fn vq_show(pk: *const u8, pkl: usize, o: *mut u8, ol: usize) -> i32;
        fn vq_same(a: *const u8, al: usize, b: *const u8, bl: usize) -> i32;
        fn vq_error_text(o: *mut u8, ol: usize) -> i32;
        fn vq_copy(s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i32;
        fn blood_last_trap_code() -> i32;
    }

    /// The code of the call that just returned on this thread, or TRAPPED.
    fn checked(r: i32) -> i32 {
        if unsafe { blood_last_trap_code() } != 0 { TRAPPED } else { r }
    }

    /// `generate`: `random` is left as the library left it.
    pub fn generate(random: &mut [u8], seed: &mut [u8]) -> i32 {
        checked(unsafe { vq_generate(random.as_mut_ptr(), random.len(), seed.as_mut_ptr(), seed.len()) })
    }
    pub fn public(seed: &[u8], pk: &mut [u8]) -> i32 {
        checked(unsafe { vq_public(seed.as_ptr(), seed.len(), pk.as_mut_ptr(), pk.len()) })
    }
    /// `sign`: `rnd` is left as the library left it.
    pub fn sign(seed: &[u8], msg: &[u8], rnd: &mut [u8], sig: &mut [u8]) -> i32 {
        checked(unsafe {
            vq_sign(
                seed.as_ptr(), seed.len(), msg.as_ptr(), msg.len(), rnd.as_mut_ptr(), rnd.len(),
                sig.as_mut_ptr(), sig.len(),
            )
        })
    }
    pub fn sign_in(seed: &[u8], ctx: &[u8], msg: &[u8], rnd: &mut [u8], sig: &mut [u8]) -> i32 {
        checked(unsafe {
            vq_sign_in(
                seed.as_ptr(), seed.len(), ctx.as_ptr(), ctx.len(), msg.as_ptr(), msg.len(),
                rnd.as_mut_ptr(), rnd.len(), sig.as_mut_ptr(), sig.len(),
            )
        })
    }
    pub fn verify(pk: &[u8], msg: &[u8], sig: &[u8]) -> i32 {
        checked(unsafe { vq_verify(pk.as_ptr(), pk.len(), msg.as_ptr(), msg.len(), sig.as_ptr(), sig.len()) })
    }
    pub fn verify_in(pk: &[u8], ctx: &[u8], msg: &[u8], sig: &[u8]) -> i32 {
        checked(unsafe {
            vq_verify_in(
                pk.as_ptr(), pk.len(), ctx.as_ptr(), ctx.len(), msg.as_ptr(), msg.len(),
                sig.as_ptr(), sig.len(),
            )
        })
    }
    pub fn show(pk: &[u8], out: &mut [u8]) -> i32 {
        checked(unsafe { vq_show(pk.as_ptr(), pk.len(), out.as_mut_ptr(), out.len()) })
    }
    pub fn same(a: &[u8], b: &[u8]) -> i32 {
        checked(unsafe { vq_same(a.as_ptr(), a.len(), b.as_ptr(), b.len()) })
    }
    pub fn error_text() -> Option<String> {
        let mut b = [0u8; 64];
        let n = checked(unsafe { vq_error_text(b.as_mut_ptr(), b.len()) });
        (n > 0).then(|| String::from_utf8_lossy(&b[..n as usize]).into_owned())
    }
    pub fn copy(seed: &[u8], out: &mut [u8]) -> i32 {
        checked(unsafe { vq_copy(seed.as_ptr(), seed.len(), out.as_mut_ptr(), out.len()) })
    }
}

pub mod rust {
    use super::*;
    use core::convert::Infallible;
    use vulti_core::pq_identity::{PqIdentity, PqPublic};
    use vulti_core::Error;

    /// An `rng` that gives the bytes it was handed, once, and says how many
    /// were taken. Asking for more than it has is a failure of the test.
    pub struct Supplied<'a> {
        bytes: &'a [u8],
        pub taken: usize,
    }
    impl<'a> Supplied<'a> {
        pub fn new(bytes: &'a [u8]) -> Self {
            Supplied { bytes, taken: 0 }
        }
    }
    impl rand_core::TryRng for Supplied<'_> {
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
            let end = self.taken + dst.len();
            assert!(end <= self.bytes.len(), "the module drew more randomness than it was given");
            dst.copy_from_slice(&self.bytes[self.taken..end]);
            self.taken = end;
            Ok(())
        }
    }
    impl rand_core::TryCryptoRng for Supplied<'_> {}

    pub fn code(e: &Error) -> i32 {
        match e {
            Error::Malformed => MALFORMED,
            Error::HandshakeFailed => HANDSHAKE_FAILED,
            Error::BadRetirement => BAD_RETIREMENT,
            Error::DeviceKey(_) => DEVICE_KEY,
            _ => OTHER,
        }
    }

    /// `PqIdentity::generate(rng).seed()`, and how many bytes it drew.
    pub fn generate(random: &[u8], seed: &mut [u8]) -> usize {
        let mut rng = Supplied::new(random);
        let k = PqIdentity::generate(&mut rng);
        seed.copy_from_slice(k.seed());
        rng.taken
    }

    pub fn public(seed: &[u8], pk: &mut [u8]) -> i32 {
        match PqIdentity::from_slice(seed) {
            Ok(k) => {
                pk.copy_from_slice(&k.public().0);
                OK
            }
            Err(e) => code(&e),
        }
    }

    /// `from_slice(seed)?.sign(msg, rng)` or, with a context, `sign_in`:
    /// the code, the text of a `DeviceKey` error, and the bytes drawn.
    pub fn sign_full(
        seed: &[u8], ctx: Option<&[u8]>, msg: &[u8], rnd: &[u8], sig: &mut [u8],
    ) -> (i32, Option<String>, usize) {
        let k = match PqIdentity::from_slice(seed) {
            Ok(k) => k,
            Err(e) => return (code(&e), None, 0),
        };
        let mut rng = Supplied::new(rnd);
        let r = match ctx {
            None => k.sign(msg, &mut rng),
            Some(c) => k.sign_in(c, msg, &mut rng),
        };
        match r {
            Ok(s) => {
                sig.copy_from_slice(&s);
                (OK, None, rng.taken)
            }
            Err(Error::DeviceKey(t)) => (DEVICE_KEY, Some(t), rng.taken),
            Err(e) => (code(&e), None, rng.taken),
        }
    }
    pub fn sign(seed: &[u8], msg: &[u8], rnd: &[u8], sig: &mut [u8]) -> i32 {
        sign_full(seed, None, msg, rnd, sig).0
    }
    pub fn sign_in(seed: &[u8], ctx: &[u8], msg: &[u8], rnd: &[u8], sig: &mut [u8]) -> i32 {
        sign_full(seed, Some(ctx), msg, rnd, sig).0
    }

    fn done(r: vulti_core::Result<()>) -> i32 {
        match r {
            Ok(()) => OK,
            Err(e) => code(&e),
        }
    }
    /// `PqPublic::from_bytes(pk)?.verify(msg, sig)`, as pairing.rs does.
    pub fn verify(pk: &[u8], msg: &[u8], sig: &[u8]) -> i32 {
        done(PqPublic::from_bytes(pk).and_then(|p| p.verify(msg, sig)))
    }
    /// `PqPublic::from_bytes(pk)?.verify_in(ctx, msg, sig)`, as sync.rs does.
    pub fn verify_in(pk: &[u8], ctx: &[u8], msg: &[u8], sig: &[u8]) -> i32 {
        done(PqPublic::from_bytes(pk).and_then(|p| p.verify_in(ctx, msg, sig)))
    }
    /// The `Debug` text.
    pub fn show(pk: &[u8]) -> Result<String, i32> {
        PqPublic::from_bytes(pk).map(|p| format!("{p:?}")).map_err(|e| code(&e))
    }
    pub fn same(a: &[u8], b: &[u8]) -> i32 {
        match (PqPublic::from_bytes(a), PqPublic::from_bytes(b)) {
            (Ok(x), Ok(y)) => if x == y { OK } else { DIFFERENT },
            (Err(e), _) | (_, Err(e)) => code(&e),
        }
    }
    /// The seed of a clone whose original was dropped first.
    pub fn copy(seed: &[u8], out: &mut [u8]) -> i32 {
        match PqIdentity::from_slice(seed) {
            Ok(k) => {
                let c = k.clone();
                drop(k);
                out.copy_from_slice(c.seed());
                OK
            }
            Err(e) => code(&e),
        }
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
    /// VQ_SEED (default 0) gives every test other cases.
    pub fn for_case(seed: u64, i: u64) -> Self {
        static OTHER: std::sync::OnceLock<u64> = std::sync::OnceLock::new();
        let other = *OTHER.get_or_init(|| std::env::var("VQ_SEED").map_or(0, |v| v.parse().unwrap()));
        Rng::new(other.wrapping_mul(0x9e6c_63d0_876a_3f6b) ^ seed ^ i.wrapping_mul(0xd6e8_feb8_6659_fd93).rotate_left(17))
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

    pub fn arr32(&mut self) -> [u8; 32] {
        let mut v = [0u8; 32];
        self.fill(&mut v);
        v
    }

    /// 1..=max+1 bytes.
    pub fn some(&mut self, max: u64) -> Vec<u8> {
        let n = 1 + self.upto(max) as usize;
        self.bytes(n)
    }

    /// A message of `msg_len` bytes.
    pub fn msg(&mut self) -> Vec<u8> {
        let n = self.msg_len();
        self.bytes(n)
    }

    /// A message length: mostly short, sometimes up to 2000 bytes.
    pub fn msg_len(&mut self) -> usize {
        match self.upto(9) {
            0 => 0,
            1..=6 => self.upto(96) as usize,
            7 | 8 => self.upto(400) as usize,
            _ => self.upto(2000) as usize,
        }
    }
}

/// The count of a test: `default` times VQ_SCALE percent (default 100).
pub fn count(default: usize) -> usize {
    let pct: usize = std::env::var("VQ_SCALE").map_or(100, |v| v.parse().expect("VQ_SCALE"));
    (default * pct / 100).max(1)
}

pub fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// SHA3-256 (libcrux-sha3), to name an output without printing it.
pub fn digest(b: &[u8]) -> String {
    hex(&libcrux_sha3::sha256(b))
}

/// Mismatches are counted to the end of a test, never printed as bytes.
#[derive(Default)]
pub struct Tally {
    pub checks: u64,
    pub mismatches: u64,
    pub first: Vec<String>,
}

impl Tally {
    pub fn same(&mut self, at: usize, field: &str, a: &[u8], b: &[u8]) {
        self.is(at, field, a == b)
    }
    pub fn is(&mut self, at: usize, field: &str, ok: bool) {
        self.checks += 1;
        if !ok {
            self.mismatches += 1;
            if self.first.len() < 12 {
                self.first.push(format!("case {at}: {field}"));
            }
        }
    }
    pub fn finish(self, name: &str, cases: usize) {
        println!("{name}: cases={cases} comparisons={} mismatches={}", self.checks, self.mismatches);
        assert!(self.mismatches == 0, "{name}: {} mismatches, first: {:#?}", self.mismatches, self.first);
    }
}
