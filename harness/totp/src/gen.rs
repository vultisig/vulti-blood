//! Inputs for the totp seam: every edge the Rust branches on
//! ([`edges`]) and random cases ([`random`]), all synthetic secrets.

use crate::{Ops, RustRef};
use vb_kit::Rng;

/// One call of the seam.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Case {
    CodeAt(Vec<u8>, u64),
    ParseOtpauth(Vec<u8>),
    FromSecret(Vec<u8>, Vec<u8>, Vec<u8>),
    FixedValue(Vec<u8>),
    OwnerMarker,
    IsOwnerMarker(Vec<u8>),
    PieceFor(Vec<u8>, u64, Vec<u8>),
    Join(Vec<u8>, Vec<u8>),
}

impl Case {
    pub fn op(&self) -> &'static str {
        match self {
            Case::CodeAt(..) => "code_at",
            Case::ParseOtpauth(..) => "parse_otpauth",
            Case::FromSecret(..) => "from_secret",
            Case::FixedValue(..) => "fixed_value",
            Case::OwnerMarker => "owner_marker",
            Case::IsOwnerMarker(..) => "is_owner_marker",
            Case::PieceFor(..) => "piece_for",
            Case::Join(..) => "join",
        }
    }

    pub fn run(&self, o: &dyn Ops) -> Option<Vec<u8>> {
        match self {
            Case::CodeAt(t, at) => o.code_at(t, *at),
            Case::ParseOtpauth(u) => o.parse_otpauth(u),
            Case::FromSecret(s, i, a) => o.from_secret(s, i, a),
            Case::FixedValue(v) => o.fixed_value(v),
            Case::OwnerMarker => o.owner_marker(),
            Case::IsOwnerMarker(t) => o.is_owner_marker(t),
            Case::PieceFor(t, x, k) => o.piece_for(t, *x, k),
            Case::Join(a, b) => o.join(a, b),
        }
    }

    /// The vectors file's form: byte inputs in order, then the number.
    fn parts(&self) -> (Vec<&[u8]>, u64) {
        match self {
            Case::CodeAt(t, n) => (vec![t], *n),
            Case::ParseOtpauth(a) | Case::FixedValue(a) | Case::IsOwnerMarker(a) => (vec![a], 0),
            Case::FromSecret(a, b, c) => (vec![a, b, c], 0),
            Case::OwnerMarker => (vec![], 0),
            Case::PieceFor(a, n, b) => (vec![a, b], *n),
            Case::Join(a, b) => (vec![a, b], 0),
        }
    }

    /// One line of vectors/totp.txt: op, number, inputs, answer; tabs
    /// between, bytes in hex (`-` for none, `none` for VB_NONE).
    pub fn line(&self, out: Option<&[u8]>) -> String {
        let (bytes, n) = self.parts();
        let mut s = format!("{}\t{n}", self.op());
        for b in bytes {
            s.push('\t');
            s.push_str(&hex(b));
        }
        s.push('\t');
        s.push_str(&out.map_or("none".into(), hex));
        s
    }

    /// The case and the answer of a line.
    pub fn from_line(line: &str) -> Option<(Case, Option<Vec<u8>>)> {
        let f: Vec<&str> = line.split('\t').collect();
        let (n, last) = (f.get(1)?.parse().ok()?, *f.last()?);
        let b = |i: usize| unhex(f.get(i + 2)?);
        let case = match (f[0], f.len()) {
            ("code_at", 4) => Case::CodeAt(b(0)?, n),
            ("parse_otpauth", 4) => Case::ParseOtpauth(b(0)?),
            ("from_secret", 6) => Case::FromSecret(b(0)?, b(1)?, b(2)?),
            ("fixed_value", 4) => Case::FixedValue(b(0)?),
            ("owner_marker", 3) => Case::OwnerMarker,
            ("is_owner_marker", 4) => Case::IsOwnerMarker(b(0)?),
            ("piece_for", 5) => Case::PieceFor(b(0)?, n, b(1)?),
            ("join", 5) => Case::Join(b(0)?, b(1)?),
            _ => return None,
        };
        let out = if last == "none" { None } else { Some(unhex(last)?) };
        Some((case, out))
    }
}

