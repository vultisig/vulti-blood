//! What a caller gets wrong: every function refuses it with a code, and
//! leaves the handles and the buffers as the header says.

mod common;
use common::*;
use std::ptr::{null, null_mut};
use vulti_crypto::test_mode::*;
use vulti_crypto::*;

const HUGE: usize = usize::MAX;

/// Handles nobody was given: 0, small, negative as an int64_t, the next
/// serial's, and one of another slot.
fn forged(of: u64) -> [u64; 8] {
    [0, 1, 4095, u64::MAX, 1 << 63 | of, of ^ 1, of + 4096, of.wrapping_sub(4096)]
}

/// `f` with every handle that is not one, a released one, and one of each
/// other kind.
fn refuses_handles(good: u64, others: &[u64], f: impl Fn(u64) -> i64) {
    for h in forged(good) {
        assert_eq!(f(h), VC_BAD_HANDLE, "a forged handle");
    }
    for &h in others {
        assert_eq!(f(h), VC_WRONG_KIND, "a handle of another kind");
    }
    assert!(f(good) >= 0, "the handle itself");
    assert_eq!(vc_release(good), 0);
    assert_eq!(f(good), VC_BAD_HANDLE, "a released handle");
    assert_eq!(vc_release(good), VC_BAD_HANDLE, "released twice");
}

/// An input: null with a length, a length no object has, one that wraps.
fn refuses_input(f: impl Fn(*const u8, usize) -> i64) {
    let b = [0u8; 4];
    assert_eq!(f(null(), 1), VC_BAD_ARG);
    assert_eq!(f(null(), HUGE), VC_BAD_ARG);
    assert_eq!(f(b.as_ptr(), HUGE), VC_BAD_ARG);
    assert_eq!(f(b.as_ptr(), isize::MAX as usize + 1), VC_BAD_ARG);
    assert_eq!(f((HUGE - 3) as *const u8, 8), VC_BAD_ARG);
}

/// An output of `need` bytes: the same, one byte too small (and untouched),
/// exact, and larger than needed.
fn refuses_output(need: usize, f: impl Fn(*mut u8, usize) -> i64) {
    assert_eq!(f(null_mut(), need), VC_BAD_ARG);
    assert_eq!(f((HUGE - 3) as *mut u8, 8), VC_BAD_ARG);
    let mut o = vec![0xEEu8; need + 8];
    assert_eq!(f(o.as_mut_ptr(), HUGE), VC_BAD_ARG);
    if need > 0 {
        assert_eq!(f(null_mut(), 0), VC_TOO_SMALL);
        assert_eq!(f(o.as_mut_ptr(), need - 1), VC_TOO_SMALL);
        assert!(o.iter().all(|&b| b == 0xEE), "written to when too small");
    }
    assert_eq!(f(o.as_mut_ptr(), need), need as i64);
    assert!(o[need..].iter().all(|&b| b == 0xEE), "written past its end");
    assert_eq!(f(o.as_mut_ptr(), need + 8), need as i64);
    assert!(o[need..].iter().all(|&b| b == 0xEE), "written past the result");
}

/// An output over an input of `n` bytes, at each way they can touch.
fn refuses_overlap(n: usize, need: usize, f: impl Fn(*const u8, *mut u8) -> i64) {
    let mut b = vec![1u8; n + 2 * need + 2];
    let p = b.as_mut_ptr();
    // The input is at `need`.
    let q = unsafe { p.add(need) };
    for at in [1, need / 2 + 1, need, need + n / 2, need + n - 1] {
        assert_eq!(f(q, unsafe { p.add(at) }), VC_BAD_ARG, "output at {at}, input at {need}");
    }
    assert!(b.iter().all(|&x| x == 1), "written to");
    let p = b.as_mut_ptr();
    // Side by side is no overlap, on either side.
    for at in [0, need + n] {
        assert_ne!(f(unsafe { p.add(need) }, unsafe { p.add(at) }), VC_BAD_ARG, "output at {at}");
    }
}

