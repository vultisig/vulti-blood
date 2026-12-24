//! The output read back by an independent RFC 4180 reader: the same fields
//! as went in, from both sides.

use vb_csv::{blood::Blood, gen, rfc4180, seam_c::CSeam, Csv};
use vb_kit::Rng;
use vulti_core::totp::parse_otpauth;
use vulti_core::vault::Entry;

/// Rows checked, codes read back by Vulti's own reader, codes left out.
#[derive(Default, Debug)]
struct Seen {
    lists: usize,
    rows: usize,
    codes: usize,
    left_out: usize,
    /// Passwords a spreadsheet would take for a formula.
    formulas: usize,
}

fn check(entries: &[Entry], text: &str, seen: &mut Seen) {
    let rows = rfc4180::read(text).unwrap();
    assert!(!text.contains('\0'));
    assert_eq!(
        rows[0].join("|"),
        "Title|URL|Username|Password|Notes|OTPAuth"
    );
    let logins: Vec<&Entry> = entries
        .iter()
        .filter(|e| !(e.deleted || e.file.is_some() || e.item.is_some()))
        .filter(|e| {
            let code = e
                .totp
                .as_ref()
                .is_some_and(|t| !t.fixed && t.code_at(0).is_ok());
            !e.password.is_empty() || code || (e.passkey.is_none() && !e.host.is_empty())
        })
        .collect();
    assert_eq!(rows.len(), logins.len() + 1);
    for (row, e) in rows[1..].iter().zip(logins) {
        assert_eq!(row.len(), 6);
        // Unchanged, but for a NUL.
        let kept = |s: &str| s.replace('\0', "\u{fffd}");
        for (got, want) in [
            (0, &e.host),
            (2, &e.username),
            (3, &e.password),
            (4, &e.notes),
        ] {
            assert_eq!(row[got], kept(want));
        }
        match vulti_core::login_page::open_url("", e.login_url.as_deref()) {
            Some(page) => assert_eq!(row[1], page),
            None if e.host.is_empty() => assert_eq!(row[1], ""),
            None => assert_eq!(
                row[1].strip_prefix("https://"),
                Some(kept(&e.host).as_str())
            ),
        }
        match &e.totp {
            None => assert_eq!(row[5], ""),
            // A code that makes none here is not exported.
            Some(t) if t.fixed || t.code_at(0).is_err() => {
                assert_eq!(row[5], "");
                seen.left_out += 1;
            }
            Some(t) => match parse_otpauth(&row[5]) {
                Ok(back) => {
                    // parse_otpauth's own limits: 6 to 8 digits, no period of 0.
                    let period = if t.period == 0 { 30 } else { t.period };
                    assert_eq!(
                        (back.algorithm, back.digits, back.period),
                        (t.algorithm, t.digits.clamp(6, 8), period)
                    );
                    // The parser trims the account, as typing one does.
                    assert_eq!(
                        (back.issuer.as_str(), back.account.as_str()),
                        (t.issuer.as_str(), t.account.trim())
                    );
                    assert_eq!(
                        back.code_at(1_234_567_890).unwrap(),
                        t.code_at(1_234_567_890).unwrap()
                    );
                    seen.codes += 1;
                }
                Err(e) => panic!("{e}: {}", row[5]),
            },
        }
        seen.rows += 1;
    }
    seen.lists += 1;
}

fn round_trip(imp: &dyn Csv) {
    let mut r = Rng::new(4180);
    let mut seen = Seen::default();
    for _ in 0..2000 {
        let n = gen::size(&mut r);
        let input = gen::list(&mut r, n);
        let entries = vb_csv::read_entries(&input).unwrap();
        let (out, trap) = imp.logins_csv(&input);
        assert!(trap.is_none(), "{trap:?}");
        let text = out.unwrap();
        check(&entries, std::str::from_utf8(&text).unwrap(), &mut seen);
        // The counts, from the entries and the rows.
        let (counted, trap) = imp.export_logins(&input);
        assert!(trap.is_none(), "{trap:?}");
        let counted = counted.unwrap();
        assert_eq!(counted[16..], text);
        let own: Vec<&Entry> = entries
            .iter()
            .filter(|e| !(e.deleted || e.file.is_some() || e.item.is_some()))
            .collect();
        let rows = rfc4180::read(std::str::from_utf8(&text).unwrap())
            .unwrap()
            .len()
            - 1;
        let codes = own.iter().filter(|e| {
            e.totp
                .as_ref()
                .is_some_and(|t| t.fixed || t.code_at(0).is_err())
        });
        let passkeys = own.iter().filter(|e| e.passkey.is_some());
        let mut want = vec![];
        for n in [rows, codes.count(), passkeys.count()] {
            want.extend((n as u32).to_le_bytes());
        }
        assert_eq!(counted[..12], want);
        seen.formulas += own
            .iter()
            .filter(|e| e.password.starts_with(['=', '+', '-', '@', '\t', '\r']))
            .count();
    }
    println!("round trip, {}: {seen:?}", imp.name());
}

#[test]
fn reference_round_trips() {
    round_trip(&CSeam);
}

#[test]
fn blood_round_trips() {
    if let Some(b) = Blood::load() {
        round_trip(&b);
    }
}
