//! Made-up entries, deterministic: every kind the export tells apart, with
//! fields that are awkward in a CSV.

use serde_json::{json, Value};
use vb_kit::Rng;
use vulti_core::blob::FileRef;
use vulti_core::item::Item;
use vulti_core::passkey::Passkey;
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::{Entry, PastPassword};

/// Fields the quoting rule, a spreadsheet or a careless reader trips on.
pub const AWKWARD: &[&str] = &[
    "",
    " ",
    "  ",
    ",",
    "\"",
    "\"\"",
    "\r",
    "\n",
    "\r\n",
    "\n\r",
    "\t",
    "\0",
    "\u{1}",
    "\u{7f}",
    "\u{1b}[0m",
    " lead",
    "trail ",
    " both ",
    "\tlead tab",
    "trail tab\t",
    "mid space",
    "a,b",
    "a\"b",
    "\"quoted\"",
    "a\rb",
    "a\nb",
    "a\r\nb",
    "ends\r",
    "ends\n",
    "a\0b",
    "\0,\0",
    "=1+1",
    "=HYPERLINK(\"x\")",
    "+1",
    "-1",
    "@SUM(A1)",
    "=1,2",
    "'x",
    "\u{feff}bom",
    "\u{feff}",
    "\u{a0}nbsp\u{a0}",
    "\u{3000}wide\u{3000}",
    "\u{2028}ls",
    "\u{85}",
    "pässwörd",
    "密码",
    "🔑🔑",
    "e\u{301}",
    "\u{10ffff}",
    "\\",
    "\\\"",
    "a;b",
    "a|b",
    "Title,URL,Username,Password,Notes,OTPAuth",
    "exactly twenty-three b.",
    "exactly twenty-four by..",
];

/// Every code point `char::is_whitespace` holds for, and near misses.
const SPACES: &[char] = &[
    '\t', '\n', '\u{b}', '\u{c}', '\r', ' ', '\u{85}', '\u{a0}', '\u{1680}', '\u{2000}',
    '\u{2001}', '\u{2002}', '\u{2003}', '\u{2004}', '\u{2005}', '\u{2006}', '\u{2007}', '\u{2008}',
    '\u{2009}', '\u{200a}', '\u{2028}', '\u{2029}', '\u{202f}', '\u{205f}', '\u{3000}', '\u{200b}',
    '\u{feff}', '\u{180e}', '\u{1c}', '\u{84}',
];

/// Login pages, stored as Vulti would and as it never would.
pub const PAGES: &[&str] = &[
    "",
    " ",
    "https://accounts.example.com/signin",
    "http://example.com/login",
    "https://example.com",
    "HTTPS://Accounts.Example.COM/SignIn",
    "https://example.com./x",
    "https://example.com../x",
    "example.com",
    "example.com:8443/x",
    "example.com/a://b",
    "localhost",
    "localhost:3000",
    "http://localhost:3000/login",
    "https://example.com:443/",
    "http://example.com:443/",
    "http://example.com:80/",
    "https://example.com:0/",
    "https://example.com:/",
    "https://example.com:65535/",
    "https://example.com:65536/",
    "https://example.com:00443/",
    "https://example.com:000443/",
    "https://example.com:+80/",
    "https://[::1]/x",
    "https://[::1]:8443/x",
    "https://[::1]x/",
    "https://[::1",
    "https://[]/",
    "https://[1.2.3.4]/",
    "https://[::ffff:1.2.3.4]/",
    "https://[fe80::1%25en0]/",
    "https://::1:80/",
    "::1:80",
    "https://1.2.3.4/",
    "https://256.1.1.1/",
    "https://01.2.3.4/",
    "1.2.3.4",
    "[::1]",
    "[::1]:80/x",
    "[a.b]",
    "https://a..b/",
    "https://.a/",
    "https://-/",
    "https://exa_mple.com/",
    "https://exa%6dple.com/",
    "https://user:pw@example.com/x",
    "https://a@b@example.com/x",
    "https://user@/x",
    "https://example.com/a@b",
    "https://example.com?action=login",
    "https://example.com/?Action=Login",
    "https://example.com/?action=login&token=x&login",
    "https://example.com/?action=",
    "https://example.com/?=x",
    "https://example.com/?a=b=c",
    "https://example.com/?&&",
    "https://example.com/?LOGIN&sign-in&sign_in",
    "https://example.com/?p=12345678901234567890123456789012",
    "https://example.com/?p=123456789012345678901234567890123",
    "https://example.com/?action=log%20in",
    "https://example.com/?view=a_b./-c",
    "https://example.com/#login",
    "https://example.com/x#a?action=login",
    "https://example.com/x?action=login#f",
    "https://example.com/a,b",
    "https://example.com/<x>",
    "https://example.com/a^b",
    "https://example.com/a`b",
    "https://example.com/{x}",
    "https://example.com/a|b",
    "https://example.com/a\"b",
    "https://example.com/a'b",
    "https://example.com/a\\b",
    "https://example.com/a b",
    "https://example.com/é",
    "https://example.com/\u{7f}",
    "https://example.com/x\n",
    "\u{3000}https://example.com/x\u{85}",
    "\u{200b}https://example.com/x",
    "ftp://example.com/",
    "javascript:alert(1)",
    "mailto:jo@example.com",
    "mailto:jo",
    "tel:123",
    "//example.com/x",
    "/x",
    "?a",
    "#",
    "://",
    "https://",
    "https:///x",
    "://example.com",
    "http:/example.com",
    "https:example.com",
    "vulti://example.com/x",
    "data:text/html,<p>",
];

