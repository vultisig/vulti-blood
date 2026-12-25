//! EXPERIMENT. The two ML-KEM-768 implementations side by side:
//! [`blood`], the Blood package `blood/mlkem` through its C functions
//! (statically linked), and [`reference`], libcrux-ml-kem as Vulti's Rust
//! core calls it. Plus the seeded generator the tests replay from.
//!
//! Nothing here prints key, seed, message or shared-secret bytes: a
//! mismatch is reported by iteration number and field name, and replays
//! from the seed.

pub const EK_LEN: usize = 1184;
pub const DK_LEN: usize = 2400;
pub const CT_LEN: usize = 1088;
pub const SS_LEN: usize = 32;
pub const Q: u16 = 3329;

pub mod blood {
    use super::*;
    use std::cell::Cell;

    extern "C" {
        fn vb_mlkem_sizes(out: *mut u8, out_len: usize) -> i32;
        fn vb_mlkem_keygen(seed: *const u8, seed_len: usize, ek: *mut u8, ek_len: usize, dk: *mut u8, dk_len: usize) -> i32;
        fn vb_mlkem_check_ek(ek: *const u8, ek_len: usize) -> i32;
        fn vb_mlkem_check_dk(dk: *const u8, dk_len: usize) -> i32;
        fn vb_mlkem_encaps(ek: *const u8, ek_len: usize, m: *const u8, m_len: usize, ct: *mut u8, ct_len: usize, ss: *mut u8, ss_len: usize) -> i32;
        fn vb_mlkem_decaps(dk: *const u8, dk_len: usize, ct: *const u8, ct_len: usize, ss: *mut u8, ss_len: usize) -> i32;
        fn vb_mlkem_decaps_internal(dk: *const u8, dk_len: usize, ct: *const u8, ct_len: usize, ss: *mut u8, ss_len: usize) -> i32;
        fn blood_thread_enter() -> i32;
        fn blood_thread_leave();
        fn blood_last_trap_code() -> i32;
    }

    /// What a Blood function answered other than success.
    #[derive(Clone, Copy, Debug, PartialEq, Eq)]
    pub enum Refused {
        Length,
        EncapsKey,
        DecapsKey,
    }

    struct Entered;
    impl Drop for Entered {
        fn drop(&mut self) {
            unsafe { blood_thread_leave() }
        }
    }
    thread_local! {
        static ENTERED: Cell<Option<Entered>> = const { Cell::new(None) };
    }
    /// Registers the calling thread with the Blood runtime, once.
    fn enter() {
        ENTERED.with(|e| {
            let had = e.take();
            if had.is_none() {
                let r = unsafe { blood_thread_enter() };
                assert_eq!(r, 0, "blood_thread_enter");
                e.set(Some(Entered));
            } else {
                e.set(had);
            }
        });
    }

    /// 1 is success; 0 is what an export returns when it trapped.
    fn status(r: i32) -> Result<(), Refused> {
        match r {
            1 => Ok(()),
            -1 => Err(Refused::Length),
            -2 => Err(Refused::EncapsKey),
            -3 => Err(Refused::DecapsKey),
            0 => panic!("Blood trapped: code {}", unsafe { blood_last_trap_code() }),
            other => panic!("unexpected status {other}"),
        }
    }
    fn verdict(r: i32) -> bool {
        match r {
            1 => true,
            2 => false,
            0 => panic!("Blood trapped: code {}", unsafe { blood_last_trap_code() }),
            other => panic!("unexpected verdict {other}"),
        }
    }

    /// (K, EK_LEN, DK_LEN, CT_LEN) as the Blood package was built.
    pub fn sizes() -> [u32; 4] {
        enter();
        let mut b = [0u8; 16];
        assert_eq!(unsafe { vb_mlkem_sizes(b.as_mut_ptr(), 16) }, 1);
        std::array::from_fn(|i| u32::from_le_bytes(b[4 * i..4 * i + 4].try_into().unwrap()))
    }

