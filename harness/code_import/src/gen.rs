//! Inputs: valid transfer codes, exports and vaults, and what damage makes
//! of them. All secrets are made up.

use crate::{reference::put_totps, Case};
use vb_kit::{Frame, Rng};
use vulti_core::sites::{normalize_host, site_of_login};
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::Entry;

const B32: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";

/// A base32 secret, sometimes as a person writes one, sometimes not one.
fn secret(r: &mut Rng) -> String {
    let n = *r.pick(&[16, 32, 26, 8, 2, 1, 0, 13, 103]);
    let mut s: String = (0..n).map(|_| *r.pick(B32) as char).collect();
    match r.below(12) {
        0 => s = s.to_ascii_lowercase(),
        1 => s.push_str("===="),
        2 => s.insert(s.len() / 2, ' '),
        3 => s.insert(s.len() / 2, *r.pick(&['1', '0', 'é', '-', '\u{A0}', '\u{3000}', '\u{200B}'])),
        4 => s = format!("\t{s}\u{2003}"),
        _ => {}
    }
    s
}

fn name(r: &mut Rng) -> String {
    match r.below(10) {
        0 => String::new(),
        1 => "  GitHub ".into(),
        2 => "Amazon Web Services".into(),
        3 => "bank.co.uk".into(),
        4 => "\u{A0}Ünï:cødé\u{2009}".into(),
        5 => {
            let n = r.below(12) as usize;
            r.text(n)
        }
        6 => "a:b:c".into(),
        _ => {
            let n = 1 + r.below(24) as usize;
            r.ascii(n)
        }
    }
}

// ------------------------------------------------------------- protobuf

fn varint(out: &mut Vec<u8>, mut n: u64) {
    while n > 127 {
        out.push(n as u8 | 0x80);
        n >>= 7;
    }
    out.push(n as u8);
}

/// A varint, now and then longer than it need be, or too long.
fn odd_varint(r: &mut Rng, out: &mut Vec<u8>, n: u64) {
    match r.below(150) {
        0 => {
            let mut v = Vec::new();
            varint(&mut v, n);
            *v.last_mut().unwrap() |= 0x80;
            while v.len() < 9 && r.chance(3, 4) {
                v.push(0x80);
            }
            v.push(*r.pick(&[0u8, 0x7f, 2, 0x80]));
            out.extend(v);
        }
        1 => {
            out.extend(std::iter::repeat_n(0xff, *r.pick(&[9usize, 10, 11])));
            out.push(*r.pick(&[0u8, 1, 0x7f]));
        }
        _ => varint(out, n),
    }
}

fn number(r: &mut Rng) -> u64 {
    match r.below(8) {
        0 => r.next_u64(),
        1 => u64::MAX,
        2 => (1 << 32) + r.below(3),
        _ => r.below(5),
    }
}

/// `fields`: ready-made fields, put in order or not, some twice, some lost,
/// unknown ones among them.
fn message(r: &mut Rng, mut fields: Vec<Vec<u8>>) -> Vec<u8> {
    if r.chance(1, 6) && !fields.is_empty() {
        let f = r.pick(&fields).clone();
        let at = r.below(fields.len() as u64 + 1) as usize;
        fields.insert(at, f);
    }
    if r.chance(1, 6) && fields.len() > 1 {
        let (a, b) = (r.below(fields.len() as u64), r.below(fields.len() as u64));
        fields.swap(a as usize, b as usize);
    }
    if r.chance(1, 10) && !fields.is_empty() {
        let at = r.below(fields.len() as u64) as usize;
        fields.remove(at);
    }
    if r.chance(1, 10) {
        let mut f = Vec::new();
        let wire = *r.pick(&[0u64, 1, 2, 5, 0, 1, 2, 5, 0, 1, 2, 5, 0, 1, 2, 5, 3, 4, 6, 7]);
        varint(&mut f, (r.below(9) << 3) | wire);
        match wire {
            0 => f.push(1),
            1 => f.extend([1; 8]),
            2 => f.extend([2, 9, 9]),
            5 => f.extend([1; 4]),
            _ => {}
        }
        let at = r.below(fields.len() as u64 + 1) as usize;
        fields.insert(at, f);
    }
    fields.concat()
}

fn bytes_field(r: &mut Rng, number: u64, body: &[u8]) -> Vec<u8> {
    let mut f = Vec::new();
    varint(&mut f, (number << 3) | 2);
    let len = body.len() as u64;
    let said = match r.below(300) {
        0 => len + 1,
        1 => u64::MAX,
        2 => len.wrapping_sub(1),
        3 => 1 << 63,
        _ => len,
    };
    odd_varint(r, &mut f, said);
    f.extend(body);
    f
}

fn int_field(r: &mut Rng, number: u64, n: u64) -> Vec<u8> {
    let mut f = Vec::new();
    varint(&mut f, number << 3);
    odd_varint(r, &mut f, n);
    f
}

fn text_bytes(r: &mut Rng) -> Vec<u8> {
    let mut b = name(r).into_bytes();
    if r.chance(1, 10) {
        let bad: [&[u8]; 8] = [
            b"\xff",
            b"\xe2\x82",
            b"\xf0\x9f\x98",
            b"\xc0\xaf",
            b"\xed\xa0\x80",
            b"\xf4\x90\x80\x80",
            b"\x80\x80",
            b"\xe0\x80\x80",
        ];
        let at = r.below(b.len() as u64 + 1) as usize;
        b.splice(at..at, r.pick(&bad).iter().copied());
    }
    b
}

fn payload(r: &mut Rng) -> Vec<u8> {
    let mut top = Vec::new();
    for _ in 0..r.below(5) {
        let n = *r.pick(&[10usize, 20, 32, 5, 1, 0, 64, 7]);
        let key = r.bytes(n);
        let mut f = vec![bytes_field(r, 1, &key)];
        for number in [2, 3] {
            let t = text_bytes(r);
            f.push(bytes_field(r, number, &t));
        }
        for number in 4..=6 {
            let n = if r.chance(1, 8) { self::number(r) } else { r.below(3) };
            f.push(int_field(r, number, n));
        }
        if r.chance(1, 4) {
            let n = number(r);
            f.push(int_field(r, 7, n));
        }
        let m = message(r, f);
        top.push(bytes_field(r, 1, &m));
    }
    let size = r.below(4);
    let index = r.below(size.max(1));
    let id = self::number(r);
    for (number, n) in [(2, 1), (3, size), (4, index), (5, id)] {
        let n = if r.chance(1, 40) { self::number(r) } else { n };
        top.push(int_field(r, number, n));
    }
    message(r, top)
}

// ---------------------------------------------------- base64 and the link

fn base64(r: &mut Rng, b: &[u8]) -> String {
    let url = r.chance(1, 4);
    let abc: &[u8] = if url {
        b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    } else {
        b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    };
    let mut s = String::new();
    for c in b.chunks(3) {
        let n = (0..3).fold(0u32, |n, i| (n << 8) | u32::from(*c.get(i).unwrap_or(&0)));
        for i in 0..=c.len() {
            s.push(abc[(n >> (18 - 6 * i)) as usize & 63] as char);
        }
    }
    if r.chance(3, 4) {
        while !s.len().is_multiple_of(4) {
            s.push('=');
        }
    }
    s
}

