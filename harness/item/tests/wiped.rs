//! After a call into the Blood library no secret of the item is left in the
//! process: every writable page is searched, the heap Blood keeps to reuse
//! and the stack among them. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use vb_kit::memory;
use vb_item::{blood::BloodSeam, seam_c::SeamFn};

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
    memory::wipe(b);
}

/// How many times the secret stands in writable memory. `buf` itself is not
/// searched, for it holds what was read; the memory beside it is, for on
/// Linux it is one mapping with the rest of the heap.
fn copies(buf: &mut [u8]) -> usize {
    let mut n = 0;
    let keep = MASKED.len() as u64 - 1;
    let own = buf.as_ptr() as u64..buf.as_ptr() as u64 + buf.len() as u64;
    for region in memory::writable() {
        let before = region.start..region.end.min(own.start);
        let after = region.start.max(own.end)..region.end;
        for part in [before, after] {
            // A region that does not touch the buffer is one of the two whole.
            let mut from = part.start;
            while from < part.end {
                let len = (part.end - from).min(buf.len() as u64);
                if let Some(got) = memory::read(from, &mut buf[..len as usize]) {
                    n += buf[..got]
                        .windows(MASKED.len())
                        .filter(|w| w.iter().zip(&MASKED).all(|(a, b)| a ^ 0x5A == *b))
                        .count();
                }
                if len <= keep || from + len >= part.end {
                    break;
                }
                from += len - keep;
            }
        }
        wipe(buf);
    }
    n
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
        // Not secrets, but the core wipes the text it joins them in: long enough to grow a few times.
        ("a title and fields", "search_text", r#"{"kind":"identity","title":"@","fields":{"document":"@","name":"@@@@@@@@@@@@","number":"@","issuer":"@"}}"#),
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