    pub fn keygen_into(seed: &[u8], ek: &mut [u8], dk: &mut [u8]) -> Result<(), Refused> {
        enter();
        status(unsafe {
            vb_mlkem_keygen(seed.as_ptr(), seed.len(), ek.as_mut_ptr(), ek.len(), dk.as_mut_ptr(), dk.len())
        })
    }
    pub fn keygen(seed: &[u8; 64]) -> ([u8; EK_LEN], [u8; DK_LEN]) {
        let mut ek = [0u8; EK_LEN];
        let mut dk = [0u8; DK_LEN];
        keygen_into(seed, &mut ek, &mut dk).expect("keygen");
        (ek, dk)
    }
    pub fn check_ek(ek: &[u8]) -> bool {
        enter();
        verdict(unsafe { vb_mlkem_check_ek(ek.as_ptr(), ek.len()) })
    }
    pub fn check_dk(dk: &[u8]) -> bool {
        enter();
        verdict(unsafe { vb_mlkem_check_dk(dk.as_ptr(), dk.len()) })
    }
    pub fn encaps_into(ek: &[u8], m: &[u8], ct: &mut [u8], ss: &mut [u8]) -> Result<(), Refused> {
        enter();
        status(unsafe {
            vb_mlkem_encaps(ek.as_ptr(), ek.len(), m.as_ptr(), m.len(), ct.as_mut_ptr(), ct.len(), ss.as_mut_ptr(), ss.len())
        })
    }
    pub fn encaps(ek: &[u8; EK_LEN], m: &[u8; 32]) -> Result<([u8; CT_LEN], [u8; SS_LEN]), Refused> {
        let mut ct = [0u8; CT_LEN];
        let mut ss = [0u8; SS_LEN];
        encaps_into(ek, m, &mut ct, &mut ss)?;
        Ok((ct, ss))
    }
    /// With the FIPS 203 7.3 checks (lengths, the key's hash).
    pub fn decaps_into(dk: &[u8], ct: &[u8], ss: &mut [u8]) -> Result<(), Refused> {
        enter();
        status(unsafe { vb_mlkem_decaps(dk.as_ptr(), dk.len(), ct.as_ptr(), ct.len(), ss.as_mut_ptr(), ss.len()) })
    }
    pub fn decaps(dk: &[u8; DK_LEN], ct: &[u8; CT_LEN]) -> Result<[u8; SS_LEN], Refused> {
        let mut ss = [0u8; SS_LEN];
        decaps_into(dk, ct, &mut ss)?;
        Ok(ss)
    }
    /// Lengths checked only, as libcrux's `decapsulate`.
    pub fn decaps_internal(dk: &[u8; DK_LEN], ct: &[u8; CT_LEN]) -> [u8; SS_LEN] {
        enter();
        let mut ss = [0u8; SS_LEN];
        status(unsafe {
            vb_mlkem_decaps_internal(dk.as_ptr(), dk.len(), ct.as_ptr(), ct.len(), ss.as_mut_ptr(), ss.len())
        })
        .expect("decaps_internal");
        ss
    }
}

/// libcrux-ml-kem 0.0.12. `Multiplexed` is what Vulti's core calls
/// (`mlkem768::*`: NEON on this Mac), `Portable` its portable code.
pub mod reference {
    use super::*;
    use libcrux_ml_kem::mlkem768::{self, MlKem768Ciphertext, MlKem768PrivateKey, MlKem768PublicKey};

    #[derive(Clone, Copy, Debug, PartialEq, Eq)]
    pub enum Flavor {
        Multiplexed,
        Portable,
        #[cfg(target_arch = "aarch64")]
        Neon,
    }