fn percent(r: &mut Rng, s: &str) -> String {
    let how = r.below(4);
    let mut out = String::new();
    for b in s.bytes() {
        let odd = !b.is_ascii_alphanumeric();
        if (how < 2 && odd) || (how == 2 && r.chance(1, 5)) {
            if r.chance(1, 2) {
                out.push_str(&format!("%{b:02X}"));
            } else {
                out.push_str(&format!("%{b:02x}"));
            }
        } else if b < 128 {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

fn link(r: &mut Rng, payload: &[u8]) -> String {
    let mut b = base64(r, payload);
    if r.chance(1, 8) {
        let at = r.below(b.len() as u64 + 1) as usize;
        b.insert_str(at, *r.pick(&[" ", "\t", "\r\n", "\u{c}", "\u{b}", "=", "*", "é", "%", "%zz", "\0"]));
    }
    let data = match r.below(8) {
        0 => b.replace('+', " "),
        1 => b,
        _ => percent(r, &b),
    };
    let head = *r.pick(&[
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data=",
        "OTPAUTH-Migration://offline?data=",
        "otpauth-migration://?x=1&data=",
        "otpauth-migration://offline?Data=AA&data=",
        "\u{A0} otpauth-migration://offline?data=",
        "otpauth-migration://a?b?data=",
        "otpauth-migration:/offline?data=",
    ]);
    let tail = *r.pick(&["", "", "", "", "&data=AAAA", "\n", "&", "\u{3000}"]);
    format!("{head}{data}{tail}")
}

fn otpauth(r: &mut Rng) -> String {
    let head = *r.pick(&[
        "otpauth://totp/",
        "otpauth://totp/",
        "otpauth://totp/",
        "otpauth://totp/",
        "otpauth://TOTP/",
        "otpauth://Totp/",
        "OTPAUTH://totp/",
        "otpauth://hotp/",
        "otpauth://HOTP/",
        "otpauth://steam/",
        "otpauth://totp",
        "otpauth://",
    ]);
    let mut label = name(r).replace(['\n', '\r'], "");
    if r.chance(2, 3) {
        label = percent(r, &label);
    }
    let mut s = format!("{head}{label}");
    if r.chance(1, 20) {
        return s;
    }
    s.push('?');
    let mut parts = Vec::new();
    if r.chance(9, 10) {
        let v = secret(r).replace(['\n', '\r'], "");
        parts.push(format!("secret={}", if r.chance(1, 2) { percent(r, &v) } else { v }));
    }
    if r.chance(1, 2) {
        let v = name(r).replace(['\n', '\r'], "");
        parts.push(format!("issuer={}", if r.chance(3, 4) { percent(r, &v) } else { v }));
    }
    if r.chance(1, 2) {
        parts.push(format!("digits={}", if r.chance(1, 2) { "8" } else { num_text(r) }));
    }
    if r.chance(1, 2) {
        parts.push(format!("period={}", if r.chance(1, 2) { "60" } else { num_text(r) }));
    }
    if r.chance(1, 2) {
        let a = *r.pick(&["SHA1", "sha256", "SHA512", "Sha-256", "SHA-1", "SHA2-56", "MD5", ""]);
        parts.push(format!("{}={a}", r.pick(&["algorithm", "ALGORITHM"])));
    }
    if r.chance(1, 8) {
        parts.push((*r.pick(&["", "secret", "=x", "issuer=%", "issuer=%4", "SECRET=AAAA", "secret=%FF", "a=b=c", "encoder=steam", "Encoder=", "digits=8", "period=60", "algorithm=SHA1", "encoder=&encoder=",
            "issuer=x%26Secret%3DAAAA"])).into());
    }
    if r.chance(1, 6) && parts.len() > 1 {
        parts.reverse();
    }
    s.push_str(&parts.join("&"));
    s
}

/// A number as text, at the edges of the types it is parsed as.
fn num_text(r: &mut Rng) -> &'static str {
    r.pick(&[
        "6", "7", "8", "30", "60", "0", "5", "9", "255", "256", "+8", "-0", "08", "4294967295", "4294967296",
        "18446744073709551615", "18446744073709551616", "", " 8", "8 ", "8.0", "+", "++8", "%38", "\u{661}", "1_0",
    ])
}

fn lines(r: &mut Rng) -> String {
    let mut s = String::new();
    for _ in 0..r.below(6) {
        match r.below(8) {
            0 => {
                let p = payload(r);
                s.push_str(&link(r, &p));
            }
            1 => s.push_str("not a link, ignored"),
            2 => {}
            // A line of before again.
            3 if !s.is_empty() => {
                let l = s.lines().next_back().unwrap_or("").to_string();
                s.push_str(&l);
            }
            _ => s.push_str(&otpauth(r)),
        }
        s.push_str(*r.pick(&["\n", "\n", "\r\n", "\n\n", " \n", "\r", "\u{85}\n", "\u{2028}"]));
    }
    s
}

// ------------------------------------------------------------------ JSON

fn quote(r: &mut Rng, s: &str) -> String {
    let mut out = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if (c as u32) < 0x20 || (r.chance(1, 20)) => {
                for u in c.encode_utf16(&mut [0; 2]) {
                    let e = format!("\\u{u:04x}");
                    // Now and then cut short: what comes next may complete it.
                    out.push_str(&e[..e.len() - r.chance(1, 60) as usize]);
                }
            }
            c => out.push(c),
        }
    }
    if r.chance(1, 150) {
        out.push_str(*r.pick(&["\\ud800", "\\udc00\\ud800", "\\ud800x", "\\x", "\n", "\\u12", "\\ud83d\\ude00", "\\/"]));
    }
    out.push('"');
    out
}

/// A number as JSON, or a value that is not one.
fn num_json(r: &mut Rng) -> String {
    match r.below(3) {
        0 => {
            let t = num_text(r);
            quote(r, t)
        }
        1 => (*r.pick(&["6", "8", "30", "60"])).into(),
        // Numbers serde_json refuses, or nearly does.
        _ if r.chance(1, 15) => (*r.pick(&[
            "1e309", "-1e400", "1E+99999999999", "1.7976931348623157e308", "1.7976931348623158e308",
            "1.7976931348623159e308", "17976931348623157081e289", "1.79769313486231580799e308", "01", "+1", "1.", ".5",
            "-", "1e",
        ]))
        .into(),
        _ => (*r.pick(&[
            "0", "7", "9", "-1", "-0", "6.0", "60.5", "1e2", "60.0", "6e1", "600e-1", "0.6e2", "59.99999999999999999999",
            "60.00000000000000000001", "60.00000000000001", "6000000000000000000000e-20", "4294967295.0", "4294967295.5", "60e-0",
            "0.00000000000000000000000000000006e33", "7e0", "7", "4294967295", "4294967296", "18446744073709551615",
            "18446744073709551616", "1e308", "1e-400", "0e999999999999", "null", "true", "[]", "{}",
        ]))
        .into(),
    }
}

/// A value where another kind belongs.
fn odd_value(r: &mut Rng) -> String {
    (*r.pick(&["null", "7", "\"\"", "[]", "{}", "true", "[[1,{\"secret\":\"x\"}]]", "1e400", "\"AAAA\"", "{\"slots\":[]}"])).into()
}

fn object(r: &mut Rng, mut fields: Vec<(&str, String)>) -> String {
    if r.chance(1, 12) && !fields.is_empty() {
        let at = r.below(fields.len() as u64) as usize;
        fields.remove(at);
    }
    if r.chance(1, 12) && !fields.is_empty() {
        let at = r.below(fields.len() as u64) as usize;
        fields[at].1 = odd_value(r);
    }
    if r.chance(1, 12) && !fields.is_empty() {
        // The same key again, with another value.
        let k = r.pick(&fields).0;
        let v = if r.chance(1, 2) { r.pick(&fields).1.clone() } else { odd_value(r) };
        let at = r.below(fields.len() as u64 + 1) as usize;
        fields.insert(at, (k, v));
    }
    if r.chance(1, 8) {
        fields.reverse();
    }
    let sp = *r.pick(&["", "", " ", "\n  ", "\t", "\r\n"]);
    let body: Vec<String> = fields
        .into_iter()
        .map(|(k, v)| {
            let k = if r.chance(1, 40) { format!("\\u{:04x}{}", k.as_bytes()[0], &k[1..]) } else { k.to_string() };
            format!("{sp}\"{k}\":{sp}{v}")
        })
        .collect();
    format!("{{{}{sp}}}", body.join(","))
}

fn algo(r: &mut Rng) -> String {
    let a = *r.pick(&["SHA1", "SHA1", "sha256", "SHA-256", "SHA512", "MD5", "", "S-H-A-1", "SHA224", " SHA1 "]);
    quote(r, a)
}

fn kind(r: &mut Rng) -> String {
    let k = *r.pick(&["totp", "totp", "totp", "TOTP", "", "hotp", "HOTP", "steam", "motp", " totp\u{A0}", "ＴＯＴＰ"]);
    if r.chance(1, 20) {
        return odd_value(r);
    }
    quote(r, k)
}

fn aegis(r: &mut Rng) -> String {
    let mut list = Vec::new();
    for _ in 0..r.below(5) {
        let (s, i, n) = (secret(r), name(r), name(r));
        let info = vec![
            ("secret", quote(r, &s)),
            ("algo", algo(r)),
            ("digits", num_json(r)),
            ("period", num_json(r)),
        ];
        let info = object(r, info);
        let e = vec![("type", kind(r)), ("name", quote(r, &n)), ("issuer", quote(r, &i)), ("info", info)];
        list.push(if r.chance(1, 30) { odd_value(r) } else { object(r, e) });
    }
    let slots = if r.chance(1, 12) { "[]".into() } else { "null".to_string() };
    let header = object(r, vec![("slots", slots), ("params", "null".into())]);
    let db = if r.chance(1, 12) {
        "\"c2VhbA==\"".into()
    } else {
        object(r, vec![("version", "3".into()), ("entries", format!("[{}]", list.join(",")))])
    };
    object(r, vec![("version", "1".into()), ("header", header), ("db", db)])
}