#[test]
fn sha256_checks_its_arguments() {
    let mut o = [0u8; 32];
    let p = o.as_mut_ptr();
    refuses_input(|d, n| unsafe { vc_sha256(d, n, p, 32) });
    refuses_output(32, |o, n| unsafe { vc_sha256(b"a".as_ptr(), 1, o, n) });
    refuses_overlap(40, 32, |d, o| unsafe { vc_sha256(d, 40, o, 32) });
    // A null pointer and no bytes is the empty message.
    assert_eq!(unsafe { vc_sha256(null(), 0, p, 32) }, 32);

    let key = secret(0, &[1; 32]);
    let h = || handle(vc_sha256_new());
    let live = h();
    refuses_input(|d, n| unsafe { vc_sha256_update(live, d, n) });
    refuses_handles(h(), &[key], |h| unsafe { vc_sha256_update(h, null(), 0) });
    for bad in forged(live) {
        assert_eq!(unsafe { vc_sha256_finish(bad, p, 32) }, VC_BAD_HANDLE);
    }
    assert_eq!(unsafe { vc_sha256_finish(key, p, 32) }, VC_WRONG_KIND);
    // Too small leaves the hash as it is; finishing ends it.
    assert_eq!(unsafe { vc_sha256_update(live, b"abc".as_ptr(), 3) }, 0);
    assert_eq!(unsafe { vc_sha256_finish(live, p, 31) }, VC_TOO_SMALL);
    assert_eq!(unsafe { vc_sha256_finish(live, null_mut(), 32) }, VC_BAD_ARG);
    assert_eq!(unsafe { vc_sha256_finish(live, p, 32) }, 32);
    assert_eq!(o[..2], [0xba, 0x78]);
    assert_eq!(unsafe { vc_sha256_finish(live, p, 32) }, VC_BAD_HANDLE);
    assert_eq!(unsafe { vc_sha256_update(live, null(), 0) }, VC_BAD_HANDLE);
}

#[test]
fn hmac_and_hkdf_check_their_arguments() {
    let mut o = [0u8; 32];
    let p = o.as_mut_ptr();
    let (key, z, hash) = (secret(0, &[1; 32]), secret(1, &[2; 32]), handle(vc_sha256_new()));
    refuses_input(|d, n| unsafe { vc_hmac_sha256(key, d, n, p, 32) });
    refuses_output(32, |o, n| unsafe { vc_hmac_sha256(key, b"a".as_ptr(), 1, o, n) });
    refuses_overlap(40, 32, |d, o| unsafe { vc_hmac_sha256(key, d, 40, o, 32) });
    refuses_handles(secret(0, &[1; 32]), &[z, hash], |h| unsafe { vc_hmac_sha256(h, null(), 0, p, 32) });
    refuses_input(|d, n| unsafe { vc_hmac_sha256_verify(key, d, n, p, 32) });
    refuses_input(|t, n| unsafe { vc_hmac_sha256_verify(key, null(), 0, t, n) });
    let mut t = [0u8; 32];
    assert_eq!(unsafe { vc_hmac_sha256(key, null(), 0, t.as_mut_ptr(), 32) }, 32);
    refuses_handles(secret(0, &[1; 32]), &[z, hash], |h| unsafe { vc_hmac_sha256_verify(h, null(), 0, t.as_ptr(), 32) });

    refuses_input(|d, n| unsafe { vc_hkdf_tag(z, d, n, p, 32) });
    refuses_output(32, |o, n| unsafe { vc_hkdf_tag(z, b"a".as_ptr(), 1, o, n) });
    refuses_overlap(40, 32, |d, o| unsafe { vc_hkdf_tag(z, d, 40, o, 32) });
    refuses_handles(secret(1, &[2; 32]), &[key, hash], |h| unsafe { vc_hkdf_tag(h, null(), 0, p, 32) });
    refuses_input(|d, n| unsafe { vc_hkdf_key(z, d, n) });
    refuses_handles(secret(1, &[2; 32]), &[key, hash], |h| unsafe { vc_hkdf_key(h, null(), 0) });
}

