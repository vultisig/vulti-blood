//! A secret is kept as harden-totp keeps one from a link: its
//! `canonical_secret`, reached through `parse_otpauth`, against this
//! module's, in Rust and in Blood.

use vb_code_import::{blood::Blood, Case, Seam};
use vb_kit::Rng;
use vulti_core::code_import::parse_export;
use vulti_core_totp::totp::parse_otpauth;

fn key(r: &mut Rng) -> String {
    let usual: Vec<char> = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567abcdefghijklmnopqrstuvwxyz".chars().collect();
    let odd: Vec<char> = "= -\t\n\u{b}\u{c}\r\u{1c}\u{1f}\u{85}\u{a0}\u{2028}\u{3000}\u{200b}01189_+/.ıſKÉ\u{0}".chars().collect();
    // One in three of nothing but letters, so of every length.
    let mix = *r.pick(&[0u64, 1, 6]);
    (0..r.below(70))
        .map(|_| {
            let from = match (r.below(20) < mix, r.chance(2, 3)) {
                (false, _) => &usual[..],
                (_, true) => &odd[..3],
                _ => &odd[..],
            };
            *r.pick(from)
        })
        .collect()
}

#[test]
fn a_secret_is_kept_as_harden_totp_keeps_it() {
    let cases: u64 = std::env::var("VB_DIFF_CASES").ok().and_then(|n| n.parse().ok()).unwrap_or(10_000);
    let blood = Blood::load();
    let mut r = Rng::new(20_261_224);
    let (mut kept, mut refused, mut lengths) = (0u64, 0u64, [0u64; 8]);
    let mut check = |key: &str| {
        let written: String = key.bytes().map(|b| format!("%{b:02X}")).collect();
        let link = format!("otpauth://totp/x?secret={written}");
        let theirs = parse_otpauth(&link).ok().map(|t| t.secret);
        let json = serde_json::json!({"services": [{"secret": key, "otp": {}}]}).to_string();
        for file in [&link, &json] {
            let c = parse_export(file.as_bytes()).unwrap();
            assert_eq!(c.codes.len() + c.skipped.len(), 1);
            let ours = c.codes.first().map(|t| t.secret.clone());
            assert!(ours == theirs, "{key:?}: {ours:?}, and harden-totp {theirs:?}");
            if let Some(b) = &blood {
                let case = Case::Export(file.clone().into_bytes());
                assert!(b.call(&case) == vb_code_import::reference::Reference.call(&case) && b.trap().is_none(), "{key:?}: Blood");
            }
        }
        match theirs {
            Some(_) => kept += 1,
            None => refused += 1,
        }
        lengths[key.chars().filter(|c| c.is_ascii_alphanumeric()).count() % 8] += 1;
    };
    // Every key of up to two letters, and every letter as the last of each length.
    let letters: Vec<char> = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".chars().collect();
    for a in &letters {
        check(&a.to_string());
        for b in &letters {
            check(&format!("{a}{b}"));
        }
        for n in 0..24 {
            check(&format!("{}{a}", "7".repeat(n)));
        }
    }
    // This module takes at most 1,024 letters, totp any number.
    check(&"7".repeat(1024));
    check(&"7".repeat(1023));
    for _ in 0..cases {
        check(&key(&mut r));
    }
    println!("{kept} kept alike, {refused} refused alike; by letters past a multiple of 8: {lengths:?}; Blood: {}", blood.is_some());
}