fn hex(b: &[u8]) -> String {
    if b.is_empty() {
        return "-".into();
    }
    b.iter().map(|x| format!("{x:02x}")).collect()
}

fn unhex(s: &str) -> Option<Vec<u8>> {
    if s == "-" {
        return Some(vec![]);
    }
    (0..s.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(s.get(i..i + 2)?, 16).ok())
        .collect()
}

const B32: &[u8; 32] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
const RFC: &str = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
const ALGS: [&str; 3] = ["Sha1", "Sha256", "Sha512"];

fn quote(s: &str) -> String {
    serde_json::to_string(s).unwrap()
}

/// A stored code. The numbers are text so that any can be written.
fn stored(secret: &str, digits: &str, period: &str, alg: &str, more: &str) -> Vec<u8> {
    format!(
        r#"{{"secret":{},"issuer":"Shop","account":"bob","digits":{digits},"period":{period},"algorithm":"{alg}"{more}}}"#,
        quote(secret)
    )
    .into_bytes()
}

/// Every edge, the same list on every call.
pub fn edges() -> Vec<Case> {
    let mut v = vec![Case::OwnerMarker];
    let plain = stored(RFC, "6", "30", "Sha1", "");

    // Every algorithm, digits (clamped to 6..8) and period at its steps.
    let times = |p: u64| {
        let p = if p == 0 { 30 } else { p };
        let top = u64::MAX - u64::MAX % p;
        [0, 1, p - 1, p, p + 1, 59, 1111111109, 20000000000, top - 1, top, u64::MAX]
    };
    for alg in ALGS {
        for digits in [0, 5, 6, 7, 8, 9, 10, 255] {
            for at in [59, 1111111109, u64::MAX] {
                v.push(Case::CodeAt(stored(RFC, &digits.to_string(), "30", alg, ""), at));
            }
        }
        for period in [0u64, 1, 2, 15, 30, 60, 86400, 2147483648, 4294967295] {
            for at in times(period) {
                v.push(Case::CodeAt(stored(RFC, "8", &period.to_string(), alg, ""), at));
            }
        }
        // Keys around the hashes' blocks (64 and 128 bytes).
        for bytes in [1usize, 19, 20, 32, 63, 64, 65, 127, 128, 129, 300] {
            let s: String = (0..(bytes * 8).div_ceil(5))
                .map(|i| B32[(i * 7 + bytes) % 32] as char)
                .collect();
            v.push(Case::CodeAt(stored(&s, "8", "30", alg, ""), 1234567890));
        }
    }

    // Secrets: every length, padding, case, white space, bad letters.
    let mut secrets: Vec<String> = (0..=17).map(|n| RFC[..n].to_string()).collect();
    secrets.extend(
        [
            "gezd gnbv gy3t qojq", "GEZDGNBVGY3TQ===", "=", "========", "=GE=ZD=", " ", "\t\n",
            "MZXW6YTBOI======", "ge\u{a0}zd\u{3000}", "GEZD\u{200b}GNBV", "GEZD0", "GEZD1", "GEZD8",
            "GEZD9", "GEZD-GNBV", "GEZD@", "GEZD[", "GEZD`", "GEZD{", "GEZD\0", "É", "ГEZD", "ſecret",
            "77777777", "77", "7", "7777777", "\u{2028}MY\u{85}", "MY\u{1f}", "MY\u{1c}",
        ]
        .map(String::from),
    );
    for s in &secrets {
        v.push(Case::CodeAt(stored(s, "6", "30", "Sha1", ""), 59));
        v.push(Case::CodeAt(stored(s, "6", "30", "Sha1", r#","fixed":true"#), 59));
        v.push(Case::FromSecret(s.clone().into(), " \u{a0}Shop\u{2003}".into(), "\tbob ".into()));
        let q = s.replace('%', "%25").replace('&', "%26");
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret={q}").into()));
        v.push(Case::PieceFor(stored(s, "6", "30", "Sha1", ""), 3, vec![7; 32]));
        v.push(Case::FixedValue(s.clone().into()));
    }
    v.push(Case::FromSecret(vec![0xff], vec![], vec![]));
    v.push(Case::FromSecret(RFC.into(), vec![0xc3], vec![]));
    v.push(Case::FromSecret(RFC.into(), vec![], vec![0xed, 0xa0, 0x80]));
    v.push(Case::FromSecret(RFC.into(), "\"\\/\u{8}\u{c}\n\r\t\u{1}\u{7f}\u{2028}😀x".into(), "é".into()));

    // Fixed values: given back as they were; bytes that are not UTF-8.
    for s in ["123", "  123 ", "0", "é", "日本語", "a b"] {
        v.push(Case::FixedValue(s.into()));
        let t = RustRef.fixed_value(s.as_bytes()).unwrap();
        v.push(Case::CodeAt(t.clone(), 5));
        v.push(Case::PieceFor(t, 9, vec![1; 32]));
    }
    v.push(Case::FixedValue(vec![0x31, 0xff]));
    v.push(Case::CodeAt(stored("777Q", "6", "30", "Sha1", r#","fixed":true"#), 0));

    // Pieces, owner markers.
    let marker = RustRef.owner_marker().unwrap();
    for t in [plain.clone(), marker.clone(), stored("", "6", "30", "Sha1", r#","piece":1"#), stored(RFC, "6", "30", "Sha1", r#","piece":1"#), stored("!", "6", "30", "Sha1", r#","piece":255"#)] {
        v.push(Case::IsOwnerMarker(t.clone()));
        v.push(Case::CodeAt(t.clone(), 59));
        v.push(Case::PieceFor(t.clone(), 2, vec![7; 32]));
        v.push(Case::Join(t.clone(), t));
    }
    for x in [0, 1, 2, 127, 128, 254, 255, 256, 257, u64::MAX] {
        v.push(Case::PieceFor(plain.clone(), x, vec![7; 32]));
    }
    for n in [0, 31, 33, 64] {
        v.push(Case::PieceFor(plain.clone(), 1, vec![7; n]));
    }
    // More secret than one and than several HMAC blocks give coefficients.
    let long: String = "JBSWY3DP".repeat(60);
    v.push(Case::PieceFor(stored(&long, "6", "30", "Sha1", ""), 200, (0..32).collect()));
    let piece = |s: &str, d: &str, p: &str, a: &str, x: u64| {
        RustRef.piece_for(&stored(s, d, p, a, ""), x, &[7; 32]).unwrap()
    };
    let one = piece(RFC, "6", "30", "Sha1", 1);
    for other in [
        piece(RFC, "6", "30", "Sha1", 1), piece(RFC, "6", "30", "Sha1", 2),
        piece(RFC, "6", "30", "Sha1", 255), piece(RFC, "7", "30", "Sha1", 2),
        piece(RFC, "6", "31", "Sha1", 2), piece(RFC, "6", "30", "Sha256", 2),
        piece("MZXW6YTB", "6", "30", "Sha1", 2), plain.clone(), marker,
        stored("!", "6", "30", "Sha1", r#","piece":2"#),
    ] {
        v.push(Case::Join(one.clone(), other.clone()));
        v.push(Case::Join(other, one.clone()));
    }

    // URIs.
    for u in [
        "", "otpauth", "otpauth://totp/", "otpauth://totp", "otpauth://TOTP/a?secret=MY",
        "otpauth://Totp/a?secret=MY", "OTPAUTH://totp/a?secret=MY", "otpauth://hotp/a?secret=MY",
        " otpauth://totp/a?secret=MY", "otpauth://totp/?secret=MY", "otpauth://totp/a?", "otpauth://totp/a",
        "otpauth://totp/a?secret", "otpauth://totp/a?secret=", "otpauth://totp/a?secret=MY",
        "otpauth://totp/A%3Ab:c?secret=MY", "otpauth://totp/A:b:c?secret=MY", "otpauth://totp/:?secret=MY",
        "otpauth://totp/%20A%20:%C2%A0b%C2%A0?secret=MY", "otpauth://totp/a?b?secret=MY",
        "otpauth://totp/a?secret=MY?x", "otpauth://totp/a?secret=MY=&x", "otpauth://totp/a?secret=M%59",
        "otpauth://totp/a?secret=MY%3D%3D", "otpauth://totp/a?SECRET=MY&Issuer=B&dIGITS=8&PERIOD=9&Algorithm=sha512",
        "otpauth://totp/a?s%65cret=MY", "otpauth://totp/a?secret=MY&secret=", "otpauth://totp/a?secret=!&secret=MY",
        "otpauth://totp/a?&&secret=MY&&", "otpauth://totp/a?=x&secret=MY", "otpauth://totp/B:a?secret=MY&issuer=",
        "otpauth://totp/B:a?secret=MY&issuer=%20", "otpauth://totp/B:a?secret=MY&issuer=C&issuer=D",
        "otpauth://totp/a?secret=MY&issuer=a+b", "otpauth://totp/%?secret=MY", "otpauth://totp/%4?secret=MY",
        "otpauth://totp/%41?secret=MY", "otpauth://totp/x%41?secret=MY", "otpauth://totp/%zz%4g%g4?secret=MY",
        "otpauth://totp/%2541?secret=MY", "otpauth://totp/%00?secret=MY", "otpauth://totp/%ff%fe?secret=MY",
        "otpauth://totp/%F0%9F%98%80?secret=MY", "otpauth://totp/%F0%9F%98?secret=MY",
        "otpauth://totp/%E2%82x%ED%A0%80%C0%80%F5?secret=MY", "otpauth://totp/é%c3%A9?secret=MY",
        "otpauth://totp/%é1?secret=MY", "otpauth://totp/a?secret=MY&é=1", "otpauth://totp/a?secret=MY#frag",
    ] {
        v.push(Case::ParseOtpauth(u.into()));
    }
    for d in ["5", "6", "7", "8", "9", "10", "0", "255", "256", "-1", "-0", "+7", "+", "", "007", "%37", " 7", "7.0", "٧", "99999999999999999999999"] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&digits={d}").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&digits=8&digits={d}").into()));
    }
    for p in ["0", "1", "60", "4294967295", "4294967296", "18446744073709551616", "+60", "00060", "", "x", "-30", "6 0"] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&period={p}").into()));
    }
    // Lengths base32 does not have, bits left over, dashes and look-alikes:
    // typed and in a link.
    for n in 0..=34 {
        for c in ["7", "G", "a"] {
            v.push(Case::FromSecret(c.repeat(n).into(), "".into(), "".into()));
            v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret={}", c.repeat(n)).into()));
        }
    }
    for s in ["M10W", "0", "10", "m1-0w", "M8", "M9ZQ", "GE-ZD", "-", "--MY--", "GE\u{2013}ZD", "GE_ZD", "G=E-Z D"] {
        v.push(Case::FromSecret(s.into(), "".into(), "".into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret={s}").into()));
        v.push(Case::CodeAt(format!(r#"{{"secret":"{s}","issuer":"","account":"","digits":6,"period":30}}"#).into(), 59));
    }
    // Names, as the CSV export writes them and as others do.
    for l in ["a%20b:c?issuer=a%3Ab", "a%3Ab:c?issuer=a%3Ab", ":%3Ac?x", "%20:c?issuer=%20", "a:%20c%20?issuer=%20a%20", "%20%20c?x", "a%3A%20c?x", "a::c?issuer=", "%C2%A0a:%E3%80%80c?issuer=%C2%A0a"] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/{l}&secret=MY").into()));
    }
    // Given twice.
    for m in ["secret=MY", "secret=", "Secret=MZXQ", "period=30&period=60", "digits=6&digits=6", "digits=9&digits=6",
              "algorithm=SHA1&algorithm=", "issuer=a&issuer=b", "x=1&x=2", "period=&period="] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&{m}").into()));
    }
    for start in ["OTPAUTH://TOTP/", "OTPAUTH://totp/", "oTpAuTh://ToTp/", "OTPAUTH://HOTP/", "otpauth:/totp/", "otpauth://totpé", "otpauth://tot\u{212a}/"] {
        v.push(Case::ParseOtpauth(format!("{start}B:a?SECRET=MY").into()));
    }
    // More than one thing wrong: which error comes first.
    for m in ["algorithm=MD5", "digits=9", "digits=x", "period=0"] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?{m}").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MZ&{m}").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&secret=MY&{m}").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?{m}&secret=MY&secret=MY").into()));
    }
    // Another app's letters (Steam's), and a parameter that says nothing.
    for e in ["encoder=steam", "ENCODER=x", "encoder=", "encoder", "encoder=%20%C2%A0", "encoder=%00", "encoder=&encoder=steam", "encoders=steam", "encode%72=steam"] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&{e}").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?{e}").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?{e}&secret=MY&secret=MY").into()));
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&secret=MY&{e}").into()));
    }
    for a in ["SHA-1", "sha-512", "--SHA-2-5-6", "-", "SHA224", "HMACSHA1", "SHA1", "sha256", "Sha512", "SHA-256", "MD5", "", "SHA256 ", "ſHA256", "%53HA256"] {
        v.push(Case::ParseOtpauth(format!("otpauth://totp/a?secret=MY&algorithm={a}").into()));
    }
    v.push(Case::ParseOtpauth(b"otpauth://totp/\xff?secret=MY".to_vec()));

    // The stored form: every shape serde takes or refuses.
    let ok = r#"{"secret":"MY","issuer":"i","account":"a","digits":6,"period":30}"#;
    let mut forms: Vec<String> = [
        "", " ", "null", "7", "\"MY\"", "{}", "[]", ok, "{\"secret\":\"MY\"}",
        r#"["MY","i","a",6,30]"#, r#"["MY","i","a",6]"#, r#"["MY","i","a",6,30,"Sha256",3,true,true]"#,
        r#"["MY","i","a",6,30,{"Sha256":null}]"#, r#"["MY","i","a",6,30,"Sha1",0,false,false,0]"#,
        r#"["MY","i","a",6,30,]"#, r#"["i",6,"a",6,30]"#, r#"[["MY","i","a",6,30]]"#,
    ]
    .map(String::from)
    .into();
    for (from, to) in [
        ("6", "256"), ("6", "-1"), ("6", "-0"), ("6", "6.0"), ("6", "6e0"), ("6", "06"), ("6", "null"), ("6", "\"6\""), ("6", "true"),
        ("30", "0"), ("30", "4294967295"), ("30", "4294967296"), ("30", "99999999999999999999"), ("30", "1e400"), ("30", "[30]"),
        ("\"i\"", "null"), ("\"i\"", "7"), ("\"i\"", r#""\u0041\n\"\\\/""#), ("\"i\"", r#""\ud83d\ude00""#),
        ("\"i\"", r#""\ud83d""#), ("\"i\"", r#""\ude00x""#), ("\"i\"", "\"\n\""), ("\"i\"", r#""\x""#), ("\"i\"", "\"i"), ("\"i\"", "\"é\""),
        ("\"secret\"", r#""\u0073ecret""#), ("\"secret\"", "\"Secret\""), ("30}", "30,}"), ("30}", "30"), ("30}", "30}x"), ("30}", "30} \n\t\r"),
        ("30}", r#"30,"period":30}"#), ("30}", r#"30,"algorithm":"Sha1","algorithm":"Sha1"}"#), ("30}", r#"30,"algorithm":"SHA1"}"#),
        ("30}", r#"30,"algorithm":null}"#), ("30}", r#"30,"algorithm":1}"#), ("30}", r#"30,"algorithm":{"Sha512":null}}"#),
        ("30}", r#"30,"algorithm":{"Sha512":0}}"#), ("30}", r#"30,"algorithm":{"Sha512":null,"Sha1":null}}"#), ("30}", r#"30,"algorithm":{}}"#),
        ("30}", r#"30,"algorithm":["Sha512"]}"#), ("30}", r#"30,"piece":0,"alone":false,"fixed":false}"#),
        ("30}", r#"30,"piece":1,"alone":true,"fixed":true}"#), ("30}", r#"30,"piece":256}"#), ("30}", r#"30,"piece":null}"#),
        ("30}", r#"30,"alone":null}"#), ("30}", r#"30,"alone":1}"#), ("30}", r#"30,"fixed":"true"}"#),
        ("30}", r#"30,"x":1e999,"x":[{"secret":1}],"":null}"#), ("30}", r#"30,"x":01}"#), ("30}", r#"30,"x":tru}"#), ("30}", r#"30,"x":[1}}"#),
        ("{", " { "), (",", ",,"), (",", " "), (":", " : "), ("{", "\u{feff}{"), ("{", "{/**/"),
    ] {
        forms.push(ok.replacen(from, to, 1));
    }
    // Half a surrogate pair: skipped with an unknown member's value, refused
    // wherever serde decodes.
    for x in [r#""\ud800""#, r#""\udc00x""#, r#"[{"\ud800":"\"\\\udc00"}]"#, r#""\ud83d\ude00""#, r#""\uD83D\uD83D\uDE00""#, r#""\\ud800""#] {
        for (from, to) in [
            ("30}", format!("30,\"x\":{x}}}")),
            ("30}", format!("30 , \"x\" :\n{x} , \"y\\\"\":{x} }}")),
            ("{", format!("{{\"x\":{x},")),
            ("\"i\"", x.to_string()),
            ("30}", format!("30,\"algorithm\":{{\"Sha1\":{x}}}}}")),
            ("30}", format!("30,\"piece\":{x}}}")),
            ("30}", format!("30,\"\\ud800\":0,\"x\":{x}}}")),
            ("30}", format!("30,\"x\":{x}")),
        ] {
            forms.push(ok.replacen(from, &to, 1));
        }
    }
    forms.push(r#"["MY","\ud800","a",6,30]"#.into());
    // Deep in an unknown member: serde_json counts no depth there.
    for depth in [120, 126, 127, 128, 129, 1000] {
        let x = format!("30,\"x\":{}{}}}", "[".repeat(depth), "]".repeat(depth));
        forms.push(ok.replacen("30}", &x, 1));
    }
    for f in &forms {
        v.push(Case::CodeAt(f.clone().into(), 59));
        v.push(Case::IsOwnerMarker(f.clone().into()));
        // piece_for writes what it read, so the reader's every field shows.
        v.push(Case::PieceFor(f.clone().into(), 1, vec![0; 32]));
    }
    v.push(Case::IsOwnerMarker(ok.replacen('i', "\u{1}", 1).into()));
    v.push(Case::IsOwnerMarker([ok.as_bytes(), &[0xff]].concat()));
    let bad = ok.as_bytes().iter().map(|&b| if b == b'a' { 0xe9 } else { b }).collect();
    v.push(Case::IsOwnerMarker(bad));
    v
}

fn space(r: &mut Rng) -> char {
    *r.pick(&[' ', ' ', '\t', '\n', '\u{a0}', '\u{3000}', '\u{2009}', '\u{85}'])
}

/// A base32 secret as people paste it, right more often than not.
fn secret(r: &mut Rng) -> String {
    let n = match r.below(8) {
        0 => r.below(4),
        1 => r.below(300),
        2 => 32,
        _ => r.range(8, 60),
    };
    let lower = r.chance(1, 4);
    let spaced = r.chance(1, 4);
    let mut letters: Vec<u8> = (0..n).map(|_| *r.pick(B32)).collect();
    // Mostly a whole key, as strict entry wants it: a length base32 has, and
    // no bits left over in the last letter.
    if r.chance(5, 6) {
        while matches!(letters.len() % 8, 1 | 3 | 6) {
            letters.pop();
        }
        let left = letters.len() * 5 % 8;
        if left > 0 {
            let last = letters.last_mut().expect("bits left over are in a letter");
            let value = B32.iter().position(|b| b == last).expect("a letter of base32");
            *last = B32[value >> left << left];
        }
    }
    let mut s = String::new();
    for c in letters {
        let c = c as char;
        s.push(if lower && r.chance(7, 8) { c.to_ascii_lowercase() } else { c });
        if spaced && r.chance(1, 4) {
            s.push(space(r));
        }
    }
    if r.chance(1, 5) {
        s.push_str(&"=".repeat(r.below(7) as usize));
    }
    if r.chance(1, 10) {
        let at = r.below(s.chars().count() as u64 + 1) as usize;
        let bad = *r.pick(&['0', '1', '8', '9', '-', '%', '&', 'é', '[', '=', '\0']);
        s = s.chars().take(at).chain([bad]).chain(s.chars().skip(at)).collect();
    }
    s
}

fn time(r: &mut Rng, period: u64) -> u64 {
    let p = period.max(1);
    match r.below(6) {
        0 => r.next_u64(),
        1 => u64::MAX - r.below(100),
        2 => r.below(100),
        3 => (r.below(u32::MAX as u64) * p).wrapping_sub(1),
        4 => r.below(u32::MAX as u64) * p,
        _ => 1_700_000_000 + r.below(100_000_000),
    }
}

fn period(r: &mut Rng) -> u64 {
    match r.below(6) {
        0 => 0,
        1 => r.below(1 << 32),
        2 => u32::MAX as u64 - r.below(3),
        3 => r.below(200),
        _ => 30,
    }
}

fn digits(r: &mut Rng) -> u64 {
    if r.chance(1, 8) { r.below(256) } else { r.range(6, 11) }
}

/// A stored code: its bytes and its period.
fn totp(r: &mut Rng) -> (Vec<u8>, u64) {
    let p = period(r);
    let name = |r: &mut Rng| {
        let n = r.below(24) as usize;
        quote(&r.text(n))
    };
    let mut f = vec![
        format!("\"secret\":{}", quote(&secret(r))),
        format!("\"issuer\":{}", name(r)),
        format!("\"account\":{}", name(r)),
        format!("\"digits\":{}", digits(r)),
        format!("\"period\":{p}"),
    ];
    if r.chance(7, 8) {
        f.push(format!("\"algorithm\":\"{}\"", r.pick(&ALGS)));
    }
    if r.chance(1, 6) {
        f.push(format!("\"piece\":{}", r.below(256)));
    }
    if r.chance(1, 6) {
        f.push(format!("\"alone\":{}", r.chance(1, 2)));
    }
    if r.chance(1, 6) {
        f.push(format!("\"fixed\":{}", r.chance(1, 2)));
    }
    if r.chance(1, 8) {
        f.push(format!("\"later\":{}", r.pick(&["1.5e3", "[{\"secret\":[]}]", "\"x\\n\"", "null", "\"\\ud800\"", "{\"\\udfff\":\"\\\\\"}"])));
    }
    if r.chance(1, 4) {
        for i in (1..f.len()).rev() {
            f.swap(i, r.below(i as u64 + 1) as usize);
        }
    }
    let sep = if r.chance(1, 8) { " ,\n " } else { "," };
    let mut b = format!("{{{}}}", f.join(sep)).into_bytes();
    if r.chance(1, 10) {
        r.damage(&mut b);
    }
    (b, p)
}

/// `s` percent-encoded: what must be, and some that need not.
fn percent(r: &mut Rng, s: &[u8]) -> Vec<u8> {
    let mut out = Vec::new();
    for &b in s {
        if (!b.is_ascii_alphanumeric() && r.chance(4, 5)) || r.chance(1, 10) {
            let e = if r.chance(1, 2) { format!("%{b:02X}") } else { format!("%{b:02x}") };
            out.extend_from_slice(e.as_bytes());
        } else {
            out.push(b);
        }
    }
    out
}

fn mixed(r: &mut Rng, s: &str) -> String {
    if r.chance(3, 4) {
        return s.into();
    }
    s.chars().map(|c| if r.chance(1, 2) { c.to_ascii_uppercase() } else { c }).collect()
}

fn uri(r: &mut Rng) -> Vec<u8> {
    let mut out = match r.below(20) {
        0 => b"otpauth://hotp/".to_vec(),
        1 => b"otpauth://Totp/".to_vec(),
        2 | 3 => b"otpauth://TOTP/".to_vec(),
        _ => b"otpauth://totp/".to_vec(),
    };
    let n = r.below(20) as usize;
    let mut label = r.text(n).into_bytes();
    if r.chance(1, 2) {
        label.push(b':');
        let n = r.below(20) as usize;
        label.extend(r.text(n).into_bytes());
    }
    if r.chance(1, 8) {
        label.extend(r.bytes(3)); // encoded below, mostly: not UTF-8 once decoded
    }
    out.extend(percent(r, &label));
    out.push(b'?');
    let mut params: Vec<(String, Vec<u8>)> = Vec::new();
    if r.chance(19, 20) {
        params.push((mixed(r, "secret"), secret(r).into_bytes()));
    }
    for _ in 0..r.below(6) {
        let (k, val) = match r.below(12) {
            0 | 6 => {
                let n = r.below(12) as usize;
                ("issuer", r.text(n))
            }
            1 | 2 | 7 | 8 => ("digits", match r.below(4) {
                0 => r.pick(&["+8", "", "256", "-1", "08", "x", "8 "]).to_string(),
                1 => digits(r).to_string(),
                _ => r.range(6, 8).to_string(),
            }),
            3 | 9 => ("period", match r.below(4) {
                0 => r.pick(&["+60", "", "4294967296", "0060", "x"]).to_string(),
                _ => period(r).to_string(),
            }),
            4 | 10 => ("algorithm", r.pick(&["SHA1", "SHA256", "SHA512", "sha256", "sHa512", "SHA-256", "SHA-1", "", "SHA3"]).to_string()),
            5 => ("encoder", r.pick(&["steam", "", " ", "\u{a0}", "x"]).to_string()),
            _ => ("image", "x".into()),
        };
        // Given twice, a link is mostly refused: not too often.
        if r.chance(9, 10) && params.iter().any(|(had, _)| had.eq_ignore_ascii_case(k)) {
            continue;
        }
        params.push((mixed(r, k), val.into_bytes()));
    }
    if r.chance(1, 3) {
        for i in (1..params.len()).rev() {
            params.swap(i, r.below(i as u64 + 1) as usize);
        }
    }
    for (i, (k, val)) in params.iter().enumerate() {
        if i > 0 || r.chance(1, 20) {
            out.push(b'&');
        }
        out.extend_from_slice(k.as_bytes());
        out.push(b'=');
        out.extend(percent(r, val));
    }
    if r.chance(1, 6) {
        r.damage(&mut out);
    }
    out
}

/// One random case.
pub fn random(r: &mut Rng) -> Case {
    let key = |r: &mut Rng| if r.chance(1, 30) { r.bytes(31) } else { r.bytes(32) };
    match r.below(20) {
        0..=6 => {
            let (t, p) = totp(r);
            let at = time(r, p);
            Case::CodeAt(t, at)
        }
        7..=12 => Case::ParseOtpauth(uri(r)),
        13 => {
            let (n, m) = (r.below(30) as usize, r.below(30) as usize);
            Case::FromSecret(secret(r).into(), r.text(n).into(), r.text(m).into())
        }
        14 => {
            let n = r.below(20) as usize;
            let mut s = r.text(n);
            if r.chance(1, 3) {
                s = format!("{}{s}{}", space(r), space(r));
            }
            let mut b = s.into_bytes();
            if r.chance(1, 10) {
                r.damage(&mut b);
            }
            Case::FixedValue(b)
        }
        15 => Case::IsOwnerMarker(totp(r).0),
        16 | 17 => {
            let (t, _) = totp(r);
            Case::PieceFor(t, r.below(260), key(r))
        }
        _ => {
            // Two pieces of one code (the reference's), or anything.
            let (whole, _) = totp(r);
            let k = key(r);
            let (x1, x2) = (r.range(1, 256), r.range(1, 256));
            let pieces = (RustRef.piece_for(&whole, x1, &k), RustRef.piece_for(&whole, x2, &k));
            match pieces {
                (Some(mut a), Some(b)) => {
                    if r.chance(1, 10) {
                        r.damage(&mut a);
                    }
                    Case::Join(a, b)
                }
                _ => Case::Join(whole, totp(r).0),
            }
        }
    }
}

/// The vectors' cases: the edges, then 500 random ones.
pub fn cases() -> Vec<Case> {
    let mut v = edges();
    let mut r = Rng::new(0x7074_6F74);
    v.extend((0..500).map(|_| random(&mut r)));
    v
}
