//! EXPERIMENT (reports/crypto/keys.md). Three sides of the same operations:
//!
//! * [`blood`]: what blood/keys exports (`vk_*`), and its test mode (`vkt_*`);
//! * [`rust`]: the crates Vulti's core calls, in the shapes crypto-seam calls
//!   them (crypto-seam/src/lib.rs), with crypto-seam's test stream;
//! * [`seam`]: crypto-seam itself, the built test-mode library
//!   target/crypto/libvulti_crypto.dylib, loaded at run time when it is there.
//!
//! Nothing here prints a key, a nonce or a plaintext: a failing case is named
//! by its seed and number, which replay it.

pub mod scan;

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const WRONG_KIND: i64 = -104;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const NO_RANDOM: i64 = -121;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;

pub mod blood {
    use super::TRAPPED;

    extern "C" {
        fn vk_random(o: *mut u8, ol: usize) -> i64;
        fn vk_file_key_hex(o: *mut u8, ol: usize) -> i64;
        fn vk_hex_round(t: *const u8, tl: usize, o: *mut u8, ol: usize) -> i64;
        fn vk_hmac(k: *const u8, kl: usize, d: *const u8, dl: usize, o: *mut u8, ol: usize) -> i64;
        fn vk_hmac_verify(k: *const u8, kl: usize, d: *const u8, dl: usize, t: *const u8, tl: usize) -> i64;
        fn vk_same(a: *const u8, al: usize, b: *const u8, bl: usize) -> i64;
        fn vk_hkdf_tag(s: *const u8, sl: usize, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
        fn vk_hkdf_key_hmac(
            s: *const u8, sl: usize, i: *const u8, il: usize, d: *const u8, dl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vk_hkdf_key_hex(s: *const u8, sl: usize, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
        fn vk_hkdf_key_open(
            s: *const u8, sl: usize, i: *const u8, il: usize, a: *const u8, al: usize,
            c: *const u8, cl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vk_seal(
            k: *const u8, kl: usize, a: *const u8, al: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vk_open(
            k: *const u8, kl: usize, a: *const u8, al: usize, s: *const u8, sl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vk_sha256(d: *const u8, dl: usize, cut: u64, o: *mut u8, ol: usize) -> i64;
        fn vk_pbkdf2(p: *const u8, pl: usize, s: *const u8, sl: usize, n: u32, o: *mut u8, ol: usize) -> i64;
        fn vk_stretch(p: *const u8, pl: usize, s: *const u8, sl: usize, log2: u8, o: *mut u8, ol: usize) -> i64;

        fn vkt_random(s: *const u8, sl: usize, at: u64, o: *mut u8, ol: usize) -> i64;
        fn vkt_file_key_hex(s: *const u8, sl: usize, at: u64, o: *mut u8, ol: usize) -> i64;
        fn vkt_seal(
            s: *const u8, sl: usize, at: u64, k: *const u8, kl: usize, a: *const u8, al: usize,
            p: *const u8, pl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vkt_new_key_seal(
            s: *const u8, sl: usize, a: *const u8, al: usize, p: *const u8, pl: usize,
            k: *mut u8, kl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vkt_no_random(which: u64, k: *const u8, kl: usize, o: *mut u8, ol: usize) -> i64;
        fn vkt_leak_heap(t: *const u8, tl: usize) -> i64;
        fn vkt_leak_key(t: *const u8, tl: usize) -> i64;
        fn vkt_probe_key(t: *const u8, tl: usize) -> i64;
        fn vkt_probe_stack(t: *const u8, tl: usize) -> i64;
        fn vkt_probe_released(t: *const u8, tl: usize, wiped: u64) -> i64;
        fn vkt_probe_derived(s: *const u8, sl: usize, i: *const u8, il: usize) -> i64;
        fn vkt_leak_stack(t: *const u8, tl: usize) -> i64;

        fn blood_last_trap_code() -> i32;
    }

    /// The code of the call that just returned on this thread, or TRAPPED.
    fn checked(r: i64) -> i64 {
        if unsafe { blood_last_trap_code() } != 0 { TRAPPED } else { r }
    }

    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    /// The system's random bytes.
    pub fn random(out: &mut [u8]) -> i64 {
        checked(unsafe { vk_random(out.as_mut_ptr(), out.len()) })
    }

    /// A new file key from the system's random bytes, as hex.
    pub fn file_key_hex(out: &mut [u8]) -> i64 {
        checked(unsafe { vk_file_key_hex(out.as_mut_ptr(), out.len()) })
    }

    /// Hex to a key and back to hex.
    pub fn hex_round(text: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe { vk_hex_round(text.as_ptr(), text.len(), out.as_mut_ptr(), out.len()) })
    }

    pub fn hmac(key_hex: &[u8], data: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_hmac(key_hex.as_ptr(), key_hex.len(), data.as_ptr(), data.len(), out.as_mut_ptr(), out.len())
        })
    }

    pub fn hmac_verify(key_hex: &[u8], data: &[u8], tag: &[u8]) -> i64 {
        checked(unsafe {
            vk_hmac_verify(key_hex.as_ptr(), key_hex.len(), data.as_ptr(), data.len(), tag.as_ptr(), tag.len())
        })
    }

    /// 1 when the two keys are the same bytes, 0 when not.
    pub fn same(a_hex: &[u8], b_hex: &[u8]) -> i64 {
        checked(unsafe { vk_same(a_hex.as_ptr(), a_hex.len(), b_hex.as_ptr(), b_hex.len()) })
    }

    pub fn hkdf_tag(shared: &[u8], info: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_hkdf_tag(shared.as_ptr(), shared.len(), info.as_ptr(), info.len(), out.as_mut_ptr(), out.len())
        })
    }

    /// HMAC of `data` under the key derived from `shared` and `info`.
    pub fn hkdf_key_hmac(shared: &[u8], info: &[u8], data: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_hkdf_key_hmac(
                shared.as_ptr(), shared.len(), info.as_ptr(), info.len(), data.as_ptr(), data.len(),
                out.as_mut_ptr(), out.len(),
            )
        })
    }

    pub fn hkdf_key_hex(shared: &[u8], info: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_hkdf_key_hex(shared.as_ptr(), shared.len(), info.as_ptr(), info.len(), out.as_mut_ptr(), out.len())
        })
    }

    pub fn hkdf_key_open(shared: &[u8], info: &[u8], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_hkdf_key_open(
                shared.as_ptr(), shared.len(), info.as_ptr(), info.len(), aad.as_ptr(), aad.len(),
                sealed.as_ptr(), sealed.len(), out.as_mut_ptr(), out.len(),
            )
        })
    }

    /// With a nonce from the system.
    pub fn seal(key_hex: &[u8], aad: &[u8], plain: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_seal(
                key_hex.as_ptr(), key_hex.len(), aad.as_ptr(), aad.len(), plain.as_ptr(), plain.len(),
                out.as_mut_ptr(), out.len(),
            )
        })
    }

    pub fn open(key_hex: &[u8], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_open(
                key_hex.as_ptr(), key_hex.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(),
                out.as_mut_ptr(), out.len(),
            )
        })
    }

    /// In two parts when `cut` is inside the data.
    pub fn sha256(data: &[u8], cut: u64, out: &mut [u8]) -> i64 {
        checked(unsafe { vk_sha256(data.as_ptr(), data.len(), cut, out.as_mut_ptr(), out.len()) })
    }

    pub fn pbkdf2(pass: &[u8], salt: &[u8], iterations: u32, out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_pbkdf2(pass.as_ptr(), pass.len(), salt.as_ptr(), salt.len(), iterations, out.as_mut_ptr(), out.len())
        })
    }

    pub fn stretch(pass: &[u8], salt: &[u8], log2: u8, out: &mut [u8]) -> i64 {
        checked(unsafe {
            vk_stretch(pass.as_ptr(), pass.len(), salt.as_ptr(), salt.len(), log2, out.as_mut_ptr(), out.len())
        })
    }

    /// TEST MODE: the stream of `seed` from its byte `at`.
    pub fn t_random(seed: &[u8], at: u64, out: &mut [u8]) -> i64 {
        checked(unsafe { vkt_random(seed.as_ptr(), seed.len(), at, out.as_mut_ptr(), out.len()) })
    }

    pub fn t_file_key_hex(seed: &[u8], at: u64, out: &mut [u8]) -> i64 {
        checked(unsafe { vkt_file_key_hex(seed.as_ptr(), seed.len(), at, out.as_mut_ptr(), out.len()) })
    }

    pub fn t_seal(seed: &[u8], at: u64, key_hex: &[u8], aad: &[u8], plain: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vkt_seal(
                seed.as_ptr(), seed.len(), at, key_hex.as_ptr(), key_hex.len(), aad.as_ptr(), aad.len(),
                plain.as_ptr(), plain.len(), out.as_mut_ptr(), out.len(),
            )
        })
    }

    /// A new key and a seal under it, from one stream.
    pub fn t_new_key_seal(seed: &[u8], aad: &[u8], plain: &[u8], key_out: &mut [u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vkt_new_key_seal(
                seed.as_ptr(), seed.len(), aad.as_ptr(), aad.len(), plain.as_ptr(), plain.len(),
                key_out.as_mut_ptr(), key_out.len(), out.as_mut_ptr(), out.len(),
            )
        })
    }

    /// CONTROL: leaves the bytes of `text` (hex) in freed heap memory.
    pub fn t_leak_heap(text: &[u8]) -> i64 {
        checked(unsafe { vkt_leak_heap(text.as_ptr(), text.len()) })
    }

    /// CONTROL: a key released without its wipe.
    pub fn t_leak_key(key_hex: &[u8]) -> i64 {
        checked(unsafe { vkt_leak_key(key_hex.as_ptr(), key_hex.len()) })
    }

    /// Makes the key and calls [`super::probe`]'s hook while it is held:
    /// with 1 before the key is used, with 2 after an HMAC under it.
    pub fn t_probe_key(key_hex: &[u8]) -> i64 {
        checked(unsafe { vkt_probe_key(key_hex.as_ptr(), key_hex.len()) })
    }

    /// Releases the key with its wipe (hook 5) or without (hook 6), and
    /// calls the hook before returning.
    pub fn t_probe_released(key_hex: &[u8], wiped: bool) -> i64 {
        checked(unsafe { vkt_probe_released(key_hex.as_ptr(), key_hex.len(), wiped as u64) })
    }

    /// CONTROL: decodes `text` into an array on Blood's stack, calls the
    /// hook with 7 while it is live, returns without wiping it.
    pub fn t_probe_stack(text: &[u8]) -> i64 {
        checked(unsafe { vkt_probe_stack(text.as_ptr(), text.len()) })
    }

    /// Derives a key and calls the hook with 3 while it and the shared
    /// secret are held.
    pub fn t_probe_derived(shared: &[u8], info: &[u8]) -> i64 {
        checked(unsafe { vkt_probe_derived(shared.as_ptr(), shared.len(), info.as_ptr(), info.len()) })
    }

    /// CONTROL: leaves the bytes of `text` (hex) on the stack.
    pub fn t_leak_stack(text: &[u8]) -> i64 {
        checked(unsafe { vkt_leak_stack(text.as_ptr(), text.len()) })
    }

    /// A system without random bytes: 0 random, 1 a file key, 2 seal.
    pub fn t_no_random(which: u64, key_hex: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe { vkt_no_random(which, key_hex.as_ptr(), key_hex.len(), out.as_mut_ptr(), out.len()) })
    }
}

