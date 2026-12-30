//! After a call into blood/keys returns, is anything of the key still in
//! memory? This searches every writable page of the process (heaps and
//! stacks, the dead stack below the stack pointer too) for the bytes of each
//! secret the call handled: src/scan.rs.
//!
//! The raw bytes of a key are never in the harness's memory: a file key goes
//! in as hex text, and what Blood computes on the way (the derived key,
//! HKDF's middle key, XChaCha20's subkey) is known here only masked (the
//! constants below, from `cargo run --bin wipe_expect`). So a hit is a copy
//! Blood left. The constants are checked against Rust at the END, after the
//! last search, because computing them puts them in Rust's memory.
//!
//! Two controls show the search can find what a missing wipe leaves:
//! vkt_leak_heap and vkt_leak_stack (harness/keys/testmode/testseam.blood).
//!
//! One test, alone in its binary: a second thread would spoil the search.

use vk_keys::scan::{find, masked_of_hex, wipe};
use std::cell::RefCell;
use std::rc::Rc;
use vk_keys::{blood, probe, rust, DECRYPT, MALFORMED};

// Test values, not secrets. Not patterns: a table of 00 01 02 … would match one.
const K_HEX: &[u8] = b"3f9c1a7de05b824416d8f2a37c6be90d5a41c7e2983b6f04d1a5e87c2b9f6013";
const K2_HEX: &[u8] = b"c41be07a59d3862f0b6de4a1975c38f2e61d0a94b37f582c6ae9041db5c8f327";
const S_HEX: &[u8] = b"b7e4092d6fa1c35884d07e1b9a2c56f3e8104b7d93c6a25f1e80d4b76a39c2e5";
const NONCE_HEX: &str = "6d2e91b4f07a3c58e1946b0d27fa85c39e10d47b2c6f8a53";
const HEAP_CONTROL_HEX: &[u8] = b"5e0fa3c81d6b92e47a35f0c8d1269be407c5ad38f1e6b29047da3c5e8f61b0d2";
const KEY_CONTROL_HEX: &[u8] = b"71d08e3ab4c65f29e0178b5cd9a2f6430c8e15b7a49d3f6e2850c1b7d3e9a046";
const KEY_CONTROL2_HEX: &[u8] = b"0b6e2f91c4a85d37e2906c1fb8d45a73916f0e2c5ba8d4713e60f9a2c85b17d4";
const RUST_CONTROL_HEX: &[u8] = b"e83a5d0c7f1962b4a0d73e5c18f9b6240d5ea7c3916b0f48d2a57c3e9160b8f5";
const STACK_CONTROL2_HEX: &[u8] = b"d6019c5be27a48f30a5d8e71c3b6f29047e1a05c9d38b6f2714ce0a85d93b61f";
const STACK_CONTROL_HEX: &[u8] = b"a92f5c0e73b8d14669e0f3a57c2d8b14f5069ce3a7d1b84e20c69f3d5a7e1b48";

// cargo run --offline --release --bin wipe_expect -- <K_HEX> <S_HEX> <NONCE_HEX>
const D_MASKED: &str = "120aefacc9fcc72d437101708297540e4e07d87b7f9bf66536cbd532e7aa0cf5";
const PRK_MASKED: &str = "1ee82c1c20e775a3b4b54040567f29b5837e2f3c5e08c1174aa5918e5743eae8";
const SUBKEY_MASKED: &str = "a66323b6f16b317610e5559bc06f9e807d0d5fc5ec94eefe6fc0c0797f22e98a";
const PB_MASKED: &str = "9466990389cddd330992df5cdcd238b4f27df8bb4fa5c3cb78d89e7dfb47b34f";
const SEALED_D: &str = "6d2e91b4f07a3c58e1946b0d27fa85c39e10d47b2c6f8a53b4508be1e895184865b7ae1972230c1dbf925ba6e41d9d0f8f";
const SUBKEY_D_MASKED: &str = "1177899ab54592aa8e5193b41cbecd03ecee1d3d83af4b6dae2ddde2de41a75f";

/// The whole needle, or any aligned 8 bytes of it: an allocator that writes a
/// word or two of its own into a freed block (Blood's does) leaves the rest.
fn find_any(masked: &[u8]) -> vk_keys::scan::Scanned {
    let mut all = find(masked);
    for part in masked.chunks(8).filter(|c| c.len() == 8) {
        let more = find(part);
        all.hits.extend(more.hits);
    }
    all
}

struct Report {
    lines: Vec<String>,
    left: u32,
}

