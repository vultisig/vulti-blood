//! For harnesses only (the feature `test-mode`): random bytes that can be
//! repeated, a device key in memory, a secret from the caller's bytes, and
//! the panics a caller cannot cause.

use crate::table::{self, Kind};
use crate::{code, guard, input, output, put_point, VC_BAD_ARG, VC_MALFORMED};
use rand_core::{TryCryptoRng, TryRng};
use sha2::{Digest, Sha256};
use std::cell::RefCell;
use std::convert::Infallible;
use vulti_core::quick::SoftwareDeviceKey;
use zeroize::Zeroizing;

/// A stream made from a seed: the seed itself, then SHA-256 of the seed and
/// a counter (u64, little-endian), 0, 1, 2 and on. A test that needs a nonce
/// of its choice makes it the seed's start.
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

    fn next(&mut self) -> u8 {
        let at = self.at;
        self.at += 1;
        if at < self.seed.len() {
            return self.seed[at];
        }
        let at = at - self.seed.len();
        if at.is_multiple_of(32) {
            self.block = Sha256::new().chain_update(&self.seed).chain_update((at as u64 / 32).to_le_bytes()).finalize().into();
        }
        self.block[at % 32]
    }
}

/// The Rust side of a comparison draws from the same stream, as `OsRng` does.
impl TryRng for Stream {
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
        dst.iter_mut().for_each(|b| *b = self.next());
        Ok(())
    }
}

impl TryCryptoRng for Stream {}

thread_local!(static STREAM: RefCell<Option<Stream>> = const { RefCell::new(None) });

/// Fills `dst` from this thread's stream; false when it has none.
pub(crate) fn fill(dst: &mut [u8]) -> bool {
    STREAM.with_borrow_mut(|s| match s {
        Some(s) => s.try_fill_bytes(dst).is_ok(),
        None => false,
    })
}

/// From now on this thread's random bytes are the stream of `seed`; with an
/// empty seed, the system's again.
///
/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_test_seed(seed: *const u8, seed_len: usize) -> i64 {
    guard(|| {
        let seed = input(seed, seed_len)?;
        STREAM.set((!seed.is_empty()).then(|| Stream::new(seed)));
        Ok(0)
    })
}

/// A device key from its 32 bytes (`SoftwareDeviceKey::from_bytes`).
///
/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_test_device(secret: *const u8, secret_len: usize) -> i64 {
    guard(|| {
        let bytes: [u8; 32] = input(secret, secret_len)?.try_into().map_err(|_| VC_BAD_ARG)?;
        let key = SoftwareDeviceKey::from_bytes(bytes).map_err(code)?;
        table::add(Kind::Device(Box::new(key)))
    })
}

/// The public half of the device key of these 32 bytes.
///
/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_test_device_public(secret: *const u8, secret_len: usize, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(secret, secret_len)])?;
        let bytes: [u8; 32] = input(secret, secret_len)?.try_into().map_err(|_| VC_BAD_ARG)?;
        put_point(&SoftwareDeviceKey::from_bytes(bytes).and_then(|k| k.public_key()).map_err(code)?, o)
    })
}

/// A secret from the caller's bytes, for known answers: `kind` 0 a key, 1 a
/// device key's answer.
///
/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_test_secret(kind: u64, bytes: *const u8, bytes_len: usize) -> i64 {
    guard(|| {
        let bytes = Zeroizing::new(input(bytes, bytes_len)?.to_vec());
        match kind {
            0 => table::add(Kind::Key { bytes, exportable: false }),
            1 => table::add(Kind::Shared(bytes)),
            _ => Err(VC_MALFORMED),
        }
    })
}

/// Panics below the boundary: what a caller sees of a fault in here. `how`
/// 0 a plain panic, 1 no random bytes, 2 a panic whose payload panics when
/// it is dropped.
#[no_mangle]
pub extern "C" fn vc_test_panic(how: u64) -> i64 {
    struct Bomb;
    impl Drop for Bomb {
        fn drop(&mut self) {
            panic!("dropped");
        }
    }
    guard(|| match how {
        0 => panic!("a test's"),
        1 => std::panic::panic_any(crate::rng::NoRandom),
        _ => std::panic::panic_any(Bomb),
    })
}