pub mod rust {
    use chacha20poly1305::aead::{AeadInPlace, KeyInit};
    use chacha20poly1305::{Tag, XChaCha20Poly1305, XNonce};
    use hkdf::Hkdf;
    use hmac::{Hmac, Mac};
    use sha2::block_api::compress256;
    use sha2::{Digest, Sha256};

    /// crypto-seam/src/test_mode.rs's `Stream`, to the letter: the seed
    /// itself, then SHA-256 of the seed and a counter (u64, little-endian).
    #[derive(Clone)]
    pub struct Stream {
        seed: Vec<u8>,
        at: usize,
        block: [u8; 32],
    }

    impl Stream {
        pub fn new(seed: &[u8]) -> Self {
            Self { seed: seed.to_vec(), at: 0, block: [0; 32] }
        }

        /// The stream from its byte `at` on.
        pub fn from(seed: &[u8], at: u64) -> Self {
            let mut s = Self::new(seed);
            for _ in 0..at {
                s.next();
            }
            s
        }

        fn next(&mut self) -> u8 {
            let at = self.at;
            self.at += 1;
            if at < self.seed.len() {
                return self.seed[at];
            }
            let at = at - self.seed.len();
            if at % 32 == 0 {
                self.block =
                    Sha256::new().chain_update(&self.seed).chain_update((at as u64 / 32).to_le_bytes()).finalize().into();
            }
            self.block[at % 32]
        }