#[test]
fn a_files_key_checks_its_arguments() {
    let digits = [b'a'; 64];
    refuses_input(|d, n| unsafe { vc_file_key_from_hex(d, n) });
    assert_eq!(unsafe { vc_file_key_from_hex(null(), 0) }, VC_MALFORMED);
    let k = handle(unsafe { vc_file_key_from_hex(digits.as_ptr(), 64) });
    refuses_output(64, |o, n| unsafe { vc_file_key_to_hex(k, o, n) });
    let mut o = [0u8; 64];
    let p = o.as_mut_ptr();
    let others = [secret(0, &[1; 32]), secret(1, &[1; 32]), device(&[1; 32])];
    refuses_handles(k, &others, |h| unsafe { vc_file_key_to_hex(h, p, 64) });
}

#[test]
fn xchacha_checks_its_arguments() {
    let key = secret(0, &[1; 32]);
    let mut room = [0u8; 256];
    let p = room.as_mut_ptr();
    refuses_input(|a, n| unsafe { vc_xchacha_seal(key, a, n, null(), 0, p, 256) });
    refuses_input(|d, n| unsafe { vc_xchacha_seal(key, null(), 0, d, n, p, 256) });
    refuses_output(47, |o, n| unsafe { vc_xchacha_seal(key, null(), 0, b"seven b".as_ptr(), 7, o, n) });
    refuses_overlap(10, 50, |d, o| unsafe { vc_xchacha_seal(key, null(), 0, d, 10, o, 50) });
    refuses_overlap(10, 40, |a, o| unsafe { vc_xchacha_seal(key, a, 10, null(), 0, o, 40) });
    let others = [secret(1, &[1; 32]), handle(vc_sha256_new()), device(&[1; 32])];
    refuses_handles(secret(0, &[1; 32]), &others, |h| unsafe { vc_xchacha_seal(h, null(), 0, null(), 0, p, 256) });
    // A key that is not 32 bytes is no key for this cipher.
    assert_eq!(xseal(secret(0, &[1; 31]), b"", b""), Err(VC_WRONG_KIND));

    let sealed = xseal(key, b"aad", b"seven b").unwrap();
    let (s, n) = (sealed.as_ptr(), sealed.len());
    let a = b"aad".as_ptr();
    refuses_input(|a, m| unsafe { vc_xchacha_open(key, a, m, s, n, p, 256) });
    refuses_input(|d, m| unsafe { vc_xchacha_open(key, a, 3, d, m, p, 256) });
    refuses_output(7, |o, m| unsafe { vc_xchacha_open(key, a, 3, s, n, o, m) });
    refuses_overlap(47, 7, |d, o| unsafe { vc_xchacha_open(key, a, 3, d, 47, o, 7) });
    refuses_handles(secret(0, &[1; 32]), &others, |h| unsafe { vc_xchacha_open(h, a, 3, s, n, p, 256) });
    for short in 0..40 {
        assert_eq!(unsafe { vc_xchacha_open(key, a, 3, s, short, p, 256) }, VC_MALFORMED);
    }
    // One that does not verify leaves no plaintext, nor the ciphertext.
    let mut bad = sealed.clone();
    bad[46] ^= 1;
    let mut o = [0xEEu8; 7];
    assert_eq!(unsafe { vc_xchacha_open(key, a, 3, bad.as_ptr(), n, o.as_mut_ptr(), 7) }, VC_DECRYPT);
    assert_eq!(o, [0; 7]);
    // Nothing at all can be sealed, and opens to nothing.
    let empty = xseal(key, b"", b"").unwrap();
    assert_eq!(unsafe { vc_xchacha_open(key, null(), 0, empty.as_ptr(), 40, null_mut(), 0) }, 0);
}

