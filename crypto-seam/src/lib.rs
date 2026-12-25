//! The reverse seam (seam/crypto.h, reports/phase-6/seam.md): Vulti's
//! cryptography as C functions, for a core written in Blood.
//!
//! Nothing here is a construction of its own. Each function checks its
//! arguments, then calls one existing function of `vulti-core` or of the
//! crate `vulti-core` itself calls, with the parameters it uses there.
//!
//! What a caller gives is checked before anything is done with it, and a
//! panic below a function ends in [`guard`]: no call can unwind into C.

mod rng;
mod table;

pub use rng::SeamRng;
use table::{HashState, Kind};

use chacha20poly1305::aead::{AeadInPlace, KeyInit};
use chacha20poly1305::{Tag, XChaCha20Poly1305, XNonce};
use hkdf::Hkdf;
use hmac::{Hmac, Mac};
use p256::elliptic_curve::sec1::ToSec1Point;
use p256::hash2curve::GroupDigest;
use p256::{NistP256, PublicKey};
use rand_core::Rng;
use sha2::{Digest, Sha256};
use std::ffi::c_void;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Mutex;
use vulti_core::quick::DeviceKey;
use vulti_core::Error;
use zeroize::{Zeroize, Zeroizing};

type Code = i64;

/// The layout of this seam: a change that breaks a caller raises it.
pub const VERSION: i64 = 1;

pub const VC_BAD_ARG: Code = -101;
pub const VC_TOO_SMALL: Code = -102;
pub const VC_BAD_HANDLE: Code = -103;
pub const VC_WRONG_KIND: Code = -104;
pub const VC_FULL: Code = -105;
pub const VC_MALFORMED: Code = -111;
pub const VC_DECRYPT: Code = -112;
pub const VC_BAD_POINT: Code = -113;
pub const VC_BAD_INPUT: Code = -114;
pub const VC_DEVICE: Code = -115;
pub const VC_NO_RANDOM: Code = -121;
pub const VC_INTERNAL: Code = -122;

const NONCE: usize = 24;
const TAG: usize = 16;
const KEY: usize = 32;
const POINT: usize = 33;
/// The same uncompressed.
const WHOLE_POINT: usize = 65;
/// The ephemeral point and the tag: what `vulti_core::seal` adds.
const SEAL_OVERHEAD: usize = POINT + TAG;
/// The most random bytes one call gives.
const MAX_RANDOM: usize = 1 << 20;

/// Runs one call: its result, or the code of what went wrong.
fn guard(f: impl FnOnce() -> Result<i64, Code>) -> i64 {
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(Ok(n)) => n,
        Ok(Err(code)) => code,
        Err(why) => {
            let code = if why.is::<rng::NoRandom>() { VC_NO_RANDOM } else { VC_INTERNAL };
            // What a panic carries can panic when it is dropped.
            std::mem::forget(why);
            code
        }
    }
}

/// `guard` for what makes a cipher of a key: the ciphers are handed from one
/// place of the stack to the next and wipe only the last, so the stretch of
/// stack they were on is written over once they are gone.
fn guard_and_clear(f: impl FnOnce() -> Result<i64, Code>) -> i64 {
    #[inline(never)]
    fn below<F: FnOnce() -> Result<i64, Code>>(f: F) -> i64 {
        guard(f)
    }
    #[inline(never)]
    fn clear() {
        std::hint::black_box(&mut [0u8; 4096]);
    }
    let n = below(f);
    clear();
    n
}

/// How an error of the core comes out.
fn code(e: Error) -> Code {
    match e {
        Error::Malformed => VC_MALFORMED,
        Error::Decrypt => VC_DECRYPT,
        Error::BadPoint => VC_BAD_POINT,
        Error::DeviceKey(_) => VC_DEVICE,
        _ => VC_INTERNAL,
    }
}

// -------------------------------------------------------------- arguments

/// Whether `n` bytes at `p` can be a slice at all.
fn fits(p: *const u8, n: usize) -> bool {
    n == 0 || (!p.is_null() && n <= isize::MAX as usize && (p as usize).checked_add(n).is_some())
}

/// An input.
///
/// # Safety
/// `p` is null, or valid for reading `n` bytes until the call ends.
unsafe fn input<'a>(p: *const u8, n: usize) -> Result<&'a [u8], Code> {
    match (n, fits(p, n)) {
        (_, false) => Err(VC_BAD_ARG),
        (0, _) => Ok(&[]),
        _ => Ok(std::slice::from_raw_parts(p, n)),
    }
}