    pub fn keygen(f: Flavor, seed: &[u8; 64]) -> ([u8; EK_LEN], [u8; DK_LEN]) {
        let pair = match f {
            Flavor::Multiplexed => mlkem768::generate_key_pair(*seed),
            Flavor::Portable => mlkem768::portable::generate_key_pair(*seed),
            #[cfg(target_arch = "aarch64")]
            Flavor::Neon => mlkem768::neon::generate_key_pair(*seed),
        };
        (*pair.pk(), *pair.sk())
    }
    pub fn check_ek(f: Flavor, ek: &[u8; EK_LEN]) -> bool {
        let k = MlKem768PublicKey::from(*ek);
        match f {
            Flavor::Multiplexed => mlkem768::validate_public_key(&k),
            Flavor::Portable => mlkem768::portable::validate_public_key(&k),
            #[cfg(target_arch = "aarch64")]
            Flavor::Neon => mlkem768::neon::validate_public_key(&k),
        }
    }
    /// libcrux's private key check (the hash of the embedded ek).
    pub fn check_dk(dk: &[u8; DK_LEN], ct: &[u8; CT_LEN]) -> bool {
        mlkem768::validate_private_key(&MlKem768PrivateKey::from(*dk), &MlKem768Ciphertext::from(*ct))
    }
    pub fn encaps(f: Flavor, ek: &[u8; EK_LEN], m: &[u8; 32]) -> ([u8; CT_LEN], [u8; SS_LEN]) {
        let k = MlKem768PublicKey::from(*ek);
        let (ct, ss) = match f {
            Flavor::Multiplexed => mlkem768::encapsulate(&k, *m),
            Flavor::Portable => mlkem768::portable::encapsulate(&k, *m),
            #[cfg(target_arch = "aarch64")]
            Flavor::Neon => mlkem768::neon::encapsulate(&k, *m),
        };
        (*ct.as_slice(), ss)
    }
    pub fn decaps(f: Flavor, dk: &[u8; DK_LEN], ct: &[u8; CT_LEN]) -> [u8; SS_LEN] {
        let k = MlKem768PrivateKey::from(*dk);
        let c = MlKem768Ciphertext::from(*ct);
        match f {
            Flavor::Multiplexed => mlkem768::decapsulate(&k, &c),
            Flavor::Portable => mlkem768::portable::decapsulate(&k, &c),
            #[cfg(target_arch = "aarch64")]
            Flavor::Neon => mlkem768::neon::decapsulate(&k, &c),
        }
    }
    /// J(z || c): the implicit-rejection secret, computed apart from both.
    pub fn rejection(dk: &[u8; DK_LEN], ct: &[u8; CT_LEN]) -> [u8; SS_LEN] {
        let mut input = [0u8; 32 + CT_LEN];
        input[..32].copy_from_slice(&dk[DK_LEN - 32..]);
        input[32..].copy_from_slice(ct);
        libcrux_sha3::shake256::<32>(&input)
    }
}

/// xoshiro256** seeded through splitmix64: deterministic, so any failure
/// replays from (seed, iteration).
pub struct Rng([u64; 4]);

impl Rng {
    pub fn new(seed: u64) -> Self {
        let mut x = seed;
        let mut next = || {
            x = x.wrapping_add(0x9e37_79b9_7f4a_7c15);
            let mut z = x;
            z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
            z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
            z ^ (z >> 31)
        };
        Rng([next(), next(), next(), next()])
    }
    pub fn next(&mut self) -> u64 {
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
    /// Uniform enough in 0..n for test choices.
    pub fn below(&mut self, n: usize) -> usize {
        (self.next() % n as u64) as usize
    }
    pub fn fill(&mut self, out: &mut [u8]) {
        for chunk in out.chunks_mut(8) {
            let v = self.next().to_le_bytes();
            chunk.copy_from_slice(&v[..chunk.len()]);
        }
    }
    pub fn bytes<const N: usize>(&mut self) -> [u8; N] {
        let mut b = [0u8; N];
        self.fill(&mut b);
        b
    }
}

/// The count a test runs: `MLKEM_N`, or the default.
pub fn count(default: usize) -> usize {
    std::env::var("MLKEM_N").ok().and_then(|s| s.parse().ok()).unwrap_or(default)
}
