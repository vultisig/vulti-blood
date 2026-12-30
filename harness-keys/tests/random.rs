//! The system's random source as blood/keys reaches it. This proves the
//! PLUMBING (the bytes come from the system, every byte of the room is
//! filled, nothing repeats, errors are errors), not the quality of the
//! system's generator: no test of a million draws can.

use std::collections::HashSet;
use std::ffi::{c_char, c_int, c_void, CStr};
use vk_keys::{blood, env, BAD_ARG, NO_RANDOM};

const KEY_HEX: &[u8] = b"808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f";

#[test]
fn a_million_draws_of_32_bytes() {
    let draws = env("VK_DRAWS", 1_000_000) as usize;
    let mut seen: HashSet<[u8; 32]> = HashSet::with_capacity(draws);
    let mut ones_at = [0u64; 256];
    let mut bytes = [0u64; 256];
    let (mut repeats, mut zeros) = (0u64, 0u64);
    for _ in 0..draws {
        let mut b = [0u8; 32];
        assert_eq!(blood::random(&mut b), 32);
        zeros += (b == [0u8; 32]) as u64;
        for (i, x) in b.iter().enumerate() {
            bytes[*x as usize] += 1;
            for bit in 0..8 {
                ones_at[8 * i + bit] += ((x >> bit) & 1) as u64;
            }
        }
        repeats += !seen.insert(b) as u64;
    }
    assert_eq!(repeats, 0, "a draw came twice");
    assert_eq!(zeros, 0, "a draw was all zero");
    // Bit balance. Of n fair bits the ones are n/2 give or take sqrt(n)/2;
    // six of those is allowed, which a fair source fails once in 5e8 runs.
    let n = draws as f64;
    let total: u64 = ones_at.iter().sum();
    let z_all = (total as f64 - 128.0 * n) / (256.0 * n).sqrt() * 2.0;
    let z_max = ones_at.iter().map(|o| ((*o as f64 - n / 2.0) / n.sqrt() * 2.0).abs()).fold(0.0, f64::max);
    // Each byte value 1/256 of the bytes: chi-square, 255 degrees of freedom
    // (mean 255, deviation 22.6).
    let expect = 32.0 * n / 256.0;
    let chi2: f64 = bytes.iter().map(|c| (*c as f64 - expect).powi(2) / expect).sum();
    println!(
        "random: {draws} draws of 32 bytes: repeats {repeats}, all-zero {zeros}; ones {total} of {} bits \
         ({z_all:+.2} deviations); worst of the 256 bit places {z_max:.2} deviations; byte values chi-square {chi2:.1} (255 expected)",
        256 * draws
    );
    assert!(z_all.abs() < 6.0, "the bits are not balanced");
    if draws >= 100_000 {
        assert!(z_max < 6.0, "a bit place is not balanced");
        assert!(chi2 < 255.0 + 6.0 * 22.6 && chi2 > 255.0 - 6.0 * 22.6, "the byte values are not even");
    }
}

#[test]
fn every_length_is_filled() {
    // Around getentropy's 256-byte step, and the most one call gives.
    for n in [0usize, 1, 2, 31, 255, 256, 257, 511, 512, 513, 4096, 65537, 1 << 20] {
        let mut a = vec![0u8; n];
        let mut b = vec![0u8; n];
        assert_eq!(blood::random(&mut a), n as i64);
        assert_eq!(blood::random(&mut b), n as i64);
        // Every 16-byte piece was written (2^-128 that one is zero by chance),
        // and the two draws share none.
        for (x, y) in a.chunks(16).zip(b.chunks(16)) {
            if x.len() == 16 {
                assert!(x.iter().any(|v| *v != 0), "a piece of {n} bytes was left zero");
                assert_ne!(x, y, "two draws of {n} bytes share a piece");
            }
        }
        if n > 0 && n < 16 {
            // A short draw: 64 of them are not all the same.
            let all: HashSet<Vec<u8>> = (0..64).map(|_| { let mut c = vec![0u8; n]; blood::random(&mut c); c }).collect();
            assert!(all.len() > 1);
        }
    }
    let mut big = vec![0xa5u8; (1 << 20) + 1];
    assert_eq!(blood::random(&mut big), BAD_ARG);
    assert!(big.iter().all(|v| *v == 0xa5), "a refused call wrote");
}