fn two_fas(r: &mut Rng) -> String {
    let mut list = Vec::new();
    for _ in 0..r.below(5) {
        let (s, i, n, l) = (secret(r), name(r), name(r), name(r));
        let mut otp = vec![("digits", num_json(r)), ("period", num_json(r)), ("algorithm", algo(r))];
        if r.chance(2, 3) {
            otp.push(("issuer", quote(r, &i)));
        }
        if r.chance(2, 3) {
            otp.push(("account", quote(r, &n)));
        }
        if r.chance(1, 2) {
            otp.push(("label", quote(r, &l)));
        }
        if r.chance(3, 4) {
            otp.push(("tokenType", kind(r)));
        }
        let otp = object(r, otp);
        let e = vec![("name", quote(r, &i)), ("secret", quote(r, &s)), ("otp", otp)];
        list.push(if r.chance(1, 30) { odd_value(r) } else { object(r, e) });
    }
    let mut top = vec![("services", format!("[{}]", list.join(","))), ("schemaVersion", "4".into())];
    if r.chance(1, 5) {
        top.push(("servicesEncrypted", (*r.pick(&["\"c2Vh:aXY=\"", "\"\"", "\" \\u00a0\"", "null", "null", "null", "[]", "7"])).into()));
    }
    if r.chance(1, 5) {
        top.push(("reference", (*r.pick(&["\"abc\"", "\"\"", "null", "null", "5"])).into()));
    }
    object(r, top)
}

/// Nesting next to serde_json's limit of 128.
fn deep(r: &mut Rng) -> String {
    let n = r.range(123, 131) as usize;
    let (open, close) = *r.pick(&[("[", "]"), ("{\"a\":", "}")]);
    let inner = *r.pick(&["1", "null", "[]", "{}"]);
    let v = format!("{}{inner}{}", open.repeat(n), close.repeat(n));
    format!("{{\"services\":[],\"x\":{v}}}")
}

fn export(r: &mut Rng) -> Vec<u8> {
    let s = match r.below(12) {
        0..=3 => aegis(r),
        4..=7 => two_fas(r),
        8 if r.chance(1, 3) => deep(r),
        _ => lines(r),
    };
    let head = *r.pick(&["", "", "", "", "\u{feff}", "\u{feff}\u{feff} ", " \u{feff}", "\u{2003}\n"]);
    let tail = *r.pick(&["", "", "", "", "", "\n", "\n", "\n", "\u{A0}", "\u{2028}", " x", "\0"]);
    format!("{head}{s}{tail}").into_bytes()
}

// ------------------------------------------------------------------ plan

const HOSTS: [&str; 26] = [
    "github.com", "www.github.com", "GitHub.com.", "bank.co.uk", "www.bank.co.uk", "aws.amazon.com",
    "signin.aws.amazon.com", "amazon.com", "mail.example.com", "solo.org", "localhost", "10.0.1.10", "[::1]",
    "192.168.1.10", "co.uk", "a..b", "", " github.com ", "münchen.de", "xn--mnchen-3ya.de", "x.github.io",
    "foo.x.github.io", "my-bank.com", "bankcouk.net", "under_score.com", "::ffff:1.2.3.4",
];
const ISSUERS: [&str; 24] = [
    "GitHub", "github.com", "login.GitHub.com", "Bank", "bank.co.uk", "BANK CO UK", "Amazon", "AWS",
    "Amazon Web Services", "Mail", "example.com", "Solo", "Nowhere", "new.example.net", "", " ", "a b.com",
    "10.0.1.10", "::1", "github.com.", "My Bank", "x.github.io", "München.de", ".",
];
const USERS: [&str; 18] = [
    "octo@example.com", "OCTO@example.com", "jo", " Jo ", "", " ", "other", "ΟΔΟΣ", "οδος", "οδοσ", "İstanbul",
    "i̇stanbul", "STRASSE", "straße", "ÉCOLE", "école", "\u{A0}jo\u{2003}", "K",
];

fn totp(r: &mut Rng, few: bool) -> Totp {
    Totp {
        secret: if few {
            (*r.pick(&["JBSWY3DPEHPK3PXP", "jbsw y3dp ehpk 3pxp==", "GEZDGNBVGY3TQOJQ", "MFRGGZDF", "", "é="])).into()
        } else {
            secret(r)
        },
        issuer: (*r.pick(&ISSUERS)).into(),
        account: (*r.pick(&USERS)).into(),
        digits: *r.pick(&[6, 6, 6, 6, 8, 5, 0, 9]),
        period: *r.pick(&[30, 30, 30, 30, 0, 60]),
        algorithm: *r.pick(&[Algorithm::Sha1, Algorithm::Sha1, Algorithm::Sha1, Algorithm::Sha256, Algorithm::Sha512]),
        piece: if r.chance(1, 10) { 3 } else { 0 },
        alone: r.chance(1, 10),
        fixed: r.chance(1, 10),
    }
}

fn entry(r: &mut Rng, i: usize) -> Entry {
    let mut e = Entry {
        id: if r.chance(1, 20) { "same".into() } else { format!("e{i}") },
        host: (*r.pick(&HOSTS)).into(),
        username: (*r.pick(&USERS)).into(),
        password: r.ascii(9),
        notes: if r.chance(1, 4) { r.text(9) } else { String::new() },
        quick: true,
        updated_at: r.below(1 << 40),
        deleted: r.chance(1, 12),
        ..Entry::default()
    };
    if r.chance(1, 12) {
        e.file = Some(Default::default());
    }
    if r.chance(1, 12) {
        e.item = Some(Default::default());
    }
    if r.chance(1, 4) {
        let few = r.chance(1, 3);
        e.totp = Some(totp(r, few));
    }
    e
}

/// A plan call as a real caller makes it, with the roots worked out: a
/// login's site as the vault's hosts are read (`site_of_login`), an issuer's
/// as any host is (`normalize_host`).
pub fn plan_case(entries: &[Entry], codes: &[Totp]) -> Case {
    plan_with(entries, codes, site_of_login, any_host)
}

/// The rule for an issuer.
pub fn any_host(h: &str) -> Option<String> {
    normalize_host(h).ok()
}

/// What works a site out of a host.
pub type Rule = fn(&str) -> Option<String>;

/// [`plan_case`] with other rules for the logins' sites and the issuers'.
pub fn plan_with(entries: &[Entry], codes: &[Totp], login: Rule, issuer: Rule) -> Case {
    let mut roots = Frame::new();
    let mut put = |list: Vec<Option<String>>| {
        roots.count(list.len() as u32);
        for root in list {
            match root {
                Some(root) => roots.u8(1).str(&root),
                None => roots.u8(0),
            };
        }
    };
    put(entries.iter().map(|e| login(&e.host)).collect());
    put(codes.iter().map(|c| issuer(&c.issuer)).collect());
    let mut c = Frame::new();
    put_totps(&mut c, codes);
    Case::Plan(serde_json::to_vec(entries).unwrap(), roots.into_vec(), c.into_vec())
}

fn plan(r: &mut Rng) -> Case {
    let entries: Vec<Entry> = (0..r.below(9) as usize).map(|i| entry(r, i)).collect();
    let codes: Vec<Totp> = (0..r.below(6)).map(|_| totp(r, true)).collect();
    plan_case(&entries, &codes)
}

/// Hosts and issuers that sites.rs reads otherwise than at 6fa515bb: dots at
/// the end, a last label that is a number, and names under a domain that gives
/// each customer one.
const SITES: [&str; 40] = [
    "bank.com", "bank.com.", "bank.com..", "www.Bank.com...", "bank.com. .", " bank.com.. ", "login.bank.com..", "bank..com",
    "acme.okta.com", "beta.okta.com", "a.acme.okta.com", "okta.com", "www.okta.com", "acme.okta.com..", "ACME.okta.com.",
    "acme.eu.auth0.com", "acme.zendesk.com", "beta.zendesk.com", "bucket.s3.amazonaws.com", "acme.blob.core.windows.net",
    "10.0.0.1", "10.0.0.01", "10.0.0.1..", "127.1", "127.0.0.1", "0x7f.0.0.1", "0X7F.1", "10.0.0.010", "nas.01", "nas.1", "256.1.1.1",
    "163", "0x7f", "1.2.3.4.5", "a.0xfffffffff", "a.0x", "localhost..", "[::1]..", "::1", ".",
];
/// Issuers that are a name and no site.
const NAMES: [&str; 12] = ["Bank", "Acme", "Beta", "Okta", "bankcom", "acmeoktacom", "www", "10", "nas", "zendesk", "", "a b.com"];