        pub fn fill(&mut self, dst: &mut [u8]) {
            dst.iter_mut().for_each(|b| *b = self.next());
        }
    }

    /// vc_file_key_random then vc_file_key_to_hex.
    pub fn file_key_hex(rng: &mut Stream) -> [u8; 64] {
        let mut k = [0u8; 32];
        rng.fill(&mut k);
        let mut out = [0u8; 64];
        hex::encode_to_slice(k, &mut out).unwrap();
        out
    }

    /// vc_file_key_from_hex then vc_file_key_to_hex: the digits, or None for
    /// VC_MALFORMED.
    pub fn hex_round(text: &[u8]) -> Option<[u8; 64]> {
        let mut k = [0u8; 32];
        hex::decode_to_slice(text, &mut k).ok()?;
        let mut out = [0u8; 64];
        hex::encode_to_slice(k, &mut out).unwrap();
        Some(out)
    }

    pub fn key_of(key_hex: &[u8]) -> [u8; 32] {
        let mut k = [0u8; 32];
        hex::decode_to_slice(key_hex, &mut k).expect("a key the harness made");
        k
    }

    /// vc_xchacha_seal: the nonce is the next 24 bytes of `rng`.
    pub fn seal(key: &[u8; 32], rng: &mut Stream, aad: &[u8], plain: &[u8], out: &mut [u8]) -> usize {
        let n = plain.len() + 40;
        let (nonce, rest) = out[..n].split_at_mut(24);
        let (body, tag) = rest.split_at_mut(plain.len());
        rng.fill(nonce);
        body.copy_from_slice(plain);
        let t = XChaCha20Poly1305::new(key.into())
            .encrypt_in_place_detached(XNonce::from_slice(nonce), aad, body)
            .expect("a length ChaCha20 takes");
        tag.copy_from_slice(&t);
        n
    }