#[test]
fn points_and_devices_check_their_arguments() {
    let mut o = [0u8; 33];
    let p = o.as_mut_ptr();
    refuses_input(|s, n| unsafe { vc_p256_hash_to_point(s, n, null(), 0, p, 33) });
    refuses_input(|d, n| unsafe { vc_p256_hash_to_point(b"s".as_ptr(), 1, d, n, p, 33) });
    refuses_output(33, |o, n| unsafe { vc_p256_hash_to_point(b"s".as_ptr(), 1, null(), 0, o, n) });
    refuses_overlap(40, 33, |d, o| unsafe { vc_p256_hash_to_point(d, 40, null(), 0, o, 33) });
    refuses_overlap(40, 33, |d, o| unsafe { vc_p256_hash_to_point(b"s".as_ptr(), 1, d, 40, o, 33) });
    assert_eq!(to_point(b"", b"x"), Err(VC_BAD_INPUT));

    let d = device(&[1; 32]);
    let good = device_public(&[2; 32]);
    refuses_input(|q, n| unsafe { vc_device_ecdh(d, q, n) });
    let others = [secret(0, &[1; 32]), secret(1, &[1; 32]), handle(vc_sha256_new())];
    refuses_handles(device(&[1; 32]), &others, |h| ecdh(h, &good));
    // Not points: none, cut, long, the identity, off the curve, a bad sign.
    let mut off = [0xFFu8; 33];
    off[0] = 2;
    let mut sign = good.clone();
    // 2 and 3 are the signs; 5, SEC1's compact form, is taken too, as Vulti
    // itself takes it.
    sign[0] = 6;
    for bad in [&[][..], &good[..32], &[good.clone(), vec![0]].concat(), &[0], &off, &sign, &[0; 65]] {
        assert_eq!(ecdh(d, bad), VC_BAD_POINT, "{} bytes", bad.len());
        assert_eq!(unsafe { vc_p256_point(bad.as_ptr(), bad.len(), p, 33) }, VC_BAD_POINT);
    }
    refuses_input(|q, n| unsafe { vc_p256_point(q, n, p, 33) });
    refuses_output(33, |o, n| unsafe { vc_p256_point(good.as_ptr(), 33, o, n) });
    refuses_overlap(33, 33, |q, o| unsafe { vc_p256_point(q, 33, o, 33) });
    // A device key of the app's: none, one that says no.
    unsafe extern "C" fn no(_: *mut std::ffi::c_void, _: *const u8, x: *mut u8) -> i32 {
        x.write(1);
        7
    }
    assert_eq!(unsafe { vc_device_new(None, null_mut()) }, VC_BAD_ARG);
    let d = handle(unsafe { vc_device_new(Some(no), null_mut()) });
    assert_eq!(ecdh(d, &good), VC_DEVICE);
}

/// The host's key is asked with the uncompressed point, with no lock held.
#[test]
fn a_hosts_key_is_asked_and_may_call_back() {
    unsafe extern "C" fn yes(ctx: *mut std::ffi::c_void, peer: *const u8, x: *mut u8) -> i32 {
        let peer = std::slice::from_raw_parts(peer, 65);
        assert_eq!(peer[0], 4);
        // Another call of the seam, from inside this one.
        let h = vc_test_device((ctx as *const u8).cast(), 32);
        assert!(h > 0);
        assert_eq!(vc_release(h as u64), 0);
        use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
        let secret: [u8; 32] = std::slice::from_raw_parts(ctx as *const u8, 32).try_into().unwrap();
        let z = SoftwareDeviceKey::from_bytes(secret).unwrap().ecdh(&vulti_core::PublicKey::from_sec1_bytes(peer).unwrap()).unwrap();
        std::ptr::copy_nonoverlapping(z.as_ptr(), x, 32);
        0
    }
    let mut key = [9u8; 32];
    let d = handle(unsafe { vc_device_new(Some(yes), key.as_mut_ptr().cast()) });
    let peer = device_public(&[2; 32]);
    let ours = tag(handle(ecdh(d, &peer)), b"label").unwrap();
    assert_eq!(ours, tag(handle(ecdh(device(&key), &peer)), b"label").unwrap());
}