/// An output, which may share no byte with any of `inputs`.
///
/// # Safety
/// `p` is null, or valid for writing `n` bytes until the call ends.
unsafe fn output<'a>(p: *mut u8, n: usize, inputs: &[(*const u8, usize)]) -> Result<&'a mut [u8], Code> {
    if !fits(p, n) {
        return Err(VC_BAD_ARG);
    }
    if n == 0 {
        return Ok(&mut []);
    }
    let start = p as usize;
    for &(q, m) in inputs {
        let q = q as usize;
        if m != 0 && start < q.saturating_add(m) && q < start + n {
            return Err(VC_BAD_ARG);
        }
    }
    Ok(std::slice::from_raw_parts_mut(p, n))
}

fn point(bytes: &[u8]) -> Result<PublicKey, Code> {
    PublicKey::from_sec1_bytes(bytes).map_err(|_| VC_BAD_POINT)
}

/// Whole into room for that, for whoever hands the point back: reading a short
/// one takes a square root.
fn put_point(p: &PublicKey, out: &mut [u8]) -> Result<i64, Code> {
    if out.len() >= WHOLE_POINT {
        return put(p.to_sec1_point(false).as_bytes(), out);
    }
    out.get_mut(..POINT).ok_or(VC_TOO_SMALL)?.copy_from_slice(p.to_sec1_point(true).as_bytes());
    Ok(POINT as i64)
}

fn put(bytes: &[u8], out: &mut [u8]) -> Result<i64, Code> {
    out.get_mut(..bytes.len()).ok_or(VC_TOO_SMALL)?.copy_from_slice(bytes);
    Ok(bytes.len() as i64)
}

// ---------------------------------------------------------------- handles

#[no_mangle]
pub extern "C" fn vc_version() -> i64 {
    VERSION
}

#[no_mangle]
pub extern "C" fn vc_release(handle: u64) -> i64 {
    guard(|| table::release(handle).map(|()| 0))
}

#[no_mangle]
pub extern "C" fn vc_mark() -> i64 {
    guard(table::mark)
}

#[no_mangle]
pub extern "C" fn vc_release_since(mark: u64) -> i64 {
    guard(|| Ok(table::release_since(mark)))
}

#[no_mangle]
pub extern "C" fn vc_live() -> i64 {
    guard(|| Ok(table::live()))
}

// ------------------------------------------------------------- randomness

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_random(out: *mut u8, out_len: usize) -> i64 {
    guard(|| {
        let out = output(out, out_len, &[])?;
        if out.len() > MAX_RANDOM {
            return Err(VC_BAD_ARG);
        }
        SeamRng.fill_bytes(out);
        Ok(out.len() as i64)
    })
}

// ---------------------------------------------------------------- SHA-256

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_sha256(data: *const u8, data_len: usize, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(data, data_len)])?;
        put(&Sha256::digest(input(data, data_len)?), o)
    })
}

#[no_mangle]
pub extern "C" fn vc_sha256_new() -> i64 {
    guard(|| table::add(Kind::Hash(Mutex::new(Some(HashState(Sha256::new()))))))
}