/// Login pages that login_page.rs reads otherwise than at 3a7e3be2.
pub const HOST_PAGES: &[&str] = &[
    "https://10.0.0.01/x",
    "https://127.1/",
    "https://127.1./",
    "https://127.1:8443/",
    "http://0x7f.0.0.1/login",
    "https://0X7F.1/",
    "https://163/",
    "https://0x/",
    "https://4294967295/",
    "https://4294967296/",
    "https://1.2.3.4.5/",
    "https://1.2.65535/",
    "https://1.2.65536/",
    "https://1.18446744073709551616/",
    "https://nas.01/",
    "https://nas.09/",
    "https://a.0xfffffffff/",
    "https://a.0xg/",
    "https://08.1/",
    "127.1/x",
    "163",
    "https://[10.0.0.1]:80/",
    "https://[10.0.0.01]/",
    "https://2001:db8::1/x",
    "https://2001:db8::1:443/x",
    "https://2001:DB8:0:0:1:0:0:1/x",
    "https://1:2:3:4:5:6:7:8/",
    "https://1:2:3:4:5:6:7:8:90/",
    "https://::/",
    "https://::ffff:1.2.3.4/",
    "https://jo@::1/",
    "2001:db8::1/x",
    "::ffff:1.2.3.4/x",
    "https://[2001:DB8::1]./x",
    "jo@example.com",
    "jo:pw@example.com/login",
    "example.com/a@b",
    "example.com?p=@",
    "MAILTO:jo@example.com?subject=x",
    "sip:jo@example.com",
];

/// A page of [`HOST_PAGES`], or a host that is nearly a number.
pub fn host_page(r: &mut Rng) -> String {
    if r.chance(1, 5) {
        return r.pick(HOST_PAGES).to_string();
    }
    let mut host = String::new();
    if r.chance(1, 6) {
        host = ip6(r);
    } else {
        for i in 0..r.range(1, 5) {
            if i > 0 {
                host.push('.');
            }
            host.push_str(&match r.below(12) {
                0 => r.pick(&["a", "nas", "0xg", "08", "1a", "-1"]).to_string(),
                1 => format!("0{:o}", r.below(300)),
                2 => format!("0x{:x}", r.below(300)),
                3 => format!("0X{:X}", r.below(300)),
                4 => r.below(1 << 34).to_string(),
                5 => (r.below(3) + (1 << (8 * r.range(1, 4))) - 1).to_string(),
                6 => r.pick(&["0x", "0", "00", "0xfffffffff", "18446744073709551616", "18446744073709551615"]).to_string(),
                _ => r.below(256).to_string(),
            });
        }
    }
    let start = r.pick(&["https://", "https://", "https://", "http://", "", "jo@", "https://jo@", "https://["]);
    let end = r.pick(&["", "", "/", "/x", ":80", ":8443/", "./", "]/", "/a@b", "?a@b"]);
    format!("{start}{host}{end}")
}