#[test]
fn the_seal_checks_its_arguments() {
    let own = device_public(&[1; 32]);
    let (r, rn) = (own.as_ptr(), own.len());
    let mut room = [0u8; 256];
    let p = room.as_mut_ptr();
    refuses_input(|q, n| unsafe { vc_seal(q, n, null(), 0, null(), 0, p, 256) });
    refuses_input(|a, n| unsafe { vc_seal(r, rn, a, n, null(), 0, p, 256) });
    refuses_input(|d, n| unsafe { vc_seal(r, rn, null(), 0, d, n, p, 256) });
    refuses_output(56, |o, n| unsafe { vc_seal(r, rn, null(), 0, b"seven b".as_ptr(), 7, o, n) });
    refuses_overlap(10, 59, |d, o| unsafe { vc_seal(r, rn, null(), 0, d, 10, o, 59) });
    refuses_overlap(10, 49, |a, o| unsafe { vc_seal(r, rn, a, 10, null(), 0, o, 49) });
    assert_eq!(seal(&own[..32], b"", b""), Err(VC_BAD_POINT));
    assert_eq!(seal(b"", b"", b""), Err(VC_BAD_POINT));

    let sealed = seal(&own, b"aad", b"seven b").unwrap();
    let (s, n) = (sealed.as_ptr(), sealed.len());
    refuses_input(|q, m| unsafe { vc_seal_ephemeral(q, m, p, 33) });
    refuses_output(33, |o, m| unsafe { vc_seal_ephemeral(s, n, o, m) });
    refuses_overlap(56, 33, |q, o| unsafe { vc_seal_ephemeral(q, 56, o, 33) });
    assert_eq!(unsafe { vc_seal_ephemeral(s, 32, p, 33) }, VC_MALFORMED);
    assert_eq!(unsafe { vc_seal_ephemeral([0u8; 40].as_ptr(), 40, p, 33) }, VC_BAD_POINT);

    let d = device(&[1; 32]);
    let z = || handle(ecdh(d, &sealed[..33]));
    let live = z();
    let a = b"aad".as_ptr();
    refuses_input(|q, m| unsafe { vc_seal_open(live, q, m, a, 3, s, n, p, 256) });
    refuses_input(|q, m| unsafe { vc_seal_open(live, r, rn, q, m, s, n, p, 256) });
    refuses_input(|q, m| unsafe { vc_seal_open(live, r, rn, a, 3, q, m, p, 256) });
    refuses_output(7, |o, m| unsafe { vc_seal_open(live, r, rn, a, 3, s, n, o, m) });
    refuses_overlap(56, 7, |q, o| unsafe { vc_seal_open(live, r, rn, a, 3, q, 56, o, 7) });
    refuses_handles(z(), &[secret(0, &[1; 32]), d], |h| unsafe { vc_seal_open(h, r, rn, a, 3, s, n, p, 256) });
    // An answer that is not 32 bytes is none a device gives.
    assert_eq!(open(secret(1, &[1; 31]), &own, b"aad", &sealed), Err(VC_WRONG_KIND));
    // open_with_x says Decrypt for all of these.
    for cut in [0, 32, 33, 48, 55] {
        assert_eq!(open(live, &own, b"aad", &sealed[..cut]), Err(VC_DECRYPT), "{cut} bytes");
    }
    assert_eq!(open(secret(1, &[1; 32]), &own, b"aad", &sealed), Err(VC_DECRYPT));
    assert_eq!(open(live, &device_public(&[2; 32]), b"aad", &sealed), Err(VC_DECRYPT));
}

#[test]
fn random_checks_its_arguments() {
    let mut o = vec![0u8; (1 << 20) + 1];
    assert_eq!(unsafe { vc_random(null_mut(), 1) }, VC_BAD_ARG);
    assert_eq!(unsafe { vc_random(o.as_mut_ptr(), HUGE) }, VC_BAD_ARG);
    assert_eq!(unsafe { vc_random(null_mut(), 0) }, 0);
    assert_eq!(unsafe { vc_random(o.as_mut_ptr(), o.len()) }, VC_BAD_ARG);
    assert_eq!(unsafe { vc_random(o.as_mut_ptr(), 1 << 20) }, 1 << 20);
}

#[test]
fn no_panic_crosses_the_boundary() {
    assert_eq!(vc_test_panic(0), VC_INTERNAL);
    assert_eq!(vc_test_panic(1), VC_NO_RANDOM);
    assert_eq!(vc_test_panic(2), VC_INTERNAL);
    assert_eq!(vc_version(), 1);
}