/// Few logins and codes among [`SITES`], so that they often meet.
pub fn plan_sites(r: &mut Rng) -> (Vec<Entry>, Vec<Totp>) {
    let near = |r: &mut Rng, at: usize| {
        let i = if r.chance(2, 3) { (at + r.below(8) as usize) % SITES.len() } else { r.below(SITES.len() as u64) as usize };
        SITES[i].to_string()
    };
    let at = r.below(SITES.len() as u64) as usize;
    let mut entries = Vec::new();
    for i in 0..1 + r.below(5) as usize {
        let mut e = entry(r, i);
        e.host = near(r, at);
        entries.push(e);
    }
    let mut codes = Vec::new();
    for _ in 0..1 + r.below(4) {
        let mut t = totp(r, true);
        t.issuer = if r.chance(1, 3) { (*r.pick(&NAMES)).into() } else { near(r, at) };
        codes.push(t);
    }
    (entries, codes)
}

/// The frames of a plan call cut or changed; the entries stay as serde
/// wrote them (the seam trusts them), or are not entries at all.
fn damaged_plan(r: &mut Rng) -> Case {
    let Case::Plan(mut e, mut roots, mut codes) = plan(r) else {
        unreachable!()
    };
    match r.below(6) {
        0 => e = (*r.pick(&[&b""[..], b"{}", b"[1]", b"[{}]", b"[", b"[{\"id\":\"a\"}]", b"null"])).to_vec(),
        1 => roots.truncate(r.below(roots.len() as u64) as usize),
        2 => codes.truncate(r.below(codes.len() as u64) as usize),
        3 => codes.push(0),
        4 => roots.push(0),
        // The count alone: more items than there are bytes for.
        _ => codes[..4].copy_from_slice(&r.pick(&[u32::MAX, 1 << 20, 7]).to_le_bytes()),
    }
    Case::Plan(e, roots, codes)
}

// ------------------------------------------------------------------ cases

/// [`case`], and one in six a plan of [`plan_sites`]. Apart from it, so that
/// the random cases of the vectors stay what they were.
pub fn any_case(r: &mut Rng) -> (Case, bool) {
    if r.chance(1, 6) {
        let (entries, codes) = plan_sites(r);
        return (plan_case(&entries, &codes), false);
    }
    case(r)
}

/// One random case, and whether it was damaged on purpose (three in four).
pub fn case(r: &mut Rng) -> (Case, bool) {
    let damage = r.chance(3, 4);
    let hits = if damage { *r.pick(&[1u64, 1, 1, 1, 2, 3]) } else { 0 };
    let c = match r.below(10) {
        0..=3 => {
            let mut p = payload(r);
            // Damage under the base64, where it reaches the protobuf.
            let below = r.chance(3, 4);
            if below {
                for _ in 0..hits {
                    r.damage(&mut p);
                }
            }
            let mut l = link(r, &p).into_bytes();
            if !below {
                for _ in 0..hits {
                    r.damage(&mut l);
                }
            }
            if r.chance(1, 10) {
                Case::Export(l)
            } else {
                Case::Migration(l)
            }
        }
        4..=8 => {
            let mut e = export(r);
            for _ in 0..hits {
                damage_text(r, &mut e);
            }
            Case::Export(e)
        }
        _ if damage => damaged_plan(r),
        _ => plan(r),
    };
    (c, damage)
}

/// [`Rng::damage`], and what suits text: another byte that means something
/// there, a piece twice, a piece moved.
fn damage_text(r: &mut Rng, v: &mut Vec<u8>) {
    if v.is_empty() || r.chance(1, 4) {
        return r.damage(v);
    }
    let at = r.below(v.len() as u64) as usize;
    match r.below(4) {
        0 | 1 => v[at] = *r.pick(b"{}[]\",:\\%&=?/0eE.-+ \n\xff\xc3\x00aZ"),
        2 => {
            let end = (at + 1 + r.below(40) as usize).min(v.len());
            let piece = v[at..end].to_vec();
            let to = r.below(v.len() as u64) as usize;
            v.splice(to..to, piece);
        }
        _ => {
            let end = (at + 1 + r.below(12) as usize).min(v.len());
            v.drain(at..end);
        }
    }
}

