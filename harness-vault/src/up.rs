//! What the Blood side asks its host for: the modules vault.rs calls that
//! have no Blood port (upstream.blood's `Up`), random bytes, the Public
//! Suffix List.
//!
//! seal3, unlock and pq_share are the real modules. vault3's functions are
//! `pub(crate)`: they are TRANSCRIBED here from vault3.rs with the crates it
//! uses, and every test that compares a vault, a wrap or a session with the
//! real `VaultPublic` checks them.

use crate::{code, Rng};
use chacha20poly1305::aead::{Aead, KeyInit, Payload};
use chacha20poly1305::{ChaCha20Poly1305, Nonce};
use p256::elliptic_curve::PrimeField;
use p384::elliptic_curve::ops::Reduce;
use p384::elliptic_curve::sec1::ToSec1Point;
use p384::elliptic_curve::Generate;
use p384::{NonZeroScalar, PublicKey};
use sha2::{Digest, Sha256, Sha384};
use std::cell::RefCell;
use vulti_core::pq_identity::PqIdentity;
use vulti_core::seal3::{self, HybridPublic, HybridSecret};
use vulti_core::Error;

type Result<T> = std::result::Result<T, Error>;

pub const KEYS_LEN: usize = 3490;
const WRAP: &[u8] = b"vulti/vault-key/v3";

// ------------------------------------------------------ vault3.rs, by hand

fn hkdf(m: &[u8], label: &[u8], out: &mut [u8]) {
    hkdf::Hkdf::<Sha256>::new(None, m).expand(label, out).unwrap();
}

fn hkdf32(m: &[u8], label: &[u8]) -> [u8; 32] {
    let mut out = [0; 32];
    hkdf(m, label, &mut out);
    out
}

fn p384_scalar(m: &[u8], dst: &[u8]) -> NonZeroScalar {
    let mut h = Sha384::new();
    for p in [dst, m] {
        h.update((p.len() as u32).to_be_bytes());
        h.update(p);
    }
    let h: [u8; 48] = h.finalize().into();
    Option::from(NonZeroScalar::new(<p384::Scalar as Reduce<p384::FieldBytes>>::reduce(&h.into()))).unwrap()
}

pub fn ec(p: &PublicKey) -> [u8; 49] {
    p.to_sec1_point(true).as_bytes().try_into().unwrap()
}

/// `Keys::from_m` and `public`, in the order upstream.blood reads them:
/// ec 48, kem seed 64, author 32, codes 32, retire ec 48, retire pq 32; then
/// the entry key 1233, the retire keys 49 and 1952.
#[derive(Clone)]
pub struct Keys(pub Vec<u8>);

impl Keys {
    pub fn of(m: &[u8]) -> Self {
        let e = p384_scalar(m, b"vulti/entry-key/v3").to_bytes();
        let mut seed = [0; 64];
        hkdf(m, b"vulti/entry-kem/v3", &mut seed);
        let r = p384_scalar(m, b"vulti/retire-ec/v3");
        let pq = hkdf32(m, b"vulti/retire-pq/v3");
        let mut b = Vec::with_capacity(KEYS_LEN);
        b.extend_from_slice(&e);
        b.extend_from_slice(&seed);
        b.extend_from_slice(&hkdf32(m, b"vulti/author-key/v3"));
        b.extend_from_slice(&hkdf32(m, b"vulti/code-piece-key/v3"));
        b.extend_from_slice(&r.to_bytes());
        b.extend_from_slice(&pq);
        b.extend(HybridSecret::from_parts(e.into(), seed).unwrap().public().to_bytes());
        b.extend_from_slice(&ec(&PublicKey::from_secret_scalar(&r)));
        b.extend_from_slice(&PqIdentity::from_seed(pq).public().0[..]);
        assert_eq!(b.len(), KEYS_LEN);
        Keys(b)
    }
    pub fn secret(&self) -> HybridSecret {
        HybridSecret::from_parts(self.0[..48].try_into().unwrap(), self.0[48..112].try_into().unwrap()).unwrap()
    }
    pub fn author(&self) -> [u8; 32] {
        self.0[112..144].try_into().unwrap()
    }
    pub fn codes(&self) -> [u8; 32] {
        self.0[144..176].try_into().unwrap()
    }
    pub fn entry(&self) -> HybridPublic {
        HybridPublic::from_bytes(&self.0[256..1489]).unwrap()
    }
}

pub fn decoy(m: &[u8]) -> [u8; 32] {
    hkdf32(m, b"vulti/decoy/v3")
}

fn wrap_cipher(x_r: &PublicKey, k: &[u8], r: &PublicKey, group: &PublicKey) -> ChaCha20Poly1305 {
    let ikm = [&ec(x_r)[..], k].concat();
    let info = [WRAP, &ec(r), &ec(group)].concat();
    let mut key = [0; 32];
    hkdf(&ikm, &info, &mut key);
    ChaCha20Poly1305::new((&key).into())
}

fn wrap(m: &[u8], group: &PublicKey, k: &[u8], rng: &mut Rng) -> Result<Vec<u8>> {
    let r = NonZeroScalar::generate_from_rng(rng);
    let big_r = PublicKey::from_secret_scalar(&r);
    let x_r = PublicKey::from_affine((group.to_projective() * *r).to_affine()).map_err(|_| Error::BadPoint)?;
    let body = wrap_cipher(&x_r, k, &big_r, group)
        .encrypt(&Nonce::default(), Payload { msg: m, aad: WRAP })
        .map_err(|_| Error::Malformed)?;
    Ok([&[3u8][..], &ec(&big_r), &body].concat())
}

