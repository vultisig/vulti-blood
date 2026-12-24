//! The seam as a C caller has it.
#![allow(dead_code)]

use vulti_crypto::test_mode::*;
use vulti_crypto::*;

pub fn hex(s: &str) -> Vec<u8> {
    hex::decode(s.split_whitespace().collect::<String>()).unwrap()
}

/// A result's bytes, or its code.
pub fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Result<Vec<u8>, i64> {
    let mut o = vec![0u8; cap];
    let n = f(o.as_mut_ptr(), cap);
    if n < 0 {
        return Err(n);
    }
    o.truncate(n as usize);
    Ok(o)
}

pub fn handle(n: i64) -> u64 {
    assert!(n > 0, "no handle: {n}");
    n as u64
}

pub fn secret(kind: u64, b: &[u8]) -> u64 {
    handle(unsafe { vc_test_secret(kind, b.as_ptr(), b.len()) })
}

pub fn device(b: &[u8]) -> u64 {
    handle(unsafe { vc_test_device(b.as_ptr(), b.len()) })
}

pub fn device_public(b: &[u8]) -> Vec<u8> {
    out(33, |o, n| unsafe { vc_test_device_public(b.as_ptr(), b.len(), o, n) }).unwrap()
}

pub fn seed(b: &[u8]) {
    assert_eq!(unsafe { vc_test_seed(b.as_ptr(), b.len()) }, 0);
}

pub fn xseal(key: u64, aad: &[u8], plain: &[u8]) -> Result<Vec<u8>, i64> {
    out(plain.len() + 40, |o, n| unsafe {
        vc_xchacha_seal(key, aad.as_ptr(), aad.len(), plain.as_ptr(), plain.len(), o, n)
    })
}

pub fn xopen(key: u64, aad: &[u8], sealed: &[u8]) -> Result<Vec<u8>, i64> {
    out(sealed.len(), |o, n| unsafe {
        vc_xchacha_open(key, aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, n)
    })
}

pub fn seal(to: &[u8], aad: &[u8], plain: &[u8]) -> Result<Vec<u8>, i64> {
    out(plain.len() + 49, |o, n| unsafe {
        vc_seal(to.as_ptr(), to.len(), aad.as_ptr(), aad.len(), plain.as_ptr(), plain.len(), o, n)
    })
}

pub fn open(shared: u64, own: &[u8], aad: &[u8], sealed: &[u8]) -> Result<Vec<u8>, i64> {
    out(sealed.len(), |o, n| unsafe {
        vc_seal_open(shared, own.as_ptr(), own.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, n)
    })
}

pub fn ecdh(device: u64, peer: &[u8]) -> i64 {
    unsafe { vc_device_ecdh(device, peer.as_ptr(), peer.len()) }
}

pub fn to_point(suite: &[u8], data: &[u8]) -> Result<Vec<u8>, i64> {
    out(33, |o, n| unsafe { vc_p256_hash_to_point(suite.as_ptr(), suite.len(), data.as_ptr(), data.len(), o, n) })
}

pub fn tag(shared: u64, info: &[u8]) -> Result<Vec<u8>, i64> {
    out(32, |o, n| unsafe { vc_hkdf_tag(shared, info.as_ptr(), info.len(), o, n) })
}