/// Every edge the Rust branches on, by name.
pub fn edges() -> Vec<(String, Case)> {
    let mut out: Vec<(String, Case)> = Vec::new();
    let mut link = |name: &str, payload: &[u8]| {
        let mut r = Rng::new(7);
        let b = base64(&mut r, payload).replace('+', "%2B").replace('/', "%2F");
        out.push((
            format!("payload: {name}"),
            Case::Migration(format!("otpauth-migration://offline?data={b}").into_bytes()),
        ));
    };
    // Each: secret "hello", then what the name says.
    let one = |body: &[u8]| {
        let mut p = vec![0x0a, body.len() as u8 + 7];
        p.extend(b"\x0a\x05hello");
        p.extend(body);
        p
    };
    link("a secret alone", &one(b""));
    link("no secret", b"\x0a\x02\x28\x02");
    link("empty parameters", b"\x0a\x00");
    link("version only", b"\x10\x01");
    link("type hotp", &one(b"\x30\x01"));
    link("type totp", &one(b"\x30\x02"));
    link("type 3", &one(b"\x30\x03"));
    link("type 2^32+2", &one(b"\x30\x82\x80\x80\x80\x10"));
    link("no type, and a counter", &one(b"\x38\x05"));
    link("type totp, and a counter", &one(b"\x30\x02\x38\x05"));
    link("a counter that is no number", &one(b"\x3a\x01x"));
    link("a digits field that is no number", &one(b"\x2a\x01\x02"));
    link("a version that is no number is not read", b"\x12\x01x");
    link("a batch size that is no number", b"\x1a\x01\x02");
    link("a damaged code, and a whole one", &[&b"\x0a\x0a\x12\x03I:a\x0a\x09abc"[..], &one(b"\x12\x03J:b")].concat());
    link("the same code twice", &[one(b"\x12\x03J:b"), one(b"\x12\x03J:b")].concat());
    link("field 0", b"\x00\x00");
    link("field number 2^29-1", b"\xf8\xff\xff\xff\x0f\x00");
    link("field number 2^29", b"\x80\x80\x80\x80\x10\x00");
    link("the tenth byte 1", b"\x10\xff\xff\xff\xff\xff\xff\xff\xff\xff\x01");
    link("the tenth byte 2", b"\x10\xff\xff\xff\xff\xff\xff\xff\xff\xff\x02");
    link("batch size 2^31-1", b"\x18\xff\xff\xff\xff\x07");
    link("batch size 2^31", b"\x18\x80\x80\x80\x80\x08");
    for n in [640usize, 641, 2000] {
        let mut m = vec![0x0a];
        varint(&mut m, n as u64);
        m.extend(vec![7; n]);
        let mut p = vec![0x0a];
        varint(&mut p, m.len() as u64);
        p.extend(m);
        link(&format!("a secret of {n} bytes"), &p);
    }
    for n in [5000usize, 5001] {
        link(&format!("{n} codes"), &b"\x0a\x00".repeat(n));
    }
    for a in 0..6u8 {
        link(&format!("algorithm {a}"), &one(&[0x20, a]));
        link(&format!("digits {a}"), &one(&[0x28, a]));
    }
    link("algorithm 2^64-1", &one(b"\x20\xff\xff\xff\xff\xff\xff\xff\xff\xff\x01"));
    link("algorithm 2^32+1", &one(b"\x20\x81\x80\x80\x80\x10"));
    link("a varint with bits past the 64th", &one(b"\x20\x81\x80\x80\x80\x80\x80\x80\x80\x80\x7e"));
    link("a varint of eleven bytes", &one(b"\x20\x81\x80\x80\x80\x80\x80\x80\x80\x80\x80\x00"));
    link("name with an issuer", &one(b"\x12\x06 I : a"));
    link("name with an issuer, and a blank issuer", &one(b"\x12\x03I:a\x1a\x01 "));
    link("name not UTF-8", &one(b"\x12\x04a\xff\xe2\x82"));
    link("a repeated secret: the last", &one(b"\x0a\x02hi"));
    link("a repeated secret: the last, empty", &one(b"\x0a\x00"));
    link("secret as a varint", b"\x0a\x02\x08\x01");
    link("field 1 as a varint", b"\x08\x01");
    link("fixed64 and fixed32 skipped", &one(b"\x41\x01\x02\x03\x04\x05\x06\x07\x08\x45\x01\x02\x03\x04"));
    link("fixed64 cut", b"\x41\x01\x02\x03\x04\x05\x06\x07");
    link("fixed32 cut", b"\x45\x01\x02\x03");
    for w in [3u8, 4, 6, 7] {
        link(&format!("wire type {w}"), &[0x08 | w, 0]);
    }
    link("length one past the end", b"\x0a\x03ab");
    link("length 2^64-1", b"\x0a\xff\xff\xff\xff\xff\xff\xff\xff\xff\x01ab");
    link("length 2^63", b"\x0a\x80\x80\x80\x80\x80\x80\x80\x80\x80\x01ab");
    link("a key cut", b"\x10\x01\x80");
    link("a length cut", b"\x0a\x80");
    link("an inner length past the inner end", b"\x0a\x04\x0a\x04ab\x10\x01");
    link("batch numbers", b"\x18\x03\x20\x02\x28\x92\x21");
    link("batch size 0", b"\x18\x00\x20\x01");
    link("batch size 2^32 is 0 is 1", b"\x18\x80\x80\x80\x80\x10");
    link("batch id negative", b"\x28\xff\xff\xff\xff\xff\xff\xff\xff\xff\x01");
    link("field number 2^61-1", b"\xf8\xff\xff\xff\xff\xff\xff\xff\xff\x01\x00");

    for (i, s) in [
        "",
        "otpauth-migration://",
        "otpauth-migration://offline",
        "otpauth-migration://offline?",
        "otpauth-migration://offline?data",
        "otpauth-migration://offline?data=",
        "otpauth-migration://offline?data==",
        "otpauth-migration://offline?data=A",
        "otpauth-migration://offline?data=EA",
        "otpauth-migration://offline?data=EAE",
        "otpauth-migration://offline?data=EAE=",
        "otpauth-migration://offline?data=EAE%3D%3D",
        "otpauth-migration://offline?data=EAE%3d*",
        "otpauth-migration://offline?data=E A E",
        "otpauth-migration://offline?data=E\tA\nE\r\u{c}",
        "otpauth-migration://offline?data=E\u{b}AE",
        "otpauth-migration://offline?data=E%",
        "otpauth-migration://offline?data=EAE%3",
        "otpauth-migration://offline?data=%45%41%45",
        "otpauth-migration://offline?data=%C3%A9",
        "otpauth-migration://offline?data=%FF",
        "otpauth-migration://offline?x=1&data=EAE&data=!",
        "otpauth-migration://offline?DATA=EAE",
        "otpauth-migration://offline?a?data=EAE",
        "OTPAUTH-MIGRATION://offline?data=EAE",
        "\u{A0}otpauth-migration://offline?data=EAE\u{3000}",
        "xotpauth-migration://offline?data=EAE",
        "otpauth://totp/x?data=EAE",
    ]
    .iter()
    .enumerate()
    {
        out.push((format!("link {i}"), Case::Migration(s.as_bytes().to_vec())));
        out.push((format!("link {i} as a file"), Case::Export(s.as_bytes().to_vec())));
    }
    out.push(("link not UTF-8".into(), Case::Migration(b"otpauth-migration://\xff".to_vec())));
    out.push(("file not UTF-8".into(), Case::Export(b"otpauth://totp/a?secret=AAAA\n\xff".to_vec())));

    out.extend(plan_edges());
    let mut file = |name: String, s: String| out.push((name, Case::Export(s.into_bytes())));
    hardened(&mut file);
    for v in [
        "6", "8", "99", "5", "0", "-0", "-1", "6.0", "8e0", "\"8\"", "\" +8 \"", "\"+\"", "\"-0\"", "\"\"", "null", "[]",
        "4294967295", "4294967296", "18446744073709551615", "18446744073709551616", "\"18446744073709551615\"",
        "\"18446744073709551616\"", "\"00000000000000000000000007\"", "\"\\u00a08\"", "1e308", "1e309", "-1e309",
        "1e400", "1e-400", "0e400", "0.0e99999999999", "1e99999999999", "1e-99999999999",
        "1.7976931348623157e308", "1.7976931348623158e308", "1.7976931348623159e308", "1.79769313486231580799e308",
        "17976931348623157081e289", "179769313486231570814e288", "18446744073709551616e289",
        "0.00000000000000000000000000000000000001e346", "0.1e309", "1.0e308", "10.0e308", "08", "+8", "8.", "1e+",
    ] {
        file(
            format!("aegis digits and period {v}"),
            format!("{{\"header\":{{}},\"db\":{{\"entries\":[{{\"info\":{{\"secret\":\"GEZDGNBV\",\"digits\":{v},\"period\":{v}}}}}]}}}}"),
        );
    }
    for z in [307usize, 308, 309, 320] {
        file(format!("an integer of 1 and {z} zeros"), format!("{{\"services\":[],\"x\":1{}}}", "0".repeat(z)));
        file(
            format!("1 and {z} zeros, e-20"),
            format!("{{\"services\":[],\"x\":1{}.5e-20}}", "0".repeat(z)),
        );
        file(format!("a fraction of {z} zeros"), format!("{{\"services\":[],\"x\":0.{}1e{z}}}", "0".repeat(z)));
    }
    for n in 124..=130usize {
        for (o, c) in [("[", "]"), ("{\"a\":", "}")] {
            for inner in ["1", "[]"] {
                file(
                    format!("nesting {n} of {o} around {inner}"),
                    format!("{{\"services\":[],\"x\":{}{inner}{}}}", o.repeat(n), c.repeat(n)),
                );
            }
        }
    }
    for (i, s) in [
        "{}",
        "{",
        "{}x",
        "{\"db\":1}",
        "{\"header\":1}",
        "{\"db\":null,\"header\":null}",
        "{\"db\":\"x\",\"header\":null}",
        "{\"db\":{},\"header\":{\"slots\":[]}}",
        "{\"db\":{\"entries\":{}},\"header\":{}}",
        "{\"db\":{\"entries\":[]},\"header\":[]}",
        "{\"db\":{\"entries\":[null,1,\"x\",[],{}]},\"header\":0}",
        "{\"db\":{\"entries\":[{\"type\":\"steam\"}]},\"header\":0,\"services\":[]}",
        "{\"db\":\"x\",\"db\":{\"entries\":[]},\"header\":0}",
        "{\"db\":{\"entries\":[]},\"db\":\"x\",\"header\":0}",
        "{\"services\":null}",
        "{\"services\":[]}",
        "{\"services\":{}}",
        "{\"services\":\"x\",\"reference\":\"y\"}",
        "{\"services\":[],\"reference\":\"\"}",
        "{\"services\":[],\"reference\":\" \\u00a0\"}",
        "{\"services\":[],\"reference\":\"\\u0000\"}",
        "{\"servicesEncrypted\":null}",
        "{\"servicesEncrypted\":\"x\"}",
        "{\"services\":[{}],\"servicesEncrypted\":\"x\"}",
        "{\"services\":[1,null,{\"secret\":\"AA\",\"otp\":[]}]}",
        "{\"services\":[{\"secret\":\"AA\",\"name\":\"n\",\"otp\":{\"label\":\"i:a:b\"}}]}",
        "{\"services\":[{\"secret\":\"AA\",\"name\":\"n\",\"otp\":{\"label\":\"only\",\"issuer\":\" \"}}]}",
        "{\"services\":[],\"x\":\"\\ud800\"}",
        "{\"services\":[],\"x\":\"\\ud83d\\ude00\"}",
        "{\"services\":[],\"x\":\"\\udc00\"}",
        "{\"services\":[],\"\\ud800\":1}",
        "{\"services\":[],\"x\":\"\t\"}",
        "{\"services\":[],\"x\":\"\u{7f}\"}",
        "{\"services\":[],}",
        "{\"services\":[],\"x\":\"1e999\"}",
        "{\"services\":[],\"x\":\"\\\"1e999\"}",
        "{\"services\":[],\"x\":\"\\\\\",\"y\":1e999}",
        "{\"services\":[],\"x\":1e999,\"x\":1}",
        "{\"services\":[]}\u{b}",
        "{\"services\":\u{b}[]}",
        "\u{feff}{\"services\":[]}",
        "\u{feff}\u{feff}\n{\"services\":[]}",
        " \u{feff}{\"services\":[]}",
        "\u{feff}",
        "[]",
        "otpauth://totp/a?secret=GEZDGNBV",
        "otpauth://totp/a?secret=GEZDGNB",
        "otpauth://totp/a?secret=A",
        "otpauth://totp/a?secret=AB",
        "otpauth://totp/a?secret=gezd%20gnbv%3D%3D",
        "otpauth://totp/a?secret=GEZD%C2%A0GNBV",
        "otpauth://totp/a?secret=GEZD%FFGNBV",
        "otpauth://totp/a?secret=GEZD1",
        "otpauth://totp/a?secret=GEZD&secret=",
        "otpauth://totp/a",
        "otpauth://totp/?secret=GEZD",
        "otpauth://totp/%20I%20:%20a%20:b?secret=GEZD",
        "otpauth://totp/I%3Aa?secret=GEZD&issuer=",
        "otpauth://totp/I:a?secret=GEZD&issuer=%20J%20",
        "otpauth://totp/a?SECRET=GEZD&Digits=7&PERIOD=1&Algorithm=sha256",
        "otpauth://totp/a?secret=GEZD&algorithm=SHA-256",
        "otpauth://totp/a?secret=GEZD&digits=300&period=4294967296",
        "otpauth://totp/a?secret=GEZD&digits=+7&period=+0",
        "otpauth://totp/a?secret=GEZD&digits=7&digits=",
        "otpauth://TOTP/a?secret=GEZD",
        "otpauth://Totp/I:a?secret=GEZD&issuer=x%20y",
        "OTPAUTH://totp/I:a?secret=GEZD",
        "otpauth://hotp/I:a?secret=GEZD&issuer=",
        "otpauth://hotp/a%3Ab%",
        "otpauth://steam/a?issuer=%41%4",
        "otpauth://",
        "otpauth:///",
        "otpauth://a?issuer=b/c",
        "otpauth://totp/a?x?issuer=q",
        "x\r\n\r\n otpauth://totp/a?secret=GEZD \r\notpauth://totp/b?secret=GEZD\rx",
        "otpauth://totp/a?secret=GEZD\notpauth-migration://offline?data=!",
    ]
    .iter()
    .enumerate()
    {
        file(format!("file {i}"), s.to_string());
    }
    out
}

