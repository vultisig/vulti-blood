//! After a call into the Blood library no secret of the item is left in the
//! process: every writable page is searched, the heap Blood keeps to reuse
//! and the stack among them. macOS only.
#![cfg(target_os = "macos")]

use std::ffi::c_void;
use vb_item::{blood::BloodSeam, seam_c::SeamFn};

extern "C" {
    static mach_task_self_: u32;
    fn mach_vm_region(t: u32, at: *mut u64, size: *mut u64, flavor: i32, info: *mut i32, n: *mut u32, obj: *mut u32) -> i32;
    fn mach_vm_read_overwrite(t: u32, at: u64, size: u64, to: u64, got: *mut u64) -> i32;
    fn memset_s(p: *mut c_void, max: usize, c: i32, n: usize) -> i32;
}

/// The secret, kept masked so that the search does not find its own.
const MASKED: [u8; 24] = {
    let mut m = *b"4919Zq7e5503Kw1x8826Rt5v";
    let mut i = 0;
    while i < m.len() {
        m[i] ^= 0x5A;
        i += 1;
    }
    m
};

fn wipe(b: &mut [u8]) {
    unsafe { memset_s(b.as_mut_ptr().cast(), b.len(), 0, b.len()) };
}

/// How many times the secret stands in writable memory.
fn copies(buf: &mut [u8]) -> usize {
    let (mut at, mut n) = (0u64, 0);
    let keep = MASKED.len() - 1;
    loop {
        let (mut size, mut info, mut count, mut obj) = (0u64, [0i32; 9], 9u32, 0u32);
        // VM_REGION_BASIC_INFO_64: the protection first.
        if unsafe { mach_vm_region(mach_task_self_, &mut at, &mut size, 9, info.as_mut_ptr(), &mut count, &mut obj) } != 0 {
            return n;
        }
        let mut from = at;
        while info[0] & 3 == 3 && from < at + size {
            let (len, mut got) = ((at + size - from).min(buf.len() as u64), 0u64);
            let to = buf.as_mut_ptr() as u64;
            // The buffer itself is not searched: it holds what was read.
            let own = from < to + buf.len() as u64 && to < from + len;
            if !own && unsafe { mach_vm_read_overwrite(mach_task_self_, from, len, to, &mut got) } == 0 {
                n += buf[..got as usize]
                    .windows(MASKED.len())
                    .filter(|w| w.iter().zip(&MASKED).all(|(a, b)| a ^ 0x5A == *b))
                    .count();
            }
            if len <= keep as u64 || from + len >= at + size {
                break;
            }
            from += len - keep as u64;
        }
        wipe(buf);
        at += size;
    }
}

/// `text` with the secret for each "@", in a buffer that never grew.
fn with_secret(text: &str) -> Vec<u8> {
    let mut v = Vec::with_capacity(text.len() * MASKED.len());
    for b in text.bytes() {
        if b == b'@' {
            v.extend(MASKED.iter().map(|m| m ^ 0x5A));
        } else {
            v.push(b);
        }
    }
    v
}

#[test]
fn blood_leaves_no_secret_behind() {
    let Some(blood) = BloodSeam::load_or_skip() else { return };
    let mut buf = vec![0u8; 1 << 16];
    let mut control = with_secret("@");
    assert_eq!(copies(&mut buf), 1, "the search finds one that is there");
    wipe(&mut control);
    assert_eq!(copies(&mut buf), 0);

    let card = r#"{"kind":"card","fields":{"number":"4111 1111 @","cvv":"@","notes":"@"}}"#;
    let escaped = r#"{"later":["\ud800"],"kind":"ssh","fields":{"private_key":"a\n@\n","public_key":"-----\n@"}}"#;
    let unordered = r#"{"kind":"x","fields":{"z":"@","a":"@","z":"@\t"}}"#;
    let refused = r#"{"kind":"card","title":"@","fields":{"number":"@","a":"\n@","b":1}}"#;
    let wifi = r#"{"kind":"wifi","fields":{"ssid":"Home","password":"@;@"}}"#;
    let mut out = vec![0u8; 4096];
    let mut left = Vec::new();
    for (what, op, text) in [
        ("card", "json", card),
        ("card", "display_title", card),
        ("card", "search_text", card),
        ("escaped, read twice", "json", escaped),
        ("escaped", "display_title", escaped),
        ("a repeated key", "json", unordered),
        ("refused", "json", refused),
        ("network", "wifi_qr", wifi),
        ("a code", "from_wifi_qr", r#"WIFI:S:a;P:"@\;@";P:@;X:@;;"#),
        ("a card number", "card_network", "4111 @"),
    ] {
        let mut arg = with_secret(text);
        let f: SeamFn = blood.raw(op);
        blood.lib.enter_thread();
        unsafe { f.call(&[&arg], out.as_mut_ptr(), out.len()) };
        assert!(blood.lib.take_trap().is_none());
        wipe(&mut arg);
        wipe(&mut out);
        let n = copies(&mut buf);
        if n > 0 {
            left.push(format!("{op}, {what}: {n} left in all"));
        }
    }
    assert!(left.is_empty(), "{}", left.join("\n"));
}
