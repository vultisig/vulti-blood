//! Every operation of `totp` beside vulti-core's, on inputs read once: see
//! vb_kit::speed. What is made is wiped on both sides.
use std::hint::black_box;
use vb_kit::speed::{blood, lib, many, row};
use vulti_core::totp::{parse_otpauth, Totp};
use zeroize::{Zeroize, Zeroizing};

type Op = unsafe extern "C" fn(i64, u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> u64;

fn done(mut t: Totp) -> u64 {
    let n = t.secret.len() + t.issuer.len() + t.account.len() + 1;
    t.zeroize();
    n as u64
}

fn main() {
    let l = lib("totp");
    let f: Op = unsafe { l.sym("vbb_totp").unwrap() };
    let call = |op, a: &[u8], b: &[u8], n| blood(|ns, len| unsafe { f(op, n, a.as_ptr(), a.len(), b.as_ptr(), b.len(), ns, len) });
    let uri = |alg: &str, secret: &str| {
        format!("otpauth://totp/Northbank:jo%40example.com?secret={secret}&issuer=Northbank&digits=6&period=30&algorithm={alg}")
    };
    let (short, long) = ("GEZDGNBVGY3TQOJQ", "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ");
    let twenty = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
    let key = [7u8; 32];
    for (alg, secret, what) in [("SHA1", twenty, "SHA-1, 20 bytes"), ("SHA256", short, "SHA-256, 10 bytes"), ("SHA512", long, "SHA-512, 40 bytes")] {
        let t = parse_otpauth(&uri(alg, secret)).unwrap();
        let json = serde_json::to_vec(&t).unwrap();
        let text = std::str::from_utf8(&json).unwrap();
        row(&format!("code_at, {what}"), &|n| call(3, &json, b"", n), &|n| {
            let mut at = 1_790_000_000u64;
            let (mut sum, start) = (0, std::time::Instant::now());
            for _ in 0..n {
                at += 30;
                let (code, left) = black_box(&t).code_at(black_box(at)).unwrap();
                sum += Zeroizing::new(code).len() as u64 + left as u64;
            }
            (sum, start.elapsed().as_nanos() as u64)
        });
        row(&format!("piece_for, {what}"), &|n| call(4, &json, b"", n), &|n| many(n, || done(black_box(&t).piece_for(2, &key).unwrap())));
        let (p, q) = (t.piece_for(1, &key).unwrap(), t.piece_for(2, &key).unwrap());
        let (a, b) = (serde_json::to_vec(&p).unwrap(), serde_json::to_vec(&q).unwrap());
        row(&format!("join, {what}"), &|n| call(5, &a, &b, n), &|n| many(n, || done(Totp::join(black_box(&p), &q).unwrap())));
        row(&format!("read, {what}"), &|n| call(1, &json, b"", n), &|n| many(n, || done(serde_json::from_str(black_box(text)).unwrap())));
        row(&format!("written, {what}"), &|n| call(2, &json, b"", n), &|n| many(n, || Zeroizing::new(serde_json::to_vec(black_box(&t)).unwrap()).len() as u64));
        if alg == "SHA1" {
            row("is_owner_marker", &|n| call(9, &json, b"", n), &|n| many(n, || black_box(&t).is_owner_marker() as u64));
        }
    }
    let big = format!("otpauth://totp/{}?secret={}&issuer={}", "%C3%A9".repeat(2000), "GEZDGNBV".repeat(1000), "Northbank%20".repeat(1000));
    for (what, u) in [("a link", uri("SHA1", twenty)), ("the least there is", format!("otpauth://totp/a?secret={twenty}")), ("32 KB", big), ("no link", "https://example.com".into())] {
        row(&format!("parse_otpauth, {what}"), &|n| call(6, u.as_bytes(), b"", n), &|n| many(n, || parse_otpauth(black_box(&u)).map_or(1, done)));
    }
    for (what, s) in [("as stored", twenty), ("typed", "gezd gnbv gy3t qojq gezd gnbv gy3t qojq")] {
        row(&format!("from_secret, {what}"), &|n| call(7, s.as_bytes(), b"", n), &|n| many(n, || done(Totp::from_secret(black_box(s), "Example", "me@example.com").unwrap())));
    }
    row("fixed_value, a CVV", &|n| call(8, b"123", b"", n), &|n| many(n, || done(Totp::fixed_value(black_box("123")).unwrap())));
}