/// Files for what the import refuses, skips or leaves unsaid on purpose
/// (blood/code_import/HARDENING.md).
fn hardened(file: &mut dyn FnMut(String, String)) {
    const KEY: &str = "GEZDGNBVGY3TQOJQ";
    for more in [
        "&digits=5", "&digits=9", "&digits=10", "&digits=262", "&digits=", "&period=", "&period=0", "&period=30.0",
        "&period=-30", "&period=30s", "&period=4294967295", "&algorithm=", "&algorithm=SHA1", "&algorithm=SHA-1",
        "&algorithm=sha-512", "&algorithm=MD5", "&algorithm=S-H-A-1", "&algorithm=SHA224", "&digits=6&digits=6",
        "&period=30&PERIOD=30", "&algorithm=SHA1&algorithm=SHA1", "&secret=GEZDGNBVGY3TQOJQ", "&encoder=steam",
        "&encoder=", "&encoder=&encoder=", "&issuer=A&issuer=B", "&issuer=A&issuer=", "=", "====", "=A", "A", "AA", "AE",
        "AAA", "AAAA", "AAAQ", "AAAAA", "AAAAAA", "AAAAAAA", "0", "-", "%20", "#f", "-", "--AAA", "0", "1", "8", "_", "=A=", "%C2%A0A", "%1fA", "%E2%80%A8A", "%C3%89",
    ] {
        file(format!("a link with {more}"), format!("otpauth://totp/Shop:bob?secret={KEY}{more}"));
    }
    for n in [1016usize, 1024, 1032] {
        file(format!("a secret of {n} letters"), format!("otpauth://totp/x?secret={}", "A".repeat(n)));
    }
    for n in [1024usize, 1025] {
        for digits in [6, 9] {
            let name = "n".repeat(n);
            file(format!("an account of {n} bytes, {digits} digits"), format!("otpauth://totp/{name}?secret={KEY}&digits={digits}"));
            file(format!("an issuer of {n} bytes, {digits} digits"), format!("otpauth://totp/x?issuer={name}&secret={KEY}&digits={digits}"));
        }
    }
    for s in [
        "otpauth://totp/Shop:bob&secret=GEZDGNBVGY3TQOJQ",
        "otpauth://totp/GEZDGNBVGY3TQOJQ",
        "otpauth://totp/Shop:bob?",
        "otpauth://totp/Shop:bob%3FSecret=GEZDGNBVGY3TQOJQ?digits=6",
        "otpauth://totp/bob?issuer=Shop%26secret%3DGEZDGNBVGY3TQOJQ",
        "otpauth://totp/bob?issuer=Shop%2526secret%253dGEZDGNBVGY3TQOJQ",
        "otpauth://hotp/gezdgnbvgy3tqojq:bob?secret=GEZDGNBVGY3TQOJQ",
        "otpauth://hotp/gezdgnb:bob?secret=GEZDGNB",
        "otpauth://hotp/gezdgnbv:bob?secret=GEZDGNBV",
        "otpauth://totp?secret=GEZDGNBVGY3TQOJQ",
        "OTPAUTH://TOTP/A:B?SECRET=GEZDGNBVGY3TQOJQ",
    ] {
        file(format!("names of {s}"), s.into());
    }
    let one = format!("otpauth://totp/Shop:bob?secret={KEY}");
    file("the same link twice".into(), format!("{one}\n{one}&issuer=Shop\n{one}&digits=8"));
    let part = |size: u8, index: u8, id: u8| {
        let b = base64(&mut Rng::new(7), &[0x18, size, 0x20, index, 0x28, id]);
        format!("otpauth-migration://offline?data={}\n", b.replace('+', "%2B"))
    };
    for (name, parts) in [
        ("1 of 3", vec![(3, 0, 1)]),
        ("1 and 3 of 3", vec![(3, 2, 1), (3, 0, 1)]),
        ("1 of 3, twice", vec![(3, 0, 1), (3, 0, 1)]),
        ("all of 2", vec![(2, 1, 1), (2, 0, 1)]),
        ("1 of 2 of each of two exports", vec![(2, 0, 1), (2, 0, 2)]),
        ("one id, two sizes", vec![(2, 0, 1), (4, 0, 1)]),
        ("4 of 3", vec![(3, 3, 1), (3, 0, 1)]),
    ] {
        file(format!("transfer codes {name}"), parts.into_iter().map(|(s, i, d)| part(s, i, d)).collect());
    }
    let json = |f: &str| f.replace('\'', "\"");
    for f in [
        "{'services':[],'servicesEncrypted':['x']}",
        "{'services':[],'servicesEncrypted':0}",
        "{'services':[],'reference':{'a':1}}",
        "{'services':[{}],'reference':'x'}",
        "{'services':null,'servicesEncrypted':'x'}",
        "{'version':1,'kdfParams':{'memLimit':1},'encryptedData':'x','encryptionNonce':'x'}",
        "{'version':1,'kdfParams':null,'encryptedData':'x'}",
        "{'version':1,'encryptedData':'x'}",
    ] {
        file(format!("sealed or not: {f}"), json(f));
    }
    for v in [
        "60", "60.0", "6e1", "600e-1", "60.5", "59.99999999999999999999", "60.00000000000000000001", "60.00000000000001",
        "6000000000000000000000e-20", "0.00000000000000000000000000000006e33", "60000000000000000000e-18", "-60", "-60.0",
        "4294967295.0", "4294967296.0", "4294967295.9999999999", "1e-320", "123456789012345678901e-400", "true", "[60]",
        "\"60.0\"", "\" 60\"", "\"\\u0036\\u0030\"",
    ] {
        for (key, kind) in [("period", "totp"), ("digits", "totp"), ("algo", "totp"), ("period", "hotp")] {
            file(
                format!("aegis {kind} {key} {v}"),
                format!("{{\"header\":{{}},\"db\":{{\"entries\":[{{\"type\":\"{kind}\",\"name\":\"a\",\"info\":{{\"secret\":\"{KEY}\",\"{key}\":{v}}}}}]}}}}"),
            );
        }
        file(
            format!("aegis type {v}"),
            format!("{{\"header\":{{}},\"db\":{{\"entries\":[{{\"type\":{v},\"info\":{{\"secret\":\"{KEY}\"}}}}]}}}}"),
        );
    }
    for s in [
        "GEZDGNBV\\u003d", "GEZDGNBV\\u003D\\u003d", "\\u0047EZDGNBV", "GEZD\\nGNBV", "GEZD\\/GNBV", "GEZD\\u0022", "GEZD\\u005c",
        "GEZD\\u0000", "GEZD\\u00a0GNBV", "GEZD\\u007f", "GEZD\\u0020GNBV", "GEZD\\\\u003d", "GEZD\\u003", "GEZD\\", "GEZD\\u00g0",
        // Escapes cut short, and what the Rust makes of them: it writes the
        // next one out first.
        "GEZD\\u004\\u0031", "GEZD\\u004\\u0031\\u003d", "GEZD\\u004\\u0047", "GEZD\\u00\\u0034\\u0031", "GEZD\\u\\u0030\\u0030\\u0034\\u0031",
        "GEZD\\u004\\/", "GEZD\\u004\\u0022", "GEZD\\u004\\u005c", "GEZD\\u004\\u001f", "GEZD\\u004\\u007f", "GEZD\\u004\\u007e", "GEZD\\u004\\n",
        "GEZD\\\\u004\\u0031", "GEZD\\u004\\\\u0031", "GEZD\\ud83\\u0064\\ude00", "GEZD\\ud83d\\ude0\\u0030", "GEZD\\u004\\u003", "GEZD\\u004\\u0131",
    ] {
        file(
            format!("a secret written {s}"),
            format!("{{\"services\":[{{\"secret\":\"{s}\",\"name\":\"\\u0041\\/\\u00e9\",\"otp\":{{}}}}]}}"),
        );
    }
    file("an escape outside a string".into(), "{\"services\":[\\u0031]}".into());
    // Past the limits, each by one.
    let lines = |n: usize| (0..n).map(|i| format!("otpauth://totp/{i}?secret=GEZDGNBV\n")).collect::<String>();
    file("5000 links".into(), lines(5000));
    file("5001 links".into(), lines(5001));
    file("the same link 5000 times".into(), "otpauth://totp/a?secret=GEZDGNBV\n".repeat(5000));
    file("the same link 5001 times".into(), "otpauth://totp/a?secret=GEZDGNBV\n".repeat(5001));
    file("repeats in an order of their own".into(), "cacbab".chars().map(|c| format!("otpauth://totp/{c}?secret=GEZDGNBV\n")).collect());
}