impl Report {
    /// Searches for each needle; a hit is a failure.
    fn clean(&mut self, after: &str, needles: &[(&str, &[u8])]) {
        for (name, masked) in needles {
            let s = find_any(masked);
            let where_ = if s.hits.is_empty() {
                String::new()
            } else {
                format!(" ({} on this thread's stack, {} elsewhere)", s.hits.iter().filter(|h| h.on_this_stack).count(), s.hits.iter().filter(|h| !h.on_this_stack).count())
            };
            self.left += !s.hits.is_empty() as u32;
            self.lines.push(format!(
                "{} after {after}: {name}: {} found{where_} in {} KiB of {} regions",
                if s.hits.is_empty() { "ok  " } else { "LEFT" },
                s.hits.len(),
                s.bytes / 1024,
                s.regions
            ));
        }
    }
}

#[test]
fn nothing_of_a_key_is_left_in_memory() {
    let k = masked_of_hex(K_HEX);
    let k2 = masked_of_hex(K2_HEX);
    let k31 = k[..31].to_vec();
    let s = masked_of_hex(S_HEX);
    let d = hex::decode(D_MASKED).unwrap();
    let prk = hex::decode(PRK_MASKED).unwrap();
    let subkey = hex::decode(SUBKEY_MASKED).unwrap();
    let subkey_d = hex::decode(SUBKEY_D_MASKED).unwrap();
    let pb = hex::decode(PB_MASKED).unwrap();
    let nonce = hex::decode(NONCE_HEX).unwrap();
    let mut r = Report { lines: Vec::new(), left: 0 };

    // Before anything: none of it is in memory.
    r.clean("nothing (baseline)", &[("file key", &k), ("second key", &k2), ("shared secret", &s), ("derived key", &d), ("hkdf middle key", &prk), ("subkey", &subkey), ("pbkdf2 result", &pb)]);
    assert_eq!(r.left, 0, "the harness itself holds a needle:\n{}", r.lines.join("\n"));

    // The controls: bytes left on purpose are found.
    let heap_control = masked_of_hex(HEAP_CONTROL_HEX);
    let stack_control = masked_of_hex(STACK_CONTROL_HEX);
    let key_control = masked_of_hex(KEY_CONTROL_HEX);
    assert_eq!(blood::t_leak_heap(HEAP_CONTROL_HEX), 32);
    let heap_found = find_any(&heap_control).hits.len();
    assert_eq!(blood::t_leak_stack(STACK_CONTROL_HEX), 32);
    let stack_found = find_any(&stack_control).hits.len();
    assert_eq!(blood::t_leak_key(KEY_CONTROL_HEX), 0);
    let key_found = find_any(&key_control).hits.len();
    println!("control: a buffer of decoded hex freed unwiped on Blood's heap: found {heap_found} time(s)");
    println!("control: an array of decoded hex left unwiped on the stack: found {stack_found} time(s)");
    println!("control: a key released WITHOUT its wipe: found {key_found} time(s)");

    // While a key is held it is in memory exactly once: the search sees
    // Blood's heap, and using the key makes no second copy.
    let counts = Rc::new(RefCell::new(Vec::<(u64, usize, usize)>::new()));
    {
        let (c, k) = (counts.clone(), k.clone());
        assert_eq!(probe::with(move |what| { let s = find_any(&k); c.borrow_mut().push((what, s.hits.len(), s.hits.iter().filter(|h| h.on_this_stack).count())) }, || blood::t_probe_key(K_HEX)), 0);
    }
    {
        let (c, d, s) = (counts.clone(), d.clone(), s.clone());
        let mut sh = hex::decode(S_HEX).unwrap();
        let hook = move |what| {
            let (fd, fs) = (find_any(&d), find_any(&s));
            c.borrow_mut().push((what, fd.hits.len(), fd.hits.iter().filter(|h| h.on_this_stack).count()));
            c.borrow_mut().push((what + 1, fs.hits.len(), fs.hits.iter().filter(|h| h.on_this_stack).count()));
        };
        assert_eq!(probe::with(hook, || { let r = blood::t_probe_derived(&sh, b"wipe test key"); wipe(&mut sh); r }), 0);
    }
    // Right after release, before the call returns: with the wipe the key
    // is gone; without it (the control) it must still be there, or this
    // search could not tell a wipe from none.
    for wiped in [true, false] {
        let c = counts.clone();
        let needle = if wiped { k.clone() } else { key_control.clone() };
        let hex = if wiped { K_HEX } else { KEY_CONTROL2_HEX };
        let needle = if wiped { needle } else { masked_of_hex(hex) };
        assert_eq!(probe::with(move |what| { let s = find_any(&needle); c.borrow_mut().push((what, s.hits.len(), s.hits.iter().filter(|h| h.on_this_stack).count())) }, || blood::t_probe_released(hex, wiped)), 0);
    }
    // The stack: an array that is live is seen; what is left of it once the
    // function has returned is a matter of what ran since.
    let stack2 = masked_of_hex(STACK_CONTROL2_HEX);
    {
        let (c, n) = (counts.clone(), stack2.clone());
        assert_eq!(probe::with(move |what| { let s = find_any(&n); c.borrow_mut().push((what, s.hits.len(), s.hits.iter().filter(|h| h.on_this_stack).count())) }, || blood::t_probe_stack(STACK_CONTROL2_HEX)), 32);
    }
    let stack2_after = find_any(&stack2);
    println!(
        "control: that stack array after its function returned, unwiped: found {} time(s), {} on this thread's stack",
        stack2_after.hits.len(),
        stack2_after.hits.iter().filter(|h| h.on_this_stack).count()
    );
    // The system's own allocator, for comparison: 32 bytes freed unwiped by Rust.
    let rust_freed = {
        let v: Vec<u8> = RUST_CONTROL_HEX.chunks(2).map(|p| u8::from_str_radix(std::str::from_utf8(p).unwrap(), 16).unwrap()).collect();
        let v = std::hint::black_box(v);
        drop(v);
        find_any(&masked_of_hex(RUST_CONTROL_HEX)).hits.len()
    };
    println!("control: 32 bytes freed unwiped by Rust (the system's malloc): found {rust_freed} time(s)");
    let counts = counts.borrow().clone();
    for (what, n, on_stack) in &counts {
        let name = ["", "a file key while it is held, before use", "a file key while it is held, after an hmac under it", "a derived key while it is held", "the shared secret while it is held (the harness's own copy is one more)", "a key right after release WITH its wipe, before the call returns", "CONTROL: a key right after a release WITHOUT its wipe, before the call returns", "CONTROL: an array on Blood's stack while its function runs"][*what as usize];
        println!("live: {name}: in memory {n} time(s), {on_stack} of them on this thread's stack");
    }
    r.clean("the probes returned", &[("file key", &k), ("derived key", &d), ("shared secret", &s), ("hkdf middle key", &prk)]);

    // ---- a file key, through each operation
    let mut out = [0u8; 64];
    assert_eq!(blood::hex_round(K_HEX, &mut out), 64);
    r.clean("from_hex, put_hex, release", &[("file key", &k)]);
    let mut bad = K_HEX.to_vec();
    bad[63] = b'g';
    assert_eq!(blood::hex_round(&bad, &mut out), MALFORMED);
    r.clean("from_hex of 63 good digits and a bad one", &[("the 31 bytes decoded before it", &k31)]);
    let mut tag = [0u8; 32];
    assert_eq!(blood::hmac(K_HEX, b"data", &mut tag), 32);
    r.clean("hmac", &[("file key", &k)]);
    assert_eq!(blood::hmac_verify(K_HEX, b"data", &tag), 0);
    assert_eq!(blood::hmac_verify(K_HEX, b"datb", &tag), DECRYPT);
    r.clean("hmac verify, right and wrong", &[("file key", &k)]);
    assert_eq!(blood::same(K_HEX, K2_HEX), 0);
    assert_eq!(blood::same(K_HEX, K_HEX), 1);
    r.clean("comparing two keys", &[("file key", &k), ("second key", &k2)]);
    let mut sealed = [0u8; 49];
    assert_eq!(blood::t_seal(&nonce, 0, K_HEX, b"aad", b"under key", &mut sealed), 49);
    r.clean("seal", &[("file key", &k), ("subkey", &subkey)]);
    let mut plain = [0u8; 9];
    assert_eq!(blood::open(K_HEX, b"aad", &sealed, &mut plain), 9);
    r.clean("open", &[("file key", &k), ("subkey", &subkey)]);
    sealed[30] ^= 1;
    assert_eq!(blood::open(K_HEX, b"aad", &sealed, &mut plain), DECRYPT);
    assert_eq!(blood::open(K_HEX, b"aad", &sealed[..39], &mut plain), MALFORMED);
    assert_eq!(blood::open(K_HEX, b"aad", &sealed, &mut plain[..3]), vk_keys::TOO_SMALL);
    assert_eq!(blood::seal(K_HEX, b"aad", b"under key", &mut sealed[..48]), vk_keys::TOO_SMALL);
    r.clean("open and seal refused (wrong tag, too short, room too small)", &[("file key", &k), ("subkey", &subkey)]);

    // ---- a device key's answer, and what is derived from it
    let shared = || -> Vec<u8> { hex::decode(S_HEX).unwrap() };
    let mut sh = shared();
    let mut o = [0u8; 32];
    assert_eq!(blood::hkdf_tag(&sh, b"wipe test tag", &mut o), 32);
    wipe(&mut sh);
    r.clean("hkdf tag", &[("shared secret", &s), ("hkdf middle key", &prk)]);
    let mut sh = shared();
    assert_eq!(blood::hkdf_key_hmac(&sh, b"wipe test key", b"data", &mut o), 32);
    wipe(&mut sh);
    r.clean("hkdf key, then hmac under it", &[("shared secret", &s), ("hkdf middle key", &prk), ("derived key", &d)]);
    let mut sh = shared();
    let sealed_d = hex::decode(SEALED_D).unwrap();
    assert_eq!(blood::hkdf_key_open(&sh, b"wipe test key", b"aad", &sealed_d, &mut plain), 9);
    assert_eq!(&plain, b"under key");
    wipe(&mut sh);
    r.clean("hkdf key, then open under it", &[("shared secret", &s), ("hkdf middle key", &prk), ("derived key", &d), ("subkey", &subkey_d)]);
    let mut sh = shared();
    let mut digits = [0u8; 64];
    assert_eq!(blood::hkdf_key_hex(&sh, b"wipe test key", &mut digits), vk_keys::WRONG_KIND);
    wipe(&mut sh);
    r.clean("hkdf key, refused as hex", &[("shared secret", &s), ("derived key", &d)]);

    // ---- PBKDF2: the result is the caller's, who wipes its own copy
    let mut key = [0u8; 32];
    assert_eq!(blood::pbkdf2(b"wipe test passphrase", b"wipe test salt!!", 1000, &mut key), 32);
    let right = key.iter().zip(&pb).all(|(a, m)| *a ^ 0xff == *m);
    wipe(&mut key);
    assert!(right, "pbkdf2 gave another key than the constant");
    r.clean("pbkdf2", &[("pbkdf2 result", &pb)]);

    // ---- a key Blood drew itself: known here only as the hex it gave
    let mut fresh = [0u8; 64];
    assert_eq!(blood::file_key_hex(&mut fresh), 64);
    let fresh_masked = masked_of_hex(&fresh);
    r.clean("a new random file key, put_hex, release", &[("the new key", &fresh_masked)]);

    for l in &r.lines {
        println!("{l}");
    }

    // The constants were the right needles. (From here on Rust's memory has them.)
    let key = rust::key_of(K_HEX);
    let sh = shared();
    let mask = |b: &[u8]| b.iter().map(|x| !x).collect::<Vec<u8>>();
    let dk = rust::hkdf32(&sh, b"wipe test key");
    assert_eq!(mask(&dk), d, "D_MASKED");
    assert_eq!(mask(&rust::hkdf_prk(&sh)), prk, "PRK_MASKED");
    assert_eq!(mask(&rust::subkey(&key, &nonce)), subkey, "SUBKEY_MASKED");
    assert_eq!(mask(&rust::subkey(&dk, &nonce)), subkey_d, "SUBKEY_D_MASKED");
    assert_eq!(mask(&rust::pbkdf2(b"wipe test passphrase", b"wipe test salt!!", 1000)), pb, "PB_MASKED");
    // And the search sees Rust's copies now, as it should.
    let after = find_any(&d).hits.len();
    println!("control: the derived key after Rust computed it (unwiped, on purpose): found {after} time(s)");

    assert_eq!(counts.len(), 7, "each probe was called");
    assert!(key_found > 0 && counts[5].1 > 0, "the search does not find a key released without its wipe: it proves nothing about the heap");
    assert!(counts[6].2 > 0, "the search does not see a live array on Blood's stack");
    assert_eq!((counts[0].1, counts[1].1, counts[2].1), (5, 5, 5), "a held key is in memory exactly once (whole, and its four parts)");
    assert_eq!(counts[3].1, 10, "a held shared secret is in memory once besides the harness's own");
    assert_eq!(counts[4].1, 0, "a released key is gone at once");
    let _ = (heap_found, stack_found, key_found, rust_freed);
    assert_eq!(r.left, 0, "something of a key was left in memory");
}