#[test]
fn file_keys_and_nonces_do_not_repeat() {
    let n = env("VK_KEYS", 100_000) as usize;
    let mut keys: HashSet<[u8; 64]> = HashSet::with_capacity(n);
    for _ in 0..n {
        let mut k = [0u8; 64];
        assert_eq!(blood::file_key_hex(&mut k), 64);
        assert!(k.iter().all(|c| c.is_ascii_digit() || (b'a'..=b'f').contains(c)));
        assert!(keys.insert(k), "a file key came twice");
    }
    let m = n / 5;
    let mut nonces: HashSet<[u8; 24]> = HashSet::with_capacity(m);
    for _ in 0..m {
        let mut sealed = [0u8; 45];
        assert_eq!(blood::seal(KEY_HEX, b"aad", b"plain", &mut sealed), 45);
        assert!(nonces.insert(sealed[..24].try_into().unwrap()), "a nonce came twice");
        let mut back = [0u8; 5];
        assert_eq!(blood::open(KEY_HEX, b"aad", &sealed, &mut back), 5);
        assert_eq!(&back, b"plain");
    }
    println!("random: {n} new file keys, none twice; {m} seals, no nonce twice, each opens");
}

#[test]
fn threads_draw_their_own() {
    let per = 20_000;
    let all: Vec<HashSet<[u8; 32]>> = std::thread::scope(|s| {
        let hs: Vec<_> = (0..8)
            .map(|_| {
                s.spawn(move || {
                    let mut set = HashSet::with_capacity(per);
                    for _ in 0..per {
                        let mut b = [0u8; 32];
                        assert_eq!(blood::random(&mut b), 32);
                        set.insert(b);
                    }
                    set
                })
            })
            .collect();
        hs.into_iter().map(|h| h.join().unwrap()).collect()
    });
    let mut union = HashSet::new();
    for s in &all {
        assert_eq!(s.len(), per);
        union.extend(s.iter().copied());
    }
    assert_eq!(union.len(), 8 * per, "two threads drew the same bytes");
}

/// TEST MODE's broken system: each drawing operation says VC_NO_RANDOM and
/// gives nothing.
#[test]
fn no_random_is_an_error() {
    let mut out = [0xa5u8; 64];
    assert_eq!(blood::t_no_random(0, KEY_HEX, &mut out), NO_RANDOM);
    assert_eq!(out, [0u8; 64], "random: the room is wiped, never the failing system's bytes");
    let mut out = [0xa5u8; 64];
    assert_eq!(blood::t_no_random(1, KEY_HEX, &mut out), NO_RANDOM);
    assert_eq!(out, [0xa5u8; 64], "file key: no digits of a key that was not made");
    let mut out = [0xa5u8; 64];
    assert_eq!(blood::t_no_random(2, KEY_HEX, &mut out), NO_RANDOM);
    assert_eq!(out, [0xa5u8; 64], "seal: nothing sealed under a nonce that was not drawn");
}

#[repr(C)]
struct DlInfo {
    fname: *const c_char,
    fbase: *mut c_void,
    sname: *const c_char,
    saddr: *mut c_void,
}

extern "C" {
    fn getentropy(buf: *mut c_void, len: usize) -> c_int;
    fn dladdr(addr: *const c_void, info: *mut DlInfo) -> c_int;
    #[cfg_attr(target_os = "linux", link_name = "__errno_location")]
    fn __error() -> *mut c_int;
}

/// What the one C function blood/keys imports is on this system, and how it
/// answers at its limit.
#[test]
fn the_system_call() {
    let mut info = DlInfo { fname: std::ptr::null(), fbase: std::ptr::null_mut(), sname: std::ptr::null(), saddr: std::ptr::null_mut() };
    assert_ne!(unsafe { dladdr(getentropy as *const c_void, &mut info) }, 0);
    let image = unsafe { CStr::from_ptr(info.fname) }.to_string_lossy().into_owned();
    let symbol = unsafe { CStr::from_ptr(info.sname) }.to_string_lossy().into_owned();
    let mut buf = [0u8; 257];
    let ok = unsafe { getentropy(buf.as_mut_ptr().cast(), 256) };
    let over = unsafe { getentropy(buf.as_mut_ptr().cast(), 257) };
    let errno = unsafe { *__error() };
    println!("getentropy is `{symbol}` of {image}; 256 bytes answers {ok}; 257 bytes answers {over} (errno {errno})");
    assert_eq!(ok, 0);
    assert_eq!(over, -1, "more than 256 bytes is an error, not a short read");
}
