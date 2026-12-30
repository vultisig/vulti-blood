//! EXPERIMENT (reports/crypto/xchacha.md). Two sides of the same four
//! operations: [`blood`], the functions blood/xchacha exports, and [`rust`],
//! the crates Vulti's core calls, in the shapes it calls them.
//!
//! Nothing here prints a key, a nonce or a plaintext: a failing case is
//! named by its seed and number, which replay it.

pub const OVERHEAD: usize = 40;
pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const TOO_LONG: i64 = -116;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;

pub mod blood {
    use super::TRAPPED;

    extern "C" {
        fn vx_hchacha20(k: *const u8, kl: usize, n: *const u8, nl: usize, o: *mut u8, ol: usize) -> i64;
        fn vx_seal(
            k: *const u8, kl: usize, n: *const u8, nl: usize, a: *const u8, al: usize,
            p: *const u8, pl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vx_open(
            k: *const u8, kl: usize, a: *const u8, al: usize, s: *const u8, sl: usize,
            o: *mut u8, ol: usize,
        ) -> i64;
        fn vx_hkdf(
            s: *const u8, sl: usize, i: *const u8, il: usize, f: *const u8, fl: usize,
            o: *mut u8, ol: usize,
        ) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The code of the call that just returned on this thread, or TRAPPED.
    fn checked(r: i64) -> i64 {
        if unsafe { blood_last_trap_code() } != 0 { TRAPPED } else { r }
    }

    /// The trap code of the last call on this thread (0: none).
    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    pub fn hchacha20(key: &[u8], nonce: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vx_hchacha20(key.as_ptr(), key.len(), nonce.as_ptr(), nonce.len(), out.as_mut_ptr(), out.len())
        })
    }

    /// nonce ‖ ciphertext ‖ tag into `out`.
    pub fn seal(key: &[u8], nonce: &[u8], aad: &[u8], plain: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vx_seal(
                key.as_ptr(), key.len(), nonce.as_ptr(), nonce.len(), aad.as_ptr(), aad.len(),
                plain.as_ptr(), plain.len(), out.as_mut_ptr(), out.len(),
            )
        })
    }

    pub fn open(key: &[u8], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vx_open(
                key.as_ptr(), key.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(),
                out.as_mut_ptr(), out.len(),
            )
        })
    }

    pub fn hkdf(salt: &[u8], ikm: &[u8], info: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vx_hkdf(
                salt.as_ptr(), salt.len(), ikm.as_ptr(), ikm.len(), info.as_ptr(), info.len(),
                out.as_mut_ptr(), out.len(),
            )
        })
    }
}

pub mod rust {
    use chacha20poly1305::aead::{AeadInPlace, KeyInit};
    use chacha20poly1305::{Tag, XChaCha20Poly1305, XNonce};
    use hkdf::Hkdf;
    use sha2::Sha256;

    pub fn hchacha20(key: &[u8; 32], nonce: &[u8; 16], out: &mut [u8; 32]) {
        let r = chacha20::hchacha::<chacha20::cipher::consts::U10>(key.into(), nonce.into());
        out.copy_from_slice(&r);
    }

    /// nonce ‖ ciphertext ‖ tag into `out[..plain.len() + 40]`: blob.rs,
    /// vaults.rs and vault.rs's seal_local, as crypto-seam's vc_xchacha_seal
    /// lays it out.
    pub fn seal(key: &[u8; 32], nonce: &[u8; 24], aad: &[u8], plain: &[u8], out: &mut [u8]) -> usize {
        let n = plain.len() + 40;
        let (head, rest) = out[..n].split_at_mut(24);
        let (body, tag) = rest.split_at_mut(plain.len());
        head.copy_from_slice(nonce);
        body.copy_from_slice(plain);
        let t = XChaCha20Poly1305::new(key.into())
            .encrypt_in_place_detached(XNonce::from_slice(nonce), aad, body)
            .expect("a length ChaCha20 takes");
        tag.copy_from_slice(&t);
        n
    }

    /// The plaintext into `out[..sealed.len() - 40]`, or false.
    pub fn open(key: &[u8; 32], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> bool {
        let Some(n) = sealed.len().checked_sub(40) else { return false };
        let (nonce, rest) = sealed.split_at(24);
        let (body, tag) = rest.split_at(n);
        let o = &mut out[..n];
        o.copy_from_slice(body);
        let ok = XChaCha20Poly1305::new(key.into())
            .decrypt_in_place_detached(XNonce::from_slice(nonce), aad, o, Tag::from_slice(tag))
            .is_ok();
        if !ok {
            o.fill(0);
        }
        ok
    }

    /// `Hkdf::<Sha256>::new(salt, ikm).expand(info, out)`: a salt of no
    /// bytes is `None`, as vault3.rs, seal.rs, seal3.rs and quick.rs call
    /// it; pairing.rs gives one.
    pub fn hkdf(salt: &[u8], ikm: &[u8], info: &[u8], out: &mut [u8]) -> bool {
        let salt = if salt.is_empty() { None } else { Some(salt) };
        Hkdf::<Sha256>::new(salt, ikm).expand(info, out).is_ok()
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
