//! The output read back by an independent RFC 4180 reader: the same fields
//! as went in, from both sides.

use vb_csv::{blood::Blood, gen, rfc4180, seam_c::CSeam, Csv};
use vb_kit::Rng;
use vulti_core::totp::parse_otpauth;
use vulti_core::vault::Entry;

/// Rows checked, codes read back by Vulti's own reader, codes it refuses.
#[derive(Default, Debug)]
struct Seen {
    lists: usize,
    rows: usize,
    codes: usize,
    refused: usize,
}

fn check(entries: &[Entry], text: &str, seen: &mut Seen) {
    let rows = rfc4180::read(text).unwrap();
    assert_eq!(rows[0].join("|"), "Title|URL|Username|Password|Notes|OTPAuth");
    let logins: Vec<&Entry> = entries
        .iter()
        .filter(|e| !(e.deleted || e.file.is_some() || e.item.is_some()))
        .filter(|e| match (e.password.is_empty(), &e.totp) {
            (true, None) => e.passkey.is_none() && !e.host.is_empty(),
            _ => true,
        })
        .collect();
    assert_eq!(rows.len(), logins.len() + 1);
    for (row, e) in rows[1..].iter().zip(logins) {
        assert_eq!(row.len(), 6);
        assert!(row[0] == e.host && row[2] == e.username && row[3] == e.password && row[4] == e.notes);
        match vulti_core::login_page::open_url("", e.login_url.as_deref()) {
            Some(page) => assert_eq!(row[1], page),
            None if e.host.is_empty() => assert_eq!(row[1], ""),
            None => assert_eq!(row[1].strip_prefix("https://"), Some(e.host.as_str())),
        }
        match &e.totp {
            None => assert_eq!(row[5], ""),
            Some(t) => match parse_otpauth(&row[5]) {
                Ok(back) => {
                    // parse_otpauth's own limits: 6 to 8 digits, no period of 0.
                    let period = if t.period == 0 { 30 } else { t.period };
                    assert_eq!(
                        (back.algorithm, back.digits, back.period),
                        (t.algorithm, t.digits.clamp(6, 8), period)
                    );
                    if !t.issuer.is_empty() {
                        assert_eq!(back.issuer, t.issuer);
                    }
                    seen.codes += 1;
                }
                // A secret that is not base32, or empty.
                Err(_) => seen.refused += 1,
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
        check(&entries, std::str::from_utf8(&out.unwrap()).unwrap(), &mut seen);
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