/// An address about as long as the longest that is looked at.
pub fn long_page(r: &mut Rng) -> String {
    let start = r.pick(&["https://example.com/", "example.com/", " https://example.com/", "https://example.com?a=b&"]);
    format!("{start}{}", "a".repeat(2040 - start.len() + r.below(24) as usize))
}

/// A field: plain, awkward, or random text with awkward ends.
pub fn field(r: &mut Rng) -> String {
    match r.below(10) {
        0..=2 => {
            let n = r.range(1, 24) as usize;
            r.ascii(n)
        }
        3..=5 => r.pick(AWKWARD).to_string(),
        6..=7 => {
            let n = r.range(0, 40) as usize;
            r.text(n)
        }
        8 => format!("{}{}", r.pick(AWKWARD), r.pick(AWKWARD)),
        _ => String::new(),
    }
}

fn notes(r: &mut Rng) -> String {
    if r.chance(1, 60) {
        // Very long.
        let n = r.range(2_000, 30_000) as usize;
        return r.text(n);
    }
    field(r)
}

fn host(r: &mut Rng) -> String {
    match r.below(8) {
        0..=4 => format!("site{}.example.com", r.below(1000)),
        5 => String::new(),
        6 => r
            .pick(&["localhost", "1.2.3.4", "xn--mnchen-3ya.de", "a.b"])
            .to_string(),
        _ => field(r),
    }
}

/// An address put together from pieces, about half of them good.
pub fn page(r: &mut Rng) -> String {
    if r.chance(1, 3) {
        return r.pick(PAGES).to_string();
    }
    let mut s = String::new();
    if r.chance(1, 10) {
        s.push(*r.pick(SPACES));
    }
    s.push_str(r.pick(&[
        "https://", "https://", "https://", "http://", "HtTpS://", "", "ftp://", "://",
    ]));
    if r.chance(1, 8) {
        s.push_str(r.pick(&["jo@", "jo:pw@", "@", "a@b@"]));
    }
    match r.below(6) {
        0..=2 => s.push_str(&format!("s{}.Example.com", r.below(100))),
        3 => s.push_str(&ip4(r)),
        4 => s.push_str(&format!("[{}]", ip6(r))),
        _ => {
            for _ in 0..r.below(12) {
                s.push(*r.pick(&['a', 'Z', '0', '-', '.', '.', ':', '[', ']', '_']));
            }
        }
    }
    s.push_str(r.pick(&[
        "", "", "", ".", ":", ":80", ":443", ":8443", ":0", ":99999", ":1a", ":000080",
    ]));
    s.push_str(r.pick(&[
        "", "/", "/", "/login", "/a/b/", "/A,b", "/a\"b", "/%41;x", "/a:b@c",
    ]));
    if r.chance(1, 2) {
        s.push('?');
        for i in 0..r.below(4) {
            if i > 0 {
                s.push('&');
            }
            s.push_str(r.pick(&[
                "action=login",
                "MODE=x",
                "token=abc",
                "login",
                "Sign-In",
                "next",
                "",
                "a",
                "a=",
                "p=a%20b",
                "view=_./-9",
                "=",
                "tab=1=2",
                "auth=1",
                "step=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
            ]));
        }
    }
    if r.chance(1, 4) {
        s.push_str(r.pick(&["#", "#top", "#a?login", "#/x"]));
    }
    if r.chance(1, 10) {
        s.push(*r.pick(SPACES));
    }
    if r.chance(1, 200) {
        s.push_str(&"a".repeat(r.range(1_990, 2_050) as usize));
    }
    s
}

fn ip4(r: &mut Rng) -> String {
    let n = if r.chance(1, 6) { r.range(2, 6) } else { 4 };
    let part = |r: &mut Rng| {
        if r.chance(1, 10) {
            r.pick(&["00", "01", "256", "999", "1000", ""]).to_string()
        } else {
            r.below(256).to_string()
        }
    };
    (0..n).map(|_| part(r)).collect::<Vec<_>>().join(".")
}