fn with_hash<T>(handle: u64, f: impl FnOnce(&mut Option<HashState>) -> Result<T, Code>) -> Result<T, Code> {
    match &*table::get(handle)? {
        Kind::Hash(h) => f(&mut h.lock().unwrap_or_else(|p| p.into_inner())),
        _ => Err(VC_WRONG_KIND),
    }
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_sha256_update(hash: u64, data: *const u8, data_len: usize) -> i64 {
    guard(|| {
        let data = input(data, data_len)?;
        with_hash(hash, |h| {
            h.as_mut().ok_or(VC_BAD_HANDLE)?.0.update(data);
            Ok(0)
        })
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_sha256_finish(hash: u64, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let out = output(out, out_cap, &[])?;
        if out.len() < 32 {
            return Err(VC_TOO_SMALL);
        }
        let n = with_hash(hash, |h| {
            // Wiped where it stands: `take` would leave its last block there.
            let n = put(&h.as_mut().ok_or(VC_BAD_HANDLE)?.0.finalize_reset(), out);
            *h = None;
            n
        })?;
        // Another thread can have released it since.
        let _ = table::release(hash);
        Ok(n)
    })
}

// ----------------------------------------------- HMAC and HKDF (SHA-256)

fn mac(key: u64, data: &[u8]) -> Result<Hmac<Sha256>, Code> {
    let held = table::get(key)?;
    let mut m = <Hmac<Sha256> as Mac>::new_from_slice(held.key()?).map_err(|_| VC_INTERNAL)?;
    m.update(data);
    Ok(m)
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_hmac_sha256(key: u64, data: *const u8, data_len: usize, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(data, data_len)])?;
        put(&mac(key, input(data, data_len)?)?.finalize().into_bytes(), o)
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_hmac_sha256_verify(key: u64, data: *const u8, data_len: usize, tag: *const u8, tag_len: usize) -> i64 {
    guard(|| {
        let (data, tag) = (input(data, data_len)?, input(tag, tag_len)?);
        mac(key, data)?.verify_slice(tag).map_err(|_| VC_DECRYPT)?;
        Ok(0)
    })
}

fn expand(shared: u64, info: &[u8], out: &mut [u8]) -> Result<(), Code> {
    let held = table::get(shared)?;
    Hkdf::<Sha256>::new(None, held.shared()?).expand(info, out).map_err(|_| VC_INTERNAL)
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_hkdf_tag(shared: u64, info: *const u8, info_len: usize, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(info, info_len)])?;
        expand(shared, input(info, info_len)?, o.get_mut(..32).ok_or(VC_TOO_SMALL)?)?;
        Ok(32)
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_hkdf_key(shared: u64, info: *const u8, info_len: usize) -> i64 {
    guard(|| {
        let mut bytes = Zeroizing::new(vec![0u8; KEY]);
        expand(shared, input(info, info_len)?, &mut bytes)?;
        table::add(Kind::Key { bytes, exportable: false })
    })
}

// ------------------------------------------------------------------- keys

#[no_mangle]
pub extern "C" fn vc_file_key_random() -> i64 {
    guard(|| {
        let mut bytes = Zeroizing::new(vec![0u8; KEY]);
        SeamRng.fill_bytes(&mut bytes);
        table::add(Kind::Key { bytes, exportable: true })
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_file_key_from_hex(text: *const u8, text_len: usize) -> i64 {
    guard(|| {
        let mut bytes = Zeroizing::new(vec![0u8; KEY]);
        hex::decode_to_slice(input(text, text_len)?, &mut bytes).map_err(|_| VC_MALFORMED)?;
        table::add(Kind::Key { bytes, exportable: true })
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_file_key_to_hex(key: u64, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let out = output(out, out_cap, &[])?;
        let held = table::get(key)?;
        let Kind::Key { bytes, exportable: true } = &*held else { return Err(VC_WRONG_KIND) };
        let out = out.get_mut(..2 * KEY).ok_or(VC_TOO_SMALL)?;
        hex::encode_to_slice(bytes.as_slice(), out).map_err(|_| VC_INTERNAL)?;
        Ok(out.len() as i64)
    })
}

// ----------------------------------------------------- XChaCha20-Poly1305

fn cipher(key: u64) -> Result<XChaCha20Poly1305, Code> {
    XChaCha20Poly1305::new_from_slice(table::get(key)?.key()?).map_err(|_| VC_WRONG_KIND)
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_xchacha_seal(
    key: u64,
    aad: *const u8,
    aad_len: usize,
    plain: *const u8,
    plain_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i64 {
    guard_and_clear(|| {
        let o = output(out, out_cap, &[(aad, aad_len), (plain, plain_len)])?;
        let (aad, plain) = (input(aad, aad_len)?, input(plain, plain_len)?);
        let cipher = cipher(key)?;
        let n = plain.len().checked_add(NONCE + TAG).ok_or(VC_BAD_ARG)?;
        let o = o.get_mut(..n).ok_or(VC_TOO_SMALL)?;
        let (nonce, rest) = o.split_at_mut(NONCE);
        let (body, tag) = rest.split_at_mut(plain.len());
        SeamRng.fill_bytes(nonce);
        body.copy_from_slice(plain);
        match cipher.encrypt_in_place_detached(XNonce::from_slice(nonce), aad, body) {
            Ok(t) => tag.copy_from_slice(&t),
            Err(_) => {
                body.zeroize();
                return Err(VC_MALFORMED);
            }
        }
        Ok(n as i64)
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_xchacha_open(
    key: u64,
    aad: *const u8,
    aad_len: usize,
    sealed: *const u8,
    sealed_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i64 {
    guard_and_clear(|| {
        let o = output(out, out_cap, &[(aad, aad_len), (sealed, sealed_len)])?;
        let (aad, sealed) = (input(aad, aad_len)?, input(sealed, sealed_len)?);
        let cipher = cipher(key)?;
        let n = sealed.len().checked_sub(NONCE + TAG).ok_or(VC_MALFORMED)?;
        let o = o.get_mut(..n).ok_or(VC_TOO_SMALL)?;
        let (nonce, rest) = sealed.split_at(NONCE);
        let (body, tag) = rest.split_at(n);
        o.copy_from_slice(body);
        // The tag is checked before anything is decrypted.
        if cipher.decrypt_in_place_detached(XNonce::from_slice(nonce), aad, o, Tag::from_slice(tag)).is_err() {
            o.zeroize();
            return Err(VC_DECRYPT);
        }
        Ok(n as i64)
    })
}

// ------------------------------------------------- P-256 and device keys

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_p256_point(bytes: *const u8, bytes_len: usize, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(bytes, bytes_len)])?;
        put_point(&point(input(bytes, bytes_len)?)?, o)
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_p256_hash_to_point(
    suite: *const u8,
    suite_len: usize,
    data: *const u8,
    data_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(suite, suite_len), (data, data_len)])?;
        let (suite, data) = (input(suite, suite_len)?, input(data, data_len)?);
        let p = NistP256::hash_from_bytes(&[data], &[suite]).map_err(|_| VC_BAD_INPUT)?;
        put_point(&PublicKey::from_affine(p.to_affine()).map_err(|_| VC_BAD_POINT)?, o)
    })
}

/// The host's key-agreement key: `ecdh` writes the 32-byte x-coordinate of
/// the shared point and returns 0, or anything else when it did not.
pub type VcEcdh = unsafe extern "C" fn(ctx: *mut c_void, peer: *const u8, x: *mut u8) -> i32;

struct HostKey {
    ecdh: VcEcdh,
    ctx: *mut c_void,
}

// SAFETY: seam/crypto.h asks of the host that `ecdh` may be called with `ctx`
// from any thread until the handle is released and its calls have ended.
unsafe impl Send for HostKey {}
unsafe impl Sync for HostKey {}

impl DeviceKey for HostKey {
    fn ecdh(&self, peer: &PublicKey) -> vulti_core::Result<[u8; 32]> {
        let peer = peer.to_sec1_point(false);
        let mut x = [0u8; 32];
        // SAFETY: 65 bytes to read, 32 to write, as the header says.
        if unsafe { (self.ecdh)(self.ctx, peer.as_bytes().as_ptr(), x.as_mut_ptr()) } != 0 {
            x.zeroize();
            return Err(Error::DeviceKey(String::new()));
        }
        Ok(x)
    }
}

/// # Safety
/// `ecdh` and `ctx` as seam/crypto.h says.
#[no_mangle]
pub unsafe extern "C" fn vc_device_new(ecdh: Option<VcEcdh>, ctx: *mut c_void) -> i64 {
    guard(|| table::add(Kind::Device(Box::new(HostKey { ecdh: ecdh.ok_or(VC_BAD_ARG)?, ctx }))))
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_device_ecdh(device: u64, peer: *const u8, peer_len: usize) -> i64 {
    guard(|| {
        let peer = point(input(peer, peer_len)?)?;
        let held = table::get(device)?;
        let Kind::Device(d) = &*held else { return Err(VC_WRONG_KIND) };
        let mut x = d.ecdh(&peer).map_err(code)?;
        let kept = Zeroizing::new(x.to_vec());
        x.zeroize();
        table::add(Kind::Shared(kept))
    })
}

// --------------------------------------------- the P-256 seal (seal.rs)

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_seal(
    recipient: *const u8,
    recipient_len: usize,
    aad: *const u8,
    aad_len: usize,
    plain: *const u8,
    plain_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(recipient, recipient_len), (aad, aad_len), (plain, plain_len)])?;
        let recipient = point(input(recipient, recipient_len)?)?;
        let (aad, plain) = (input(aad, aad_len)?, input(plain, plain_len)?);
        if o.len() < plain.len().checked_add(SEAL_OVERHEAD).ok_or(VC_BAD_ARG)? {
            return Err(VC_TOO_SMALL);
        }
        put(&vulti_core::seal::seal(&recipient, plain, aad, &mut SeamRng).map_err(code)?, o)
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_seal_ephemeral(sealed: *const u8, sealed_len: usize, out: *mut u8, out_cap: usize) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(sealed, sealed_len)])?;
        put_point(&vulti_core::seal::ephemeral_of(input(sealed, sealed_len)?).map_err(code)?, o)
    })
}

/// # Safety
/// As seam/crypto.h says: valid pointers for their lengths.
#[no_mangle]
pub unsafe extern "C" fn vc_seal_open(
    shared: u64,
    own_public: *const u8,
    own_public_len: usize,
    aad: *const u8,
    aad_len: usize,
    sealed: *const u8,
    sealed_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i64 {
    guard(|| {
        let o = output(out, out_cap, &[(own_public, own_public_len), (aad, aad_len), (sealed, sealed_len)])?;
        let own = point(input(own_public, own_public_len)?)?;
        let (aad, sealed) = (input(aad, aad_len)?, input(sealed, sealed_len)?);
        let held = table::get(shared)?;
        let x: &[u8; 32] = held.shared()?.try_into().map_err(|_| VC_WRONG_KIND)?;
        // Too short to hold a plaintext: the core says which way it is wrong.
        if o.len() < sealed.len().saturating_sub(SEAL_OVERHEAD) {
            return Err(VC_TOO_SMALL);
        }
        let plain = Zeroizing::new(vulti_core::seal::open_with_x(x, &own, sealed, aad).map_err(code)?);
        put(&plain, o)
    })
}

// -------------------------------------------------------------- test mode

#[cfg(feature = "test-mode")]
pub mod test_mode;
