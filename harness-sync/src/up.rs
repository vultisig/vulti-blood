//! What the Blood side asks its host for: random bytes and the Public Suffix
//! List. And vault3's functions as far as the TESTS need them (the keys of a
//! session, to sign batches and forge records): they are `pub(crate)`, so they
//! are transcribed here from vault3.rs. Blood does not use them. (From
//! harness-vault.)

use crate::Rng;
use p384::elliptic_curve::ops::Reduce;
use p384::elliptic_curve::sec1::ToSec1Point;
use p384::{NonZeroScalar, PublicKey};
use sha2::{Digest, Sha256, Sha384};
use std::cell::RefCell;
use vulti_core::pq_identity::PqIdentity;
use vulti_core::seal3::{HybridPublic, HybridSecret};


pub const KEYS_LEN: usize = 3490;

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
    pub fn retire_ec(&self) -> &[u8] {
        &self.0[176..224]
    }
    pub fn retire_pq(&self) -> PqIdentity {
        PqIdentity::from_seed(self.0[224..256].try_into().unwrap())
    }
    pub fn entry(&self) -> HybridPublic {
        HybridPublic::from_bytes(&self.0[256..1489]).unwrap()
    }
}

pub fn decoy(m: &[u8]) -> [u8; 32] {
    hkdf32(m, b"vulti/decoy/v3")
}

// ---------------------------------------------------------------- the host

thread_local! {
    static RNG: RefCell<Option<Rng>> = const { RefCell::new(None) };
}

/// Runs `f` with `rng` as the Blood side's random bytes; `rng` goes on from
/// where that left it.
pub fn with<T>(rng: &mut Rng, f: impl FnOnce() -> T) -> T {
    RNG.with(|r| *r.borrow_mut() = Some(rng.clone()));
    let out = f();
    *rng = RNG.with(|r| r.borrow_mut().take()).expect("the case's random bytes");
    out
}

/// The call's random bytes, or a panic (a trap of the harness's own): Blood
/// asked for bytes in a call that Rust makes without a generator.
fn rng<T>(f: impl FnOnce(&mut Rng) -> T) -> T {
    RNG.with(|r| f(r.borrow_mut().as_mut().expect("random bytes asked for where Rust has no rng")))
}

pub unsafe fn slice<'a>(p: *const u8, n: usize) -> &'a [u8] {
    if n == 0 { &[] } else { std::slice::from_raw_parts(p, n) }
}

/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vy_host_random(out: *mut u8, ol: usize) -> i32 {
    rng(|r| r.fill(std::slice::from_raw_parts_mut(out, ol)));
    0
}

/// `psl::domain_str`.
///
/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vy_host_psl_domain(name: *const u8, nl: usize, out: *mut u8, ol: usize) -> i64 {
    let Ok(name) = std::str::from_utf8(slice(name, nl)) else { return -1 };
    match psl::domain_str(name) {
        Some(d) if d.len() <= ol => {
            std::ptr::copy_nonoverlapping(d.as_ptr(), out, d.len());
            d.len() as i64
        }
        _ => -1,
    }
}