/// Mostly an IPv6 address or nearly one.
fn ip6(r: &mut Rng) -> String {
    let mut parts: Vec<String> = (0..r.range(0, 10))
        .map(|_| match r.below(12) {
            0 => "0".into(),
            1 => "0000".into(),
            2 => "12345".into(),
            3 => "g".into(),
            _ => format!("{:x}", r.below(65536)),
        })
        .collect();
    if r.chance(1, 5) {
        parts.push(ip4(r));
    }
    for _ in 0..r.pick(&[0u64, 1, 1, 1, 2]).to_owned() {
        let at = r.below(parts.len() as u64 + 1) as usize;
        parts.insert(at, String::new());
    }
    let mut s = parts.join(":");
    if r.chance(1, 2) && s.starts_with(':') {
        s.insert(0, ':');
    }
    if r.chance(1, 2) && s.ends_with(':') {
        s.push(':');
    }
    s
}

pub fn totp(r: &mut Rng) -> Totp {
    let secret = match r.below(6) {
        0..=2 => (0..r.range(16, 33))
            .map(|_| *r.pick(&['A', 'B', 'Q', 'Z', '2', '7', 'a', 'z']))
            .collect(),
        3 => "JBSW y3dp EHPK 3PXP==".to_string(),
        4 => (0..r.range(0, 20))
            .map(|_| {
                if r.chance(1, 2) {
                    *r.pick(SPACES)
                } else {
                    *r.pick(&['a', 'B', '=', 'ß', 'é', 'ı', '+'])
                }
            })
            .collect(),
        _ => field(r),
    };
    Totp {
        secret,
        issuer: match r.below(6) {
            0 | 1 => String::new(),
            2 => r.pick(&[":", "a:b", "::x", "Acme:", " : "]).to_string(),
            _ => field(r),
        },
        account: if r.chance(1, 5) {
            r.pick(&[":", "a:b", ":x", "me:"]).to_string()
        } else {
            field(r)
        },
        digits: *r.pick(&[6, 6, 6, 7, 8, 0, 255]),
        period: *r.pick(&[30, 30, 60, 0, 1, u32::MAX]),
        algorithm: *r.pick(&[Algorithm::Sha1, Algorithm::Sha256, Algorithm::Sha512]),
        piece: if r.chance(1, 8) { 3 } else { 0 },
        alone: r.chance(1, 8),
        fixed: r.chance(1, 8),
    }
}

/// An entry: a login mostly; also notes, codes and passkeys alone, files,
/// items, deleted and retired ones.
pub fn entry(r: &mut Rng) -> Entry {
    let mut e = Entry {
        id: format!("{:016x}", r.next_u64()),
        host: host(r),
        username: field(r),
        password: if r.chance(1, 6) {
            String::new()
        } else {
            field(r)
        },
        notes: notes(r),
        quick: r.chance(1, 2),
        created_at: r.next_u64(),
        updated_at: r.next_u64(),
        deleted: r.chance(1, 12),
        ..Entry::default()
    };
    if r.chance(1, 3) {
        e.totp = Some(totp(r));
    }
    if r.chance(1, 3) {
        e.login_url = Some(page(r));
    }
    if r.chance(1, 8) {
        e.passkey = Some(Passkey {
            rp_id: "example.com".into(),
            credential_id: r.bytes(16),
            user_handle: r.bytes(8),
            user_name: field(r),
            user_display_name: field(r),
            private_key: r.bytes(32),
            created_at: 1,
        });
        if r.chance(1, 2) {
            e.password.clear();
        }
    }
    if r.chance(1, 15) {
        e.file = Some(FileRef {
            label: field(r),
            name: "p.pdf".into(),
            size: r.next_u64(),
            blob: "0".repeat(64),
            key: "0".repeat(64),
            ..Default::default()
        });
    }
    if r.chance(1, 15) {
        let mut item = Item::default();
        item.kind = "card".into();
        item.title = field(r);
        item.fields = [("number".to_string(), field(r))].into();
        e.item = Some(item);
    }
    if r.chance(1, 10) {
        e.retired_at = 5;
        e.password_history = vec![PastPassword {
            password: field(r),
            replaced_at: 9,
        }];
        e.alt_hosts = vec!["b.example.com".into()];
        e.label = field(r);
        e.stamps = [("password".to_string(), 7)].into();
    }
    e
}