/// Vaults for what [`plan`] compares: names in any case, as Rust lower-cases
/// them, and codes by all that their numbers depend on.
fn plan_edges() -> Vec<(String, Case)> {
    let login = |id: &str, host: &str, username: &str| Entry {
        id: id.into(),
        host: host.into(),
        username: username.into(),
        ..Entry::default()
    };
    let code = |issuer: &str, account: &str| Totp::from_secret("GEZDGNBVGY3TQOJQ", issuer, account).unwrap();
    let mut out = Vec::new();
    // Two logins on the site, so that only the username decides.
    for (account, right, wrong) in [
        ("ΟΔΟΣ", "οδος", "οδοσ"),
        ("ΟΔΟΣ x", "οδος x", "οδοσ x"),
        ("ΟΔΟΣx", "οδοσx", "οδοςx"),
        ("ΟΔΟΣ.x", "οδοσ.x", "οδος.x"),
        ("ΟΔΟΣ.", "οδος.", "οδοσ."),
        ("Σ", "σ", "ς"),
        ("1Σ", "1σ", "1ς"),
        ("A\u{301}Σ", "a\u{301}ς", "a\u{301}σ"),
        ("İ", "i\u{307}", "i"),
        ("ẞ", "ß", "ss"),
        ("\u{3000}JO\u{A0}", "jo", "j"),
        // Eight bytes and more, and what is next to the letters.
        ("@ABCWXYZ[`az{", "@abcwxyz[`az{", "@abcwxyz{`az["),
        ("ZZZZZZZZ", "zzzzzzzz", "zzzzzzz"),
    ] {
        for (first, second) in [(right, wrong), (wrong, right)] {
            let entries = [login("1", "shop.com", first), login("2", "shop.com", second)];
            out.push((format!("plan: {account} is {right}, not {wrong}"), plan_case(&entries, &[code("shop.com", account)])));
        }
    }
    let there = |change: &dyn Fn(&mut Totp)| {
        let mut t = code("", "");
        t.secret = "gezd gnbv gy3t qojq==".into();
        change(&mut t);
        Entry { totp: Some(t), ..login("there", "shop.com", "jo") }
    };
    let changes: [(&str, &dyn Fn(&mut Totp)); 14] = [
        ("the same", &|_| {}),
        ("8 digits", &|t| t.digits = 8),
        ("5 digits, which count as 6", &|t| t.digits = 5),
        ("9 digits, which count as 8", &|t| t.digits = 9),
        ("60 seconds", &|t| t.period = 60),
        ("0 seconds, which count as 30", &|t| t.period = 0),
        ("SHA-256", &|t| t.algorithm = Algorithm::Sha256),
        ("a piece", &|t| t.piece = 1),
        ("a fixed value", &|t| t.fixed = true),
        ("no secret", &|t| t.secret = " =".into()),
        ("a letter that counts for nothing", &|t| t.secret.push('G')),
        ("bits left over", &|t| t.secret = "gezdgnbvgy3tqojqge".into()),
        ("dashes", &|t| t.secret = "GEZD-GNBV-GY3T-QOJQ".into()),
        ("a digit base32 does not have", &|t| t.secret.push('1')),
    ];
    for (name, change) in changes {
        let mut eight = code("Shop", "jo");
        eight.digits = 8;
        out.push((format!("plan: there with {name}"), plan_case(&[there(change)], &[code("Shop", "jo"), eight])));
        let mut odd = code("Shop", "jo");
        change(&mut odd);
        out.push((format!("plan: a code with {name}"), plan_case(&[there(&|_| {})], &[odd])));
    }
    let hosts = ["aws.amazon.com.", "aws.amazon.com", ".amazon.com"];
    let entries: Vec<Entry> = hosts.iter().map(|h| login(h, h, "jo")).collect();
    out.push(("plan: a host with a dot at its end".into(), plan_case(&entries, &[code("AWS", "x")])));
    // A quote and a backslash stay escapes when the escapes of a file that does
    // not parse as it stands are written out.
    for c in ["\\u0022", "\\u005c"] {
        let text = format!("{{\"services\":[{{\"secret\":\"GEZD\\u004\\u0031\",\"name\":\"a{c}b\",\"otp\":{{}}}}]}}");
        out.push((format!("an escape cut short, and {c} in a name"), Case::Export(text.into_bytes())));
    }
    // A name of letters past ASCII, eight bytes at a time, beside the secret.
    out.push(("a counter's code whose name of wide letters holds its secret".into(),
        Case::Export("otpauth://hotp/ÁÉÍÓÁÉÍÓ gezdgnbvgy3tqojq:bob?secret=GEZDGNBVGY3TQOJQ".as_bytes().to_vec())));
    out.extend(site_edges().into_iter().map(|(name, e, c)| (name, plan_case(&e, &c))));
    out
}

/// A login's site and an issuer's, where the rules at 3f6bfc16 and at
/// 6fa515bb differ, and where the two rules at 3f6bfc16 do.
pub fn site_edges() -> Vec<(String, Vec<Entry>, Vec<Totp>)> {
    let mut out = Vec::new();
    for (host, issuer) in [
        // Every dot is dropped from a stored host, and one from an issuer.
        ("bank.com..", "bank.com"),
        ("bank.com..", "Bank"),
        ("login.bank.com...", "Login"),
        ("bank.com", "bank.com."),
        ("bank.com", "bank.com.."),
        ("bank.com. .", "bank.com"),
        ("bank.com..", "bank.com.."),
        // Each customer's name is a site.
        ("acme.okta.com", "acme.okta.com"),
        ("acme.okta.com", "beta.okta.com"),
        ("acme.okta.com", "okta.com"),
        ("acme.okta.com", "Okta"),
        ("acme.okta.com", "Acme"),
        ("a.acme.okta.com", "acme.okta.com"),
        ("www.okta.com", "okta.com"),
        // Addresses as browsers read them.
        ("10.0.0.01", "10.0.0.1"),
        ("127.1", "127.0.0.1"),
        ("127.0.0.1", "0x7f.0.0.1"),
        ("nas.01", "nas.1"),
        ("nas.01", "Nas"),
        ("256.1.1.1", "256.1.1.1"),
        ("163", "163"),
    ] {
        let login = |id: &str, username: &str| Entry { id: id.into(), host: host.into(), username: username.into(), ..Entry::default() };
        let code = |account: &str| Totp::from_secret("GEZDGNBVGY3TQOJQ", issuer, account).unwrap();
        out.push((format!("plan: a login of {host:?}, a code of {issuer:?}"), vec![login("1", "jo")], vec![code("jo"), code("")]));
    }
    out
}