fn challenge(wrapped: &[u8]) -> Result<PublicKey> {
    if wrapped.len() != 98 || wrapped[0] != 3 {
        return Err(Error::Malformed);
    }
    PublicKey::from_sec1_bytes(&wrapped[1..50]).map_err(|_| Error::BadPoint)
}

pub fn unwrap(wrapped: &[u8], x_r: &PublicKey, k: &[u8], group: &PublicKey) -> Result<Vec<u8>> {
    let r = challenge(wrapped)?;
    wrap_cipher(x_r, k, &r, group)
        .decrypt(&Nonce::default(), Payload { msg: &wrapped[50..], aad: WRAP })
        .map_err(|_| Error::Decrypt)
}

// ---------------------------------------------------------------- the host

thread_local! {
    static RNG: RefCell<Option<Rng>> = const { RefCell::new(None) };
    /// Keys already made: a session crosses as its m at every call.
    static MADE: RefCell<std::collections::HashMap<Vec<u8>, Vec<u8>>> = RefCell::default();
    static OPENS: std::cell::Cell<u64> = const { std::cell::Cell::new(0) };
}

/// Runs `f` with `rng` as the Blood side's random bytes; `rng` goes on from
/// where that left it.
pub fn with<T>(rng: &mut Rng, f: impl FnOnce() -> T) -> T {
    RNG.with(|r| *r.borrow_mut() = Some(rng.clone()));
    let out = f();
    *rng = RNG.with(|r| r.borrow_mut().take()).expect("the case's random bytes");
    out
}

/// How often `seal3::open` was asked for on this thread.
pub fn opens() -> u64 {
    OPENS.with(|o| o.get())
}

/// The call's random bytes, or a panic (a trap of the harness's own): Blood
/// asked for bytes in a call that Rust makes without a generator.
fn rng<T>(f: impl FnOnce(&mut Rng) -> T) -> T {
    RNG.with(|r| f(r.borrow_mut().as_mut().expect("random bytes asked for where Rust has no rng")))
}

fn point(b: &[u8]) -> PublicKey {
    PublicKey::from_sec1_bytes(b).expect("a point Blood encoded")
}

fn up(op: i64, a: &[u8], b: &[u8], c: &[u8], d: &[u8]) -> Result<Vec<u8>> {
    match op {
        1 => Ok(HybridPublic::from_bytes(a)?.to_bytes()),
        2 => rng(|r| seal3::seal(&HybridPublic::from_bytes(a)?, b, c, r)),
        3 => {
            OPENS.with(|o| o.set(o.get() + 1));
            seal3::open(&HybridSecret::from_parts(a.try_into().unwrap(), b.try_into().unwrap())?, c, d)
        }
        4 => Ok(MADE.with(|made| {
            let mut made = made.borrow_mut();
            if made.len() > 64 {
                made.clear();
            }
            made.entry(a.to_vec()).or_insert_with(|| Keys::of(a).0).clone()
        })),
        5 => Ok(decoy(a).to_vec()),
        6 => rng(|r| wrap(a, &point(b), c, r)),
        7 => Ok(ec(&challenge(a)?).to_vec()),
        8 => unwrap(a, &point(b), c, &point(d)),
        9 => {
            let share: vulti_core::sharing::KeyShare = serde_json::from_slice(a).expect("a share Blood wrote");
            let p = rng(|r| vulti_core::unlock::partial_unlock(&share, &point(b), r))?;
            Ok(serde_json::to_vec(&p).unwrap())
        }
        10 => {
            let shares: vulti_core::sharing::PublicShares = serde_json::from_slice(a).expect("shares Blood wrote");
            let partials: Vec<vulti_core::unlock::PartialUnlock> = serde_json::from_slice(c).expect("partials");
            Ok(ec(&vulti_core::unlock::combine(&shares, &point(b), &partials)?).to_vec())
        }
        11 => {
            let ks: Vec<(u8, p256::Scalar)> =
                a.chunks(33).map(|c| (c[0], crate::scalar(c[1..].try_into().unwrap()))).collect();
            Ok(vulti_core::pq_share::interpolate(&ks)?.to_repr().to_vec())
        }
        _ => panic!("no such call"),
    }
}

unsafe fn slice<'a>(p: *const u8, n: usize) -> &'a [u8] {
    if n == 0 { &[] } else { std::slice::from_raw_parts(p, n) }
}

/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vv_host_up(
    op: i64, a: *const u8, al: usize, b: *const u8, bl: usize, c: *const u8, cl: usize, d: *const u8, dl: usize,
    out: *mut u8, ol: usize,
) -> i64 {
    match up(op, slice(a, al), slice(b, bl), slice(c, cl), slice(d, dl)) {
        Ok(v) if v.len() <= ol => {
            std::ptr::copy_nonoverlapping(v.as_ptr(), out, v.len());
            v.len() as i64
        }
        Ok(_) => crate::ROOM,
        Err(e) => code(&e),
    }
}

/// # Safety
/// As `vv_host_up`.
#[no_mangle]
pub unsafe extern "C" fn vv_host_random(out: *mut u8, ol: usize) -> i32 {
    rng(|r| r.fill(std::slice::from_raw_parts_mut(out, ol)));
    0
}

/// `psl::domain_str`.
///
/// # Safety
/// As `vv_host_up`.
#[no_mangle]
pub unsafe extern "C" fn vv_host_psl_domain(name: *const u8, nl: usize, out: *mut u8, ol: usize) -> i64 {
    let Ok(name) = std::str::from_utf8(slice(name, nl)) else { return -1 };
    match psl::domain_str(name) {
        Some(d) if d.len() <= ol => {
            std::ptr::copy_nonoverlapping(d.as_ptr(), out, d.len());
            d.len() as i64
        }
        _ => -1,
    }
}