/// The stored form; now and then the same thing written differently.
pub fn doc(r: &mut Rng, e: &Entry) -> Vec<u8> {
    match r.below(12) {
        0 => serde_json::to_vec_pretty(e).unwrap(),
        1 => {
            // Sorted keys, nulls for what is absent, fields of a later version.
            let mut v = serde_json::to_value(e).unwrap();
            let o = v.as_object_mut().unwrap();
            for k in [
                "file",
                "totp",
                "passkey",
                "item",
                "login_url",
                "second_factor",
            ] {
                o.entry(k).or_insert(Value::Null);
            }
            o.insert(
                "zz_new".into(),
                json!({"a": [1, -2.5e3, {"host": "no"}], "password": "no"}),
            );
            serde_json::to_vec(&v).unwrap()
        }
        2 => {
            // Every character outside ASCII as \u escapes, `/` as `\/`.
            let mut out = String::new();
            for c in serde_json::to_string(e).unwrap().chars() {
                if c == '/' {
                    out.push_str("\\/");
                } else if c.is_ascii() {
                    out.push(c);
                } else {
                    for u in c.encode_utf16(&mut [0; 2]) {
                        out.push_str(&format!("\\u{u:04X}"));
                    }
                }
            }
            out.into_bytes()
        }
        _ => serde_json::to_vec(e).unwrap(),
    }
}

/// `n` entries, framed.
pub fn list(r: &mut Rng, n: usize) -> Vec<u8> {
    let docs: Vec<Vec<u8>> = (0..n)
        .map(|_| {
            let e = entry(r);
            doc(r, &e)
        })
        .collect();
    crate::frame(&docs)
}

/// The size of a random case: small mostly, now and then thousands.
pub fn size(r: &mut Rng) -> usize {
    match r.below(1000) {
        0..=1 => r.range(1_000, 4_000) as usize,
        2..=30 => r.range(30, 200) as usize,
        31..=60 => 0,
        _ => r.range(1, 12) as usize,
    }
}

/// A document broken in what the export reads: both sides must refuse it
/// (or, for a few, both take it).
pub fn broken_doc(r: &mut Rng) -> Vec<u8> {
    let mut e = entry(r);
    e.totp = Some(totp(r));
    let mut v = serde_json::to_value(&e).unwrap();
    let odd = [
        Value::Null,
        json!(1),
        json!(-1),
        json!(256),
        json!(4294967296u64),
        json!(6.0),
        json!(true),
        json!("x"),
        json!("Sha256"),
        json!("sha1"),
        json!([]),
        json!({}),
        json!(1e300),
    ];
    let top = [
        "host",
        "username",
        "password",
        "notes",
        "deleted",
        "totp",
        "login_url",
    ];
    let code = [
        "secret",
        "issuer",
        "account",
        "digits",
        "period",
        "algorithm",
    ];
    let o = if r.chance(1, 2) {
        &mut v
    } else {
        &mut v["totp"]
    };
    let key = if o.get("host").is_some() {
        *r.pick(&top)
    } else {
        *r.pick(&code)
    };
    let o = o.as_object_mut().unwrap();
    if r.chance(1, 4) {
        o.remove(key);
    } else {
        o.insert(key.into(), r.pick(&odd).clone());
    }
    let mut s = serde_json::to_vec(&v).unwrap();
    match r.below(8) {
        0 => s.truncate(s.len() - 1),
        1 => s.push(*r.pick(b" \n,}x\0")),
        _ => {}
    }
    s
}

/// Changes one value anywhere in a document to one of another kind, or
/// removes, renames or doubles a member: what only serde's types notice.
pub fn change(r: &mut Rng, doc: &mut Vec<u8>) {
    const VALUES: [&str; 18] = [
        "null",
        "true",
        "0",
        "-0",
        "1.0",
        "1e999",
        "256",
        "4294967296",
        "18446744073709551616",
        "\"\"",
        "\"0a\"",
        "\"\\ud800\"",
        "\"\\ufffd\"",
        "\"Sha256\"",
        "[]",
        "{}",
        "{\"Sha1\":null}",
        "[\"a\",\"b\"]",
    ];
    let Ok(v) = serde_json::from_slice::<Value>(doc) else {
        return;
    };
    let mut n = 0;
    count(&v, &mut n);
    let (mut at, how, value) = (r.below(n), r.below(8), *r.pick(&VALUES));
    let mut out = String::new();
    write(&v, &mut at, how, value, &mut out);
    *doc = out.into_bytes();
}