/// Files made to cost memory or time: `at` bytes of each, or about.
pub fn hostile(at: usize) -> Vec<(&'static str, Case)> {
    let fill = |head: &str, piece: &str, tail: &str| {
        let n = at.saturating_sub(head.len() + tail.len()) / piece.len();
        Case::Export(format!("{head}{}{tail}", piece.repeat(n)).into_bytes())
    };
    let aegis = "{\"header\":{},\"db\":{\"entries\":[";
    let of_payload = |piece: &[u8]| {
        let p = piece.repeat(at / 4 * 3 / piece.len());
        let b = base64(&mut Rng::new(7), &p).replace(['+', '-'], "A").replace(['/', '_'], "B");
        Case::Migration(format!("otpauth-migration://offline?data={b}").into_bytes())
    };
    vec![
        ("migration: empty codes", of_payload(b"\x0a\x00")),
        ("migration: unknown fields", of_payload(b"\x48\x01")),
        ("Aegis: empty objects", fill(aegis, "{},", "0]}}")),
        ("Aegis: objects with a key", fill(aegis, "{\"\":0},", "0]}}")),
        ("Aegis: one long secret", fill(&format!("{aegis}{{\"info\":{{\"secret\":\""), "A", "\"}}]}}")),
        ("Aegis: one long secret, escaped", fill(&format!("{aegis}{{\"info\":{{\"secret\":\""), "\\u0041", "\"}}]}}")),
        ("Aegis: one long number", fill(&format!("{aegis}{{\"info\":{{\"digits\":"), "9", "e-9}}]}}")),
        ("Aegis: nesting", fill(aegis, "[", "")),
        ("2FAS: a key again and again", fill("{\"services\":[{\"otp\":{", "\"digits\":6,", "\"x\":0}}]}")),
        ("2FAS: one long name", fill("{\"services\":[{\"name\":\"", "secret=", "\",\"secret\":\"GEZDGNBV\",\"otp\":{\"digits\":9}}]}")),
        ("links: empty ones", fill("", "otpauth://\n", "")),
        ("links: empty transfer codes", fill("", "otpauth-migration://offline?data=GAI\n", "")),
        ("links: one, all parameters", fill("otpauth://totp/a?", "period&", "")),
        ("links: one, all escapes", fill("otpauth://totp/a?secret=", "%41", "")),
        ("links: 5,000 long secrets, all but the same", {
            let line = |i: usize| format!("otpauth://totp/{i}?secret={}\n", "A".repeat(1024));
            Case::Export((0..(at / 1060).min(5000)).map(line).collect::<String>().into_bytes())
        }),
        ("links: one long secret, again and again", fill("", &format!("otpauth://totp/a?secret={}\n", "A".repeat(1024)), "")),
        ("plan: 5,000 long codes, 5,000 logins with as many", {
            let code = |i: usize, name: &str| {
                let tail: String = (0..4).map(|k| (b'A' + (i >> (4 * k) & 15) as u8) as char).collect();
                Totp::from_secret(&format!("{}{tail}AAAA", "A".repeat(1016)), "shop.com", name).unwrap()
            };
            let entries: Vec<Entry> = (0..5000)
                .map(|i| Entry {
                    id: i.to_string(),
                    host: "shop.com".into(),
                    username: i.to_string(),
                    totp: Some(code(i, "")),
                    ..Entry::default()
                })
                .collect();
            let codes: Vec<Totp> = (0..5000).map(|i| code(i + 2500, "x")).collect();
            plan_case(&entries, &codes)
        }),
        ("lines: blank", fill("x", "\n", "")),
        ("lines: white space", fill("x", "\u{3000}", "x")),
    ]
}

/// A big export of each format, and a big plan: the baseline's inputs.
pub fn large() -> Vec<(&'static str, Case)> {
    let mut r = Rng::new(2026);
    let key = |r: &mut Rng| -> String { (0..32).map(|_| *r.pick(B32) as char).collect() };
    let mut two = String::from("{\"services\":[");
    let mut aeg = String::from("{\"version\":1,\"header\":{\"slots\":null,\"params\":null},\"db\":{\"version\":3,\"entries\":[");
    let mut txt = String::new();
    let mut pay = Vec::new();
    let mut codes = Vec::new();
    for i in 0..1000 {
        let sep = if i > 0 { "," } else { "" };
        let k = key(&mut r);
        two.push_str(&format!("{sep}\n    {{ \"name\": \"Site {i}\", \"secret\": \"{k}\", \"updatedAt\": 1700000000000, \"otp\": {{ \"label\": \"Site {i}:user{i}@example.com\", \"account\": \"user{i}@example.com\", \"issuer\": \"Site {i}\", \"digits\": 6, \"period\": 30, \"algorithm\": \"SHA1\", \"tokenType\": \"TOTP\", \"source\": \"Link\" }}, \"order\": {{ \"position\": {i} }} }}"));
        aeg.push_str(&format!("{sep}\n      {{ \"type\": \"totp\", \"uuid\": \"3ae6f1ad-2e65-4ed2-a953-1ec0dff2386d\", \"name\": \"user{i}@example.com\", \"issuer\": \"Site {i}\", \"note\": \"\", \"favorite\": false, \"icon\": null, \"info\": {{ \"secret\": \"{k}\", \"algo\": \"SHA1\", \"digits\": 6, \"period\": 30 }}, \"groups\": [] }}"));
        txt.push_str(&format!("otpauth://totp/Site%20{i}:user{i}%40example.com?secret={k}&issuer=Site%20{i}&digits=6&period=30&algorithm=SHA1\n"));
        let mut m = Vec::new();
        for (n, b) in [(1u64, r.bytes(20)), (2, format!("Site {i}:user{i}@example.com").into_bytes()), (3, format!("Site {i}").into_bytes())] {
            varint(&mut m, (n << 3) | 2);
            varint(&mut m, b.len() as u64);
            m.extend(b);
        }
        m.extend([0x20, 1, 0x28, 1, 0x30, 2]);
        pay.push(0x0a);
        varint(&mut pay, m.len() as u64);
        pay.extend(m);
        if i % 5 == 0 {
            codes.push(Totp::from_secret(&k, &format!("site{i}.com"), &format!("user{i}@example.com")).unwrap());
        }
    }
    two.push_str("\n  ],\n  \"schemaVersion\": 4\n}\n");
    aeg.push_str("\n    ]\n  }\n}\n");
    let link = format!("otpauth-migration://offline?data={}", percent(&mut Rng::new(1), &base64(&mut Rng::new(3), &pay)));
    let entries: Vec<Entry> = (0..1000)
        .map(|i| Entry {
            id: format!("id-{i}"),
            host: format!("www.site{i}.com"),
            username: format!("user{i}@example.com"),
            password: r.ascii(16),
            quick: true,
            updated_at: 1_700_000_000 + i,
            totp: (i % 10 == 3).then(|| Totp::from_secret(&key(&mut r), "", "").unwrap()),
            ..Entry::default()
        })
        .collect();
    vec![
        ("migration: 1,000 codes in one link", Case::Migration(link.into_bytes())),
        ("export: Aegis, 1,000 codes", Case::Export(aeg.into_bytes())),
        ("export: 2FAS, 1,000 codes", Case::Export(two.into_bytes())),
        ("export: 1,000 otpauth lines", Case::Export(txt.into_bytes())),
        ("plan: 200 codes, 1,000 logins", plan_case(&entries, &codes)),
    ]
}

/// One of each, as small as they come: for the benchmark.
pub fn small() -> Vec<(&'static str, Case)> {
    let mut r = Rng::new(7);
    let secret = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
    let mut m = Vec::new();
    for (n, b) in [(1u64, r.bytes(20)), (2, b"Bank:me@example.com".to_vec()), (3, b"Bank".to_vec())] {
        varint(&mut m, (n << 3) | 2);
        varint(&mut m, b.len() as u64);
        m.extend(b);
    }
    m.extend([0x20, 1, 0x28, 1, 0x30, 2]);
    let mut pay = vec![0x0a];
    varint(&mut pay, m.len() as u64);
    pay.extend(m);
    let link = format!("otpauth-migration://offline?data={}", percent(&mut Rng::new(1), &base64(&mut Rng::new(3), &pay)));
    let two = format!(r#"{{"services":[{{"name":"Bank","secret":"{secret}","otp":{{"account":"me","issuer":"Bank","digits":6,"period":30,"algorithm":"SHA1","tokenType":"TOTP"}}}}],"schemaVersion":4}}"#);
    let line = format!("otpauth://totp/Bank:me%40example.com?secret={secret}&issuer=Bank&digits=6&period=30&algorithm=SHA1\n");
    let entry = |i: u64, host: &str| Entry { id: format!("id-{i}"), host: host.into(), username: "me@example.com".into(), ..Entry::default() };
    let entries = [entry(1, "www.bank.com"), entry(2, "github.com"), entry(3, "mail.example.co.uk")];
    let codes = [Totp::from_secret(secret, "Bank", "me@example.com").unwrap()];
    vec![
        ("migration: one code", Case::Migration(link.into_bytes())),
        ("export: 2FAS, one code", Case::Export(two.into_bytes())),
        ("export: one otpauth line", Case::Export(line.into_bytes())),
        ("plan: one code, 3 logins", plan_case(&entries, &codes)),
    ]
}