    /// vc_xchacha_open: the plaintext into `out[..sealed.len() - 40]`, or
    /// the code.
    pub fn open(key: &[u8; 32], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> i64 {
        let Some(n) = sealed.len().checked_sub(40) else { return super::MALFORMED };
        let Some(o) = out.get_mut(..n) else { return super::TOO_SMALL };
        let (nonce, rest) = sealed.split_at(24);
        let (body, tag) = rest.split_at(n);
        o.copy_from_slice(body);
        if XChaCha20Poly1305::new(key.into())
            .decrypt_in_place_detached(XNonce::from_slice(nonce), aad, o, Tag::from_slice(tag))
            .is_err()
        {
            o.fill(0);
            return super::DECRYPT;
        }
        n as i64
    }

    /// vc_hmac_sha256.
    pub fn hmac(key: &[u8], data: &[u8]) -> [u8; 32] {
        let mut m = <Hmac<Sha256> as hmac::KeyInit>::new_from_slice(key).expect("any key length is valid");
        m.update(data);
        m.finalize().into_bytes().into()
    }

    /// vc_hmac_sha256_verify.
    pub fn hmac_verify(key: &[u8], data: &[u8], tag: &[u8]) -> bool {
        let mut m = <Hmac<Sha256> as hmac::KeyInit>::new_from_slice(key).expect("any key length is valid");
        m.update(data);
        m.verify_slice(tag).is_ok()
    }

    /// vc_hkdf_tag and vc_hkdf_key: `Hkdf::<Sha256>::new(None, shared).expand(info, 32)`.
    pub fn hkdf32(shared: &[u8], info: &[u8]) -> [u8; 32] {
        let mut out = [0u8; 32];
        Hkdf::<Sha256>::new(None, shared).expand(info, &mut out).expect("32 bytes");
        out
    }

    pub fn sha256(data: &[u8]) -> [u8; 32] {
        Sha256::digest(data).into()
    }

    /// The same, handed over in two parts, as `blood::sha256` does with `cut`.
    pub fn sha256_parts(data: &[u8], cut: usize) -> [u8; 32] {
        Sha256::new().chain_update(&data[..cut]).chain_update(&data[cut..]).finalize().into()
    }

    /// The key XChaCha20 gives ChaCha20: HChaCha20 of the key and the first
    /// 16 bytes of the nonce.
    pub fn subkey(key: &[u8; 32], nonce: &[u8]) -> [u8; 32] {
        let n: [u8; 16] = nonce[..16].try_into().unwrap();
        chacha20::hchacha::<chacha20::cipher::consts::U10>(key.into(), (&n).into()).into()
    }

    /// The key between HKDF's two steps, with no salt.
    pub fn hkdf_prk(shared: &[u8]) -> [u8; 32] {
        hmac(&[0u8; 32], shared)
    }

    // ------------------------------------------------------------ PBKDF2
    // vulti-core's emergency.rs (worktrees/align-core), copied to the letter:
    // SHA256_IV, keyed_state, finish and pbkdf2. `zeroize` is left out, which
    // changes no byte of the answer.

    const SHA256_IV: [u32; 8] =
        [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];

    fn keyed_state(key: &[u8; 64], pad: u8) -> [u32; 8] {
        let mut block = [0u8; 64];
        block.iter_mut().zip(key).for_each(|(b, k)| *b = k ^ pad);
        let mut state = SHA256_IV;
        compress256(&mut state, &[block]);
        state
    }

    fn finish(state: &[u32; 8], tail: &[u8; 32]) -> [u8; 32] {
        let mut block = [0u8; 64];
        block[..32].copy_from_slice(tail);
        block[32] = 0x80;
        block[56..].copy_from_slice(&(96u64 * 8).to_be_bytes());
        let mut s = *state;
        compress256(&mut s, &[block]);
        let mut out = [0u8; 32];
        out.chunks_exact_mut(4).zip(s).for_each(|(o, w)| o.copy_from_slice(&w.to_be_bytes()));
        out
    }

    /// emergency.rs's `pbkdf2` (what `stretch` runs): 2^log2 iterations on
    /// the bare compression function.
    pub fn stretch(passphrase: &[u8], salt: &[u8], log2_iterations: u8) -> [u8; 32] {
        let mut key = [0u8; 64];
        if passphrase.len() > 64 {
            key[..32].copy_from_slice(&<Sha256 as sha2::Digest>::digest(passphrase));
        } else {
            key[..passphrase.len()].copy_from_slice(passphrase);
        }
        let inner = keyed_state(&key, 0x36);
        let outer = keyed_state(&key, 0x5c);
        let mut first = <Hmac<Sha256> as hmac::KeyInit>::new_from_slice(passphrase).expect("any key length is valid");
        first.update(salt);
        first.update(&1u32.to_be_bytes());
        let mut u: [u8; 32] = first.finalize().into_bytes().into();
        let mut out = u;
        for _ in 1..(1u32 << log2_iterations) {
            u = finish(&outer, &finish(&inner, &u));
            out.iter_mut().zip(u.iter()).for_each(|(o, x)| *o ^= x);
        }
        out
    }

    /// PBKDF2-HMAC-SHA256 as RFC 8018 writes it, with the `hmac` crate and
    /// any count: emergency.rs's own test calls this `slow`.
    pub fn pbkdf2(passphrase: &[u8], salt: &[u8], iterations: u32) -> [u8; 32] {
        let mac = || <Hmac<Sha256> as hmac::KeyInit>::new_from_slice(passphrase).unwrap();
        let mut m = mac();
        m.update(salt);
        m.update(&1u32.to_be_bytes());
        let mut u: [u8; 32] = m.finalize().into_bytes().into();
        let mut out = u;
        for _ in 1..iterations {
            let mut m = mac();
            m.update(&u);
            u = m.finalize().into_bytes().into();
            out.iter_mut().zip(u.iter()).for_each(|(o, x)| *o ^= x);
        }
        out
    }
}

/// crypto-seam itself (target/crypto/libvulti_crypto.dylib, built with its
/// test mode by crypto-seam/build.sh), loaded at run time. None when it is
/// not built.
pub mod seam {
    use std::ffi::{c_char, c_int, c_void, CString};

