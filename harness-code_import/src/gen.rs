//! Inputs: valid transfer codes, exports and vaults, and what damage makes
//! of them. All secrets are made up.

use crate::{reference::put_totps, Case};
use vb_kit::{Frame, Rng};
use vulti_core::quick::normalize_host;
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
    if r.chance(1, 6) {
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
    for number in 2..=5 {
        let n = self::number(r);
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
        parts.push(format!("digits={}", num_text(r)));
    }
    if r.chance(1, 2) {
        parts.push(format!("period={}", num_text(r)));
    }
    if r.chance(1, 2) {
        let a = *r.pick(&["SHA1", "sha256", "SHA512", "Sha-256", "MD5", ""]);
        parts.push(format!("{}={a}", r.pick(&["algorithm", "ALGORITHM"])));
    }
    if r.chance(1, 8) {
        parts.push((*r.pick(&["", "secret", "=x", "issuer=%", "issuer=%4", "SECRET=AAAA", "secret=%FF", "a=b=c"])).into());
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
                    out.push_str(&format!("\\u{u:04x}"));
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
            "0", "7", "9", "-1", "-0", "6.0", "60.5", "1e2", "4294967295", "4294967296", "18446744073709551615",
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
    let k = *r.pick(&["totp", "totp", "totp", "TOTP", "", "hotp", "HOTP", "steam", " totp\u{A0}", "ＴＯＴＰ"]);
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
        top.push(("servicesEncrypted", (*r.pick(&["\"c2Vh:aXY=\"", "\"\"", "\" \\u00a0\"", "null"])).into()));
    }
    if r.chance(1, 5) {
        top.push(("reference", (*r.pick(&["\"abc\"", "\"\"", "5"])).into()));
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
        digits: 6 + r.below(3) as u8,
        period: 30,
        algorithm: *r.pick(&[Algorithm::Sha1, Algorithm::Sha256, Algorithm::Sha512]),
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

/// A plan call as a real caller makes it, with the roots worked out.
pub fn plan_case(entries: &[Entry], codes: &[Totp]) -> Case {
    let mut roots = Frame::new();
    let mut put = |n: usize, it: &mut dyn Iterator<Item = &String>| {
        roots.count(n as u32);
        for h in it {
            match normalize_host(h) {
                Ok(root) => roots.u8(1).str(&root),
                Err(_) => roots.u8(0),
            };
        }
    };
    put(entries.len(), &mut entries.iter().map(|e| &e.host));
    put(codes.len(), &mut codes.iter().map(|c| &c.issuer));
    let mut c = Frame::new();
    put_totps(&mut c, codes);
    Case::Plan(serde_json::to_vec(entries).unwrap(), roots.into_vec(), c.into_vec())
}

fn plan(r: &mut Rng) -> Case {
    let entries: Vec<Entry> = (0..r.below(9) as usize).map(|i| entry(r, i)).collect();
    let codes: Vec<Totp> = (0..r.below(6)).map(|_| totp(r, true)).collect();
    plan_case(&entries, &codes)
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
    link("type 3 is time-based", &one(b"\x30\x03"));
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
    link("secret as a varint is ignored", b"\x0a\x02\x08\x01");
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

    let mut file = |name: String, s: String| out.push((name, Case::Export(s.into_bytes())));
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