fn count(v: &Value, n: &mut u64) {
    *n += 1;
    match v {
        Value::Array(a) => a.iter().for_each(|x| count(x, n)),
        Value::Object(o) => o.values().for_each(|x| count(x, n)),
        _ => {}
    }
}

/// `v`, with what `how` says done at value number `at` (counting down).
fn write(v: &Value, at: &mut u64, how: u64, value: &str, out: &mut String) {
    let here = |at: &mut u64| {
        let hit = *at == 0;
        *at = at.wrapping_sub(1);
        hit
    };
    if here(at) {
        return out.push_str(value);
    }
    match v {
        Value::Array(a) => {
            out.push('[');
            for (i, x) in a.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                write(x, at, how, value, out);
            }
            out.push(']');
        }
        Value::Object(o) => {
            out.push('{');
            let mut first = true;
            for (k, x) in o {
                let hit = *at == 0 && how < 3;
                let key = serde_json::to_string(k).unwrap();
                if hit {
                    // Not changed: removed, renamed or written twice.
                    *at = u64::MAX;
                }
                let names = match (hit, how) {
                    (false, _) => vec![key],
                    (true, 0) => vec![],
                    (true, 1) => vec![r#""\ud800""#.to_string()],
                    (true, _) => vec![key.clone(), key],
                };
                for name in names {
                    if !first {
                        out.push(',');
                    }
                    first = false;
                    out.push_str(&name);
                    out.push(':');
                    if hit {
                        out.push_str(&x.to_string());
                    } else {
                        write(x, at, how, value, out);
                    }
                }
            }
            out.push('}');
        }
        _ => out.push_str(&v.to_string()),
    }
}

/// A list with its framing broken.
pub fn broken_frame(r: &mut Rng) -> Vec<u8> {
    let n = r.range(0, 4) as usize;
    let mut f = list(r, n);
    match r.below(4) {
        0 => {
            let at = r.below(f.len() as u64) as usize;
            f.truncate(at)
        }
        1 => {
            let n = r.range(1, 9) as usize;
            f.extend(r.bytes(n))
        }
        2 => f[r.below(4) as usize] ^= 1 << r.below(8),
        _ => {
            let at = r.below(8.min(f.len() as u64)) as usize;
            f[at] ^= 1 << r.below(8)
        }
    }
    f
}

/// One random case of the differential test.
pub fn case(r: &mut Rng) -> Vec<u8> {
    match r.below(20) {
        0 => broken_frame(r),
        1 | 2 => {
            let mut docs = vec![broken_doc(r)];
            if r.chance(1, 2) {
                let e = entry(r);
                docs[0] = doc(r, &e);
                change(r, &mut docs[0]);
            }
            if r.chance(1, 2) {
                let e = entry(r);
                docs.insert(0, doc(r, &e));
            }
            crate::frame(&docs)
        }
        _ => {
            let n = size(r);
            list(r, n)
        }
    }
}

/// `n` everyday logins, for timing: no awkward characters beyond the odd
/// comma in the notes, a code on a third, a login page on a quarter.
pub fn everyday(n: usize) -> Vec<u8> {
    let mut r = Rng::new(5000);
    let docs: Vec<Vec<u8>> = (0..n)
        .map(|i| {
            let len = r.range(12, 25) as usize;
            let mut e = Entry {
                id: format!("{:016x}{:016x}", r.next_u64(), r.next_u64()),
                host: format!("site{i}.example.com"),
                username: format!("person{}@mail.example.com", r.below(50)),
                password: r.ascii(len),
                quick: true,
                created_at: 1_700_000_000,
                updated_at: 1_710_000_000 + i as u64,
                ..Entry::default()
            };
            if i % 4 == 0 {
                e.notes =
                    "Recovery: ask support, then wait a day.\nOld account, kept for invoices."
                        .into();
                e.login_url = Some(format!("https://login.site{i}.example.com/signin"));
            }
            if i % 3 == 0 {
                e.totp = Some(
                    Totp::from_secret("JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", "Example", &e.username)
                        .unwrap(),
                );
            }
            serde_json::to_vec(&e).unwrap()
        })
        .collect();
    crate::frame(&docs)
}