    extern "C" {
        fn dlopen(path: *const c_char, mode: c_int) -> *mut c_void;
        fn dlsym(handle: *mut c_void, name: *const c_char) -> *mut c_void;
    }

    type In = (*const u8, usize);

    pub struct Seam {
        release: unsafe extern "C" fn(u64) -> i64,
        live: unsafe extern "C" fn() -> i64,
        random: unsafe extern "C" fn(*mut u8, usize) -> i64,
        test_seed: unsafe extern "C" fn(*const u8, usize) -> i64,
        test_secret: unsafe extern "C" fn(u64, *const u8, usize) -> i64,
        file_key_random: unsafe extern "C" fn() -> i64,
        file_key_from_hex: unsafe extern "C" fn(*const u8, usize) -> i64,
        file_key_to_hex: unsafe extern "C" fn(u64, *mut u8, usize) -> i64,
        hmac: unsafe extern "C" fn(u64, *const u8, usize, *mut u8, usize) -> i64,
        hmac_verify: unsafe extern "C" fn(u64, *const u8, usize, *const u8, usize) -> i64,
        hkdf_tag: unsafe extern "C" fn(u64, *const u8, usize, *mut u8, usize) -> i64,
        hkdf_key: unsafe extern "C" fn(u64, *const u8, usize) -> i64,
        seal: unsafe extern "C" fn(u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> i64,
        open: unsafe extern "C" fn(u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> i64,
    }

    fn p(b: &[u8]) -> In {
        (b.as_ptr(), b.len())
    }

    impl Seam {
        pub fn path() -> std::path::PathBuf {
            std::env::var("VK_SEAM_LIB").map(Into::into).unwrap_or_else(|_| {
                std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/crypto/libvulti_crypto.dylib")
            })
        }

        /// The library, or None when it is not built (then the caller says
        /// so and skips, unless VK_REQUIRE_SEAM=1).
        pub fn load() -> Option<Seam> {
            let path = Self::path();
            if !path.exists() {
                assert!(std::env::var("VK_REQUIRE_SEAM").is_err(), "{} is missing", path.display());
                eprintln!("SKIPPED: {} is not built (crypto-seam/build.sh)", path.display());
                return None;
            }
            let c = CString::new(path.to_str().unwrap()).unwrap();
            let h = unsafe { dlopen(c.as_ptr(), 2) };
            assert!(!h.is_null(), "dlopen {}", path.display());
            let sym = |name: &str| {
                let c = CString::new(name).unwrap();
                let s = unsafe { dlsym(h, c.as_ptr()) };
                assert!(!s.is_null(), "{name} is not in {} (built without test mode?)", path.display());
                s
            };
            unsafe {
                Some(Seam {
                    release: std::mem::transmute(sym("vc_release")),
                    live: std::mem::transmute(sym("vc_live")),
                    random: std::mem::transmute(sym("vc_random")),
                    test_seed: std::mem::transmute(sym("vc_test_seed")),
                    test_secret: std::mem::transmute(sym("vc_test_secret")),
                    file_key_random: std::mem::transmute(sym("vc_file_key_random")),
                    file_key_from_hex: std::mem::transmute(sym("vc_file_key_from_hex")),
                    file_key_to_hex: std::mem::transmute(sym("vc_file_key_to_hex")),
                    hmac: std::mem::transmute(sym("vc_hmac_sha256")),
                    hmac_verify: std::mem::transmute(sym("vc_hmac_sha256_verify")),
                    hkdf_tag: std::mem::transmute(sym("vc_hkdf_tag")),
                    hkdf_key: std::mem::transmute(sym("vc_hkdf_key")),
                    seal: std::mem::transmute(sym("vc_xchacha_seal")),
                    open: std::mem::transmute(sym("vc_xchacha_open")),
                })
            }
        }

        pub fn live(&self) -> i64 {
            unsafe { (self.live)() }
        }

        /// This thread's random bytes are the stream of `seed` from now on;
        /// with an empty seed, the system's again.
        pub fn seed(&self, seed: &[u8]) {
            assert_eq!(unsafe { (self.test_seed)(seed.as_ptr(), seed.len()) }, 0);
        }

        pub fn random(&self, out: &mut [u8]) -> i64 {
            unsafe { (self.random)(out.as_mut_ptr(), out.len()) }
        }

        fn with_key(&self, key_hex: &[u8], f: impl FnOnce(u64) -> i64) -> i64 {
            let k = unsafe { (self.file_key_from_hex)(key_hex.as_ptr(), key_hex.len()) };
            if k < 0 {
                return k;
            }
            let r = f(k as u64);
            assert_eq!(unsafe { (self.release)(k as u64) }, 0);
            r
        }

        fn with_shared(&self, shared: &[u8], f: impl FnOnce(u64) -> i64) -> i64 {
            let s = unsafe { (self.test_secret)(1, shared.as_ptr(), shared.len()) };
            assert!(s > 0);
            let r = f(s as u64);
            assert_eq!(unsafe { (self.release)(s as u64) }, 0);
            r
        }

        pub fn file_key_hex(&self, out: &mut [u8]) -> i64 {
            let k = unsafe { (self.file_key_random)() };
            if k < 0 {
                return k;
            }
            let r = unsafe { (self.file_key_to_hex)(k as u64, out.as_mut_ptr(), out.len()) };
            assert_eq!(unsafe { (self.release)(k as u64) }, 0);
            r
        }

        pub fn hex_round(&self, text: &[u8], out: &mut [u8]) -> i64 {
            self.with_key(text, |k| unsafe { (self.file_key_to_hex)(k, out.as_mut_ptr(), out.len()) })
        }

        pub fn hmac(&self, key_hex: &[u8], data: &[u8], out: &mut [u8]) -> i64 {
            let d = p(data);
            self.with_key(key_hex, |k| unsafe { (self.hmac)(k, d.0, d.1, out.as_mut_ptr(), out.len()) })
        }

        pub fn hmac_verify(&self, key_hex: &[u8], data: &[u8], tag: &[u8]) -> i64 {
            let (d, t) = (p(data), p(tag));
            self.with_key(key_hex, |k| unsafe { (self.hmac_verify)(k, d.0, d.1, t.0, t.1) })
        }

        pub fn hkdf_tag(&self, shared: &[u8], info: &[u8], out: &mut [u8]) -> i64 {
            let i = p(info);
            self.with_shared(shared, |s| unsafe { (self.hkdf_tag)(s, i.0, i.1, out.as_mut_ptr(), out.len()) })
        }

        fn with_derived(&self, shared: &[u8], info: &[u8], f: impl FnOnce(u64) -> i64) -> i64 {
            let i = p(info);
            self.with_shared(shared, |s| {
                let k = unsafe { (self.hkdf_key)(s, i.0, i.1) };
                if k < 0 {
                    return k;
                }
                let r = f(k as u64);
                assert_eq!(unsafe { (self.release)(k as u64) }, 0);
                r
            })
        }

        pub fn hkdf_key_hmac(&self, shared: &[u8], info: &[u8], data: &[u8], out: &mut [u8]) -> i64 {
            let d = p(data);
            self.with_derived(shared, info, |k| unsafe { (self.hmac)(k, d.0, d.1, out.as_mut_ptr(), out.len()) })
        }

        pub fn hkdf_key_hex(&self, shared: &[u8], info: &[u8], out: &mut [u8]) -> i64 {
            self.with_derived(shared, info, |k| unsafe { (self.file_key_to_hex)(k, out.as_mut_ptr(), out.len()) })
        }

        pub fn hkdf_key_open(&self, shared: &[u8], info: &[u8], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> i64 {
            let (a, c) = (p(aad), p(sealed));
            self.with_derived(shared, info, |k| unsafe { (self.open)(k, a.0, a.1, c.0, c.1, out.as_mut_ptr(), out.len()) })
        }

        pub fn seal(&self, key_hex: &[u8], aad: &[u8], plain: &[u8], out: &mut [u8]) -> i64 {
            let (a, q) = (p(aad), p(plain));
            self.with_key(key_hex, |k| unsafe { (self.seal)(k, a.0, a.1, q.0, q.1, out.as_mut_ptr(), out.len()) })
        }

        pub fn open(&self, key_hex: &[u8], aad: &[u8], sealed: &[u8], out: &mut [u8]) -> i64 {
            let (a, c) = (p(aad), p(sealed));
            self.with_key(key_hex, |k| unsafe { (self.open)(k, a.0, a.1, c.0, c.1, out.as_mut_ptr(), out.len()) })
        }
    }
}

/// What Blood's test mode calls while it holds a key (vkt_probe_*).
pub mod probe {
    use std::cell::RefCell;

    thread_local!(static HOOK: RefCell<Option<Box<dyn FnMut(u64)>>> = const { RefCell::new(None) });

    /// Runs `f` with `hook` as what a probe calls on this thread.
    pub fn with<R>(hook: impl FnMut(u64) + 'static, f: impl FnOnce() -> R) -> R {
        HOOK.set(Some(Box::new(hook)));
        let r = f();
        HOOK.set(None);
        r
    }

    #[no_mangle]
    pub extern "C" fn vk_test_probe(what: u64) {
        HOOK.with_borrow_mut(|h| {
            if let Some(h) = h {
                h(what)
            }
        });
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

    /// `min` to `max` random bytes.
    pub fn some(&mut self, min: u64, max: u64) -> Vec<u8> {
        let n = min + self.upto(max - min);
        self.bytes(n as usize)
    }

    /// 32 random bytes as 64 hex digits, lower case: a key as the harness
    /// gives one.
    pub fn key_hex(&mut self) -> Vec<u8> {
        hex::encode(self.bytes(32)).into_bytes()
    }
}

/// A number from the environment, decimal or 0x hex.
pub fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

/// Counts mismatches and keeps the first 50, each with what replays it.
pub struct Tally {
    pub seed: u64,
    pub test: &'static str,
    pub mismatches: u64,
    notes: Vec<String>,
}

impl Tally {
    pub fn new(test: &'static str, seed: u64) -> Self {
        Tally { seed, test, mismatches: 0, notes: Vec::new() }
    }

    pub fn note(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.notes.len() < 50 {
            self.notes.push(format!(
                "case {i} (VK_SEED={:#x} VK_FIRST={i} VK_CASES=1 … --test differential {}): {what}: {detail}",
                self.seed, self.test
            ));
        }
    }

    /// `a` must equal `b`; says only where they differ, never the bytes.
    pub fn same(&mut self, i: u64, what: &str, a: &[u8], b: &[u8]) {
        if a != b {
            let at = a.iter().zip(b).position(|(x, y)| x != y).unwrap_or(a.len().min(b.len()));
            self.note(i, what, format!("lengths {} and {}, first difference at byte {at}", a.len(), b.len()));
        }
    }

    pub fn code(&mut self, i: u64, what: &str, got: i64, want: i64) {
        if got != want {
            self.note(i, what, format!("answered {got}, expected {want}"));
        }
    }

    pub fn finish(self) {
        for n in &self.notes {
            eprintln!("MISMATCH {n}");
        }
        assert_eq!(self.mismatches, 0, "{}: {} mismatches", self.test, self.mismatches);
    }
}
