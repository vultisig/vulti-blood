//! Cases for the seam: made-up vaults, replies, records and hosts.

use crate::{reference, Call};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::sync::OnceLock;
use vb_kit::{Frame, Rng};
use vulti_core::blob::FileRef;
use vulti_core::totp::Totp;
use vulti_core::usage::Record;
use vulti_core::vault::{Entry, PastPassword, SecondFactor};

pub const NOW: u64 = 1_800_000_000;
const DAY: u64 = 86_400;
const WORDS: &str = include_str!("reference/bip39-english.txt");

/// Some of health.rs's own common passwords, and pieces it looks for.
const PIECES: [&str; 67] = [
    "password",
    "qwerty",
    "letmein",
    "iloveyou",
    "abc",
    "pass",
    "dragon",
    "liverpool",
    "summer",
    "monkey",
    "administrator",
    "trustno",
    "qwertyuiop",
    "asdfghjkl",
    "zxcvbnm",
    "azertyuiop",
    "qwertzuiop",
    "1234567890",
    "tyu",
    "890",
    "1234",
    "4321",
    "abcdefgh",
    "zyx",
    "aaaa",
    "1111",
    "!!!!",
    "1899",
    "1900",
    "1987",
    "2024",
    "2099",
    "2100",
    "P@ssw0rd",
    "l0v3",
    "7357",
    "1qaz2wsx",
    "zaq1",
    "1q2w3e4r",
    "poiuy",
    "!@#$%",
    "!QAZ",
    "qsdf",
    "wxcv",
    "yxcv",
    "é\"'(",
    "25.12.1990",
    "1990-1-5",
    "12/25/90",
    "251290",
    "19901225",
    "112233",
    "aabbcc",
    "333222",
    "drowssap",
    "elizabeth",
    "christopher",
    "g00d1uck",
    "6o|den",
    "netflix",
    "bank",
    "zalando",
    "-",
    "trap4!",
    "567*",
    "654#",
    "=-09",
];

/// Characters whose casing is out of the ordinary, and some that are not.
const ODD: [char; 34] = [
    'K',
    'İ',
    'ı',
    'ß',
    'ŉ',
    'ǅ',
    'Ǆ',
    'ǆ',
    'Σ',
    'σ',
    'ς',
    'ſ',
    'ﬁ',
    '𝐀',
    'Å',
    'Ö',
    'ö',
    'é',
    'É',
    '\u{301}',
    '\u{307}',
    'ᾳ',
    'ᾼ',
    'Ⅷ',
    'ⓐ',
    'Ⓐ',
    'Ж',
    'ж',
    '密',
    '🔑',
    '\u{200D}',
    '\u{FEFF}',
    '\u{0}',
    '\u{10FFFF}',
];

fn words() -> Vec<&'static str> {
    WORDS.lines().collect()
}

fn cap(w: &str) -> String {
    let mut c = w.chars();
    c.next()
        .map_or(String::new(), |f| f.to_uppercase().chain(c).collect())
}

/// As the generator makes them, with `n` words.
fn generated(r: &mut Rng, n: usize) -> String {
    let list = words();
    let mut s: String = (0..n).map(|_| cap(r.pick(&list))).collect();
    if r.chance(1, 2) {
        s += &format!("{:03}", r.below(1000));
    }
    if r.chance(1, 2) {
        s.push(*r.pick(b"!@#$%&*?") as char);
    }
    s
}

fn leet(r: &mut Rng, s: &str) -> String {
    s.chars()
        .map(|c| match c {
            'o' if r.chance(1, 2) => '0',
            'i' if r.chance(1, 2) => *r.pick(&['1', '!']),
            'e' if r.chance(1, 2) => '3',
            'a' if r.chance(1, 2) => *r.pick(&['4', '@']),
            's' if r.chance(1, 2) => *r.pick(&['5', '$']),
            't' if r.chance(1, 2) => '7',
            'b' if r.chance(1, 2) => '8',
            c => c,
        })
        .collect()
}

/// One small change to a password.
fn near(r: &mut Rng, p: &str) -> String {
    let mut c: Vec<char> = p.chars().collect();
    let at = r.below(c.len() as u64 + 1) as usize;
    match r.below(6) {
        0 => c.push((b'0' + r.below(10) as u8) as char),
        1 => c.push('!'),
        2 if at < c.len() => {
            c[at] = if c[at].is_ascii_uppercase() {
                c[at].to_ascii_lowercase()
            } else {
                c[at].to_ascii_uppercase()
            }
        }
        3 if at < c.len() => {
            c.remove(at);
        }
        4 => c.insert(at, *r.pick(&ODD)),
        _ => return p.to_uppercase(),
    }
    c.into_iter().collect()
}

/// A few pieces an attacker tries first, put together: around the
/// threshold of weak.
fn pieced(r: &mut Rng) -> String {
    let list = words();
    let mut s = String::new();
    for _ in 0..r.range(1, 5) {
        let w = if r.chance(1, 2) {
            *r.pick(&list)
        } else {
            *r.pick(&PIECES)
        };
        s += &match r.below(6) {
            0 => cap(w),
            1 => w.to_uppercase(),
            2 => leet(r, w),
            3 => w.chars().rev().collect(),
            // An odd capital: the kelvin sign's lowercase is a plain k.
            4 => w.replace('k', "\u{212a}"),
            _ => w.to_owned(),
        };
        if r.chance(1, 3) {
            s += &r.below(100).to_string();
        }
        if r.chance(1, 4) {
            s += &r.ascii(1);
        }
    }
    s
}

fn long(r: &mut Rng, longest: u64) -> String {
    let n = r.range(200, longest) as usize;
    match r.below(3) {
        0 => "qwertyuiop-Zx9".chars().cycle().take(n).collect(),
        1 => r.ascii(1).repeat(n.min(2_500)),
        _ => r.text(n),
    }
}

/// `longest`: of the rare very long ones.
pub fn password(r: &mut Rng, longest: u64) -> String {
    match r.below(100) {
        0..=4 => String::new(),
        5..=29 => pieced(r),
        30..=44 => {
            let n = r.range(1, 6) as usize;
            generated(r, n)
        }
        45..=59 => {
            let n = r.range(1, 20) as usize;
            r.ascii(n)
        }
        60..=69 => {
            let n = r.range(1, 12) as usize;
            r.text(n)
        }
        70..=79 => {
            let n = r.range(1, 8);
            (0..n)
                .map(|_| {
                    if r.chance(1, 2) {
                        *r.pick(&ODD)
                    } else {
                        *r.pick(&['a', 'Q', '1', 'i'])
                    }
                })
                .collect()
        }
        80..=94 => {
            let p = pieced(r);
            near(r, &p)
        }
        // Past 255 words the shape's count overflows its byte.
        95 if longest > 1_000 => {
            let n = r.range(254, 258) as usize;
            generated(r, n)
        }
        96 => long(r, longest),
        _ => format!(
            "{}{}{}{}",
            cap(r.pick(&words())),
            cap(r.pick(&words())),
            r.below(10),
            r.pick(&['!', '.', 'x'])
        ),
    }
}

/// A time, mostly at a boundary the report looks at, seen from `now`.
fn time(r: &mut Rng, now: u64) -> u64 {
    let ago = match r.below(12) {
        0 => 0,
        1..=3 => 365 * DAY - 1 + r.below(3),
        4..=6 => 180 * DAY - 1 + r.below(3),
        7 => 90 * DAY - 1 + r.below(3),
        8 => return now.saturating_add(r.below(3 * DAY)),
        9 => return *r.pick(&[0, 1, u64::MAX]),
        _ => r.below(800 * DAY),
    };
    now.saturating_sub(ago)
}

/// Some of a password, as a login's site or username may have it.
fn part_of(r: &mut Rng, password: &str) -> String {
    let c: Vec<char> = password.chars().take(300).collect();
    let from = r.below(c.len() as u64 + 1) as usize;
    let most = if r.chance(1, 20) { 300 } else { 9 };
    let len = r.below(most) as usize;
    let part: String = c[from..].iter().take(len).collect();
    match r.below(3) {
        0 => part.to_lowercase(),
        1 => part
            .chars()
            .map(|c| if c == '0' { 'o' } else { c })
            .collect(),
        _ => part,
    }
}

fn entry(r: &mut Rng, id: String, password: String, now: u64) -> Entry {
    let mut e = Entry {
        id,
        host: if r.chance(1, 5) {
            part_of(r, &password) + ".example"
        } else {
            host(r)
        },
        username: match r.below(5) {
            0 => part_of(r, &password) + *r.pick(&["", "87", "@a.example", ".x"]),
            _ => r.ascii(6),
        },
        password,
        quick: r.chance(1, 2),
        created_at: time(r, now),
        updated_at: time(r, now),
        ..Entry::default()
    };
    if r.chance(1, 4) {
        e.notes = r.text(12);
    }
    if r.chance(1, 3) {
        e.totp = Some(if r.chance(1, 5) {
            Totp::owner_marker()
        } else {
            Totp::from_secret("JBSWY3DPEHPK3PXP", "x", "me").unwrap()
        });
    }
    if r.chance(1, 5) {
        e.second_factor = Some(SecondFactor {
            method: "sms".into(),
            detail: String::new(),
        });
    }
    for _ in 0..r.below(6).saturating_sub(3) {
        e.password_history.push(PastPassword {
            password: r.ascii(8),
            replaced_at: time(r, now),
        });
    }
    match r.below(40) {
        0 => e.deleted = true,
        1 => e.retired_at = now,
        2 => {
            e.file = Some(FileRef {
                label: "f".into(),
                size: 3,
                ..FileRef::default()
            })
        }
        3 => e.label = "home".into(),
        4 => e.alt_hosts = vec![host(r)],
        5 => e.stamps = BTreeMap::from([("password".into(), now)]),
        _ => {}
    }
    e
}

/// The entry's stored JSON, now and then written another way that reads the same.
fn stored(r: &mut Rng, e: &Entry) -> String {
    let mut v = serde_json::to_value(e).unwrap();
    let o = v.as_object_mut().unwrap();
    match r.below(12) {
        0 => {
            o.insert(
                "passkey".into(),
                json!({"rp_id": "a.example", "credential_id": "00Ff", "user_handle": "", "user_name": "u",
                       "private_key": "01"}),
            );
        }
        1 => {
            o.insert("item".into(), json!({"kind": "note", "fields": {"a": "b"}}));
        }
        2 => {
            o.insert(
                "newer".into(),
                json!({"id": 1, "deep": [[[{}]], null, -1.5e3]}),
            );
        }
        3 => return serde_json::to_string_pretty(&v).unwrap(),
        // Serde's own order.
        _ => return serde_json::to_string(e).unwrap(),
    }
    v.to_string()
}

const ODD_VALUES: [&str; 26] = [
    "null",
    "true",
    "false",
    "0",
    "-0",
    "1.0",
    "1e2",
    "-1",
    "255",
    "256",
    "4294967295",
    "4294967296",
    "18446744073709551615",
    "18446744073709551616",
    "1e400",
    "\"\"",
    "\"x\"",
    "\"0f\"",
    "\"0fg\"",
    "\"\\ud800\"",
    "\"\\ud83d\\udd11\"",
    "[]",
    "{}",
    "[\"a\"]",
    "{\"a\":1}",
    "{\"a\":\"b\"}",
];

const FIELDS: [&str; 26] = [
    "id",
    "host",
    "username",
    "password",
    "notes",
    "quick",
    "created_at",
    "updated_at",
    "deleted",
    "file",
    "totp",
    "passkey",
    "edit_of",
    "password_history",
    "item",
    "login_url",
    "retired_at",
    "second_factor",
    "keeps_password",
    "changes",
    "note_line",
    "label",
    "alt_hosts",
    "agent_change",
    "stamps",
    "unknown",
];

/// The inside of a nested value, one member wrong or odd.
fn odd_nested(r: &mut Rng) -> (&'static str, String) {
    let v = *r.pick(&ODD_VALUES);
    let (field, members): (&str, &[(&str, &str)]) = match r.below(6) {
        0 => (
            "totp",
            &[
                ("secret", "\"A\""),
                ("issuer", "\"\""),
                ("account", "\"\""),
                ("digits", "6"),
                ("period", "30"),
                ("algorithm", "\"Sha1\""),
                ("piece", "0"),
                ("alone", "false"),
                ("fixed", "false"),
            ],
        ),
        1 => (
            "file",
            &[
                ("label", "\"\""),
                ("name", "\"\""),
                ("mime", "\"\""),
                ("size", "1"),
                ("blob", "\"\""),
                ("key", "\"\""),
                ("folder", "\"\""),
            ],
        ),
        2 => (
            "passkey",
            &[
                ("rp_id", "\"\""),
                ("credential_id", "\"00\""),
                ("user_handle", "\"\""),
                ("user_name", "\"\""),
                ("user_display_name", "\"\""),
                ("private_key", "\"aB\""),
                ("created_at", "1"),
            ],
        ),
        3 => (
            "item",
            &[
                ("kind", "\"note\""),
                ("title", "\"\""),
                ("fields", "{\"a\":\"b\"}"),
                ("folder", "\"\""),
            ],
        ),
        4 => (
            "second_factor",
            &[("method", "\"sms\""), ("detail", "\"\"")],
        ),
        _ => (
            "password_history",
            &[("password", "\"old\""), ("replaced_at", "1765000000")],
        ),
    };
    let mut m: Vec<(String, String)> = members
        .iter()
        .map(|(k, v)| (k.to_string(), v.to_string()))
        .collect();
    let at = r.below(m.len() as u64) as usize;
    match r.below(6) {
        0 => m[at].1 = v.into(),
        1 => {
            m.remove(at);
        }
        2 => m.push(m[at].clone()),
        3 => m.push(("other".into(), v.into())),
        4 if field == "totp" => {
            m[5].1 = r
                .pick(&[
                    "\"Sha512\"",
                    "\"sha1\"",
                    "{\"Sha1\":null}",
                    "{\"Sha1\":1}",
                    "{}",
                ])
                .to_string()
        }
        _ => {}
    }
    // An array of the fields in order reads as the object does.
    let text = if r.chance(1, 4) {
        let mut a: Vec<String> = m.into_iter().map(|(_, v)| v).collect();
        if r.chance(1, 3) {
            a.truncate(r.below(a.len() as u64 + 1) as usize);
        }
        format!("[{}]", a.join(","))
    } else {
        format!(
            "{{{}}}",
            m.iter()
                .map(|(k, v)| format!("\"{k}\":{v}"))
                .collect::<Vec<_>>()
                .join(",")
        )
    };
    if field == "password_history" {
        (field, format!("[{text}]"))
    } else {
        (field, text)
    }
}

/// An entry's JSON with something wrong, or odd but allowed.
pub fn odd_entry(r: &mut Rng, now: u64) -> Vec<u8> {
    let p = password(r, 300);
    let e = entry(r, "odd".into(), p, now);
    let text = serde_json::to_string(&e).unwrap();
    let v: Value = serde_json::from_str(&text).unwrap();
    let o = v.as_object().unwrap();
    let mut m: Vec<(String, String)> = o.iter().map(|(k, v)| (k.clone(), v.to_string())).collect();
    let set =
        |m: &mut Vec<(String, String)>, k: &str, v: String| match m.iter_mut().find(|x| x.0 == k) {
            Some(x) => x.1 = v,
            None => m.push((k.into(), v)),
        };
    match r.below(12) {
        0..=2 => {
            let (k, v) = (*r.pick(&FIELDS), *r.pick(&ODD_VALUES));
            set(&mut m, k, v.into());
        }
        3..=5 => {
            let (k, v) = odd_nested(r);
            set(&mut m, k, v);
        }
        6 => {
            let at = r.below(m.len() as u64) as usize;
            if r.chance(1, 2) {
                m.remove(at);
            } else {
                m.push(m[at].clone());
            }
        }
        7 => {
            // Every field in order, as an array, some of the last left out.
            let mut a: Vec<String> = FIELDS[..25]
                .iter()
                .map(|f| match (*f, m.iter().find(|x| x.0 == *f)) {
                    (_, Some(x)) => x.1.clone(),
                    ("created_at" | "retired_at", _) => "0".into(),
                    ("deleted" | "keeps_password" | "agent_change", _) => "false".into(),
                    ("password_history" | "changes" | "alt_hosts", _) => "[]".into(),
                    ("note_line" | "label", _) => "\"\"".into(),
                    ("stamps", _) => "{}".into(),
                    _ => "null".into(),
                })
                .collect();
            if r.chance(1, 8) {
                a.push("null".into());
            } else {
                a.truncate(r.range(6, 26) as usize);
            }
            return format!("[{}]", a.join(",")).into_bytes();
        }
        8 => {
            // Keys: escaped, damaged, unknown.
            let k = *r.pick(&[
                "\\u0069d",
                "\\ud800",
                "x\\udc00",
                "",
                "ID",
                "i\\u0064",
                "\\ud83d\\udd11",
            ]);
            m.push((k.into(), r.pick(&ODD_VALUES).to_string()));
        }
        9 => {
            let n = *r.pick(&[1, 126, 127, 128, 129, 400]);
            m.push(("deep".into(), format!("{}{}", "[".repeat(n), "]".repeat(n))));
            if r.chance(1, 2) {
                m.push(("half".into(), "\"\\ud800\"".into()));
            }
        }
        10 => {
            let mut b = text.into_bytes();
            for _ in 0..r.range(1, 3) {
                r.damage(&mut b);
            }
            return b;
        }
        _ => {}
    }
    // The last two rarely: they refuse the entry whatever else is in it.
    let sep = if r.chance(1, 30) {
        "\u{a0}"
    } else {
        *r.pick(&["", "", " ", "\n\t"])
    };
    let end = if r.chance(1, 20) {
        *r.pick(&["x", ",", "{}"])
    } else {
        *r.pick(&["", " "])
    };
    let body: Vec<String> = m
        .iter()
        .map(|(k, v)| format!("{sep}\"{k}\"{sep}:{sep}{v}{sep}"))
        .collect();
    format!("{sep}{{{}}}{end}", body.join(",")).into_bytes()
}

pub struct Vault {
    pub ids: Vec<String>,
    pub passwords: Vec<String>,
    pub entries: Vec<u8>,
}

/// `n` logins. `odd`: one in so many entries is an [`odd_entry`]; 0 for none.
pub fn vault(r: &mut Rng, n: usize, odd: u64, longest: u64, now: u64) -> Vault {
    let (mut ids, mut passwords) = (Vec::<String>::new(), Vec::<String>::new());
    let mut f = Frame::new();
    f.count(n as u32);
    for i in 0..n {
        let p = if !passwords.is_empty() && r.chance(3, 10) {
            let p = r.pick(&passwords).clone();
            if r.chance(1, 3) {
                near(r, &p)
            } else {
                p
            }
        } else {
            password(r, longest)
        };
        // Now and then the id of another entry: ids are looked up, not trusted.
        let id = if i > 0 && r.chance(1, 60) {
            r.pick(&ids).clone()
        } else {
            format!("e{i:05}")
        };
        if odd > 0 && r.chance(1, odd) {
            f.bytes(&odd_entry(r, now));
        } else {
            let e = entry(r, id.clone(), p.clone(), now);
            f.str(&stored(r, &e));
        }
        ids.push(id);
        passwords.push(p);
    }
    Vault {
        ids,
        passwords,
        entries: f.into_vec(),
    }
}

/// As health.rs makes it, with the same crate.
fn hex_sha1(p: &str) -> String {
    use sha1::Digest;
    sha1::Sha1::digest(p.as_bytes())
        .iter()
        .map(|b| format!("{b:02X}"))
        .collect()
}

const COUNTS: [&str; 14] = [
    "0",
    "1",
    "42",
    "9659365",
    "+5",
    "-1",
    "",
    " 7 ",
    "x",
    "18446744073709551615",
    "18446744073709551616",
    "1:2",
    "\u{2003}8\u{a0}",
    "007",
];

/// A reply for `p`'s prefix, `p` in it more often than not.
pub fn reply(r: &mut Rng, p: &str, lines: u64) -> String {
    let own = hex_sha1(p)[5..].to_owned();
    let mut s = String::new();
    let at = r.below(lines + 2);
    for i in 0..lines {
        if i == at {
            let own = if r.chance(1, 4) {
                own.to_lowercase()
            } else {
                own.clone()
            };
            let pad = *r.pick(&["", "", "", " ", "\u{a0}", "\t"]);
            s += &format!(
                "{pad}{own}{}:{}",
                r.pick(&["", "", "", "", " "]),
                r.pick(&COUNTS)
            );
        } else if r.chance(1, 20) {
            s += r.pick(&["", ":", "no colon", "é:1", "\r"]);
        } else {
            s += &format!(
                "{:016X}{:016X}{:03X}:{}",
                r.next_u64(),
                r.next_u64(),
                r.below(4096),
                r.below(9)
            );
        }
        s += *r.pick(&["\r\n", "\r\n", "\r\n", "\n"]);
        // Listed twice: padding, or another count.
        if i == at && r.chance(1, 6) {
            s += &format!("{own}:{}\n", r.pick(&COUNTS));
        }
    }
    if r.chance(1, 5) {
        s.truncate(s.trim_end().len());
    }
    s
}

pub fn ranges(r: &mut Rng, passwords: &[String], share: u64, lines: u64) -> Vec<u8> {
    let some: Vec<&String> = passwords.iter().filter(|_| r.chance(share, 10)).collect();
    let mut f = Frame::new();
    f.count(some.len() as u32);
    for p in some {
        let prefix = hex_sha1(p)[..5].to_owned();
        let prefix = if r.chance(1, 30) {
            prefix.to_lowercase()
        } else {
            prefix
        };
        let n = r.below(lines) + 1;
        f.str(&prefix).str(&reply(r, p, n));
    }
    f.into_vec()
}

/// One device's notes: whole, odd or damaged.
pub fn notes(r: &mut Rng, ids: &[String], now: u64, whole: bool) -> Vec<u8> {
    let today = (now / DAY) as u32;
    let mut rec = Record {
        since: today.saturating_sub(*r.pick(&[0, 1, 179, 180, 181, 400, 800])),
        uses: BTreeMap::new(),
    };
    for id in ids {
        if r.chance(1, 2) {
            continue;
        }
        let days = (0..r.below(6))
            .map(|_| {
                let back = *r.pick(&[0, 1, 5, 89, 90, 91, 200]);
                let d = if r.chance(1, 12) {
                    today.saturating_add(r.below(3) as u32)
                } else {
                    today.saturating_sub(back)
                };
                (d, r.range(1, 9) as u32)
            })
            .collect();
        rec.uses.insert(id.clone(), (time(r, now), days));
    }
    let text = rec.to_notes();
    if whole || r.chance(1, 2) {
        return text.into_bytes();
    }
    let id = ids.first().map_or("x", |s| s.as_str());
    let n = *r.pick(&[1, 124, 125, 126, 127, 128, 200]);
    let nest = format!("{}{}", "[".repeat(n), "]".repeat(n));
    let odd = match r.below(14) {
        0 => format!(r#"{{"v":1,"since":0,"u":{{"{id}":"bad","{id}":[{now},{today},3]}}}}"#),
        1 => format!(r#"{{"v":1,"since":0,"u":{{"{id}":[{now},{today},3],"{id}":0}}}}"#),
        2 => {
            format!(r#"{{"v":1,"since":0,"u":{{"{id}":[{now},{today},3],"{id}":[1,{today},4]}}}}"#)
        }
        3 => format!(
            r#"{{"v":1,"since":0,"u":{{"{id}":[5,{today},4294967295,{today},7,{today}]}}}}"#
        ),
        4 => format!(
            r#"{{"v":1,"since":4294967297,"u":{{"{id}":[5,4294967295,2,{today},4294967296,"x"]}}}}"#
        ),
        5 => format!(
            r#"{{"v":{},"since":0,"u":{{}}}}"#,
            r.pick(&["1.0", "2", "\"1\"", "-1", "1e0"])
        ),
        6 => r#"{"v":1,"since":0,"u":{},"x":[1e400]}"#.into(),
        7 => r#"{"v":1,"since":0,"u":{},"x":"\ud800"}"#.into(),
        8 => format!(r#"{{"v":1,"since":0,"u":{{}},"x":{nest}}}"#),
        9 => format!(r#"{{"v":1,"since":0,"u":{{"{id}":[]}}}}"#),
        10 => format!(r#"{{"v":1,"since":0,"u":{{"{id}":[1,2.5,3]}}}}"#),
        11 => r#"{"v":1,"v":2,"since":0,"u":[]}"#.into(),
        _ => {
            let mut b = text.into_bytes();
            r.damage(&mut b);
            return b;
        }
    };
    odd.into_bytes()
}

pub fn records(r: &mut Rng, ids: &[String], now: u64, n: u64, whole: bool) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(n as u32);
    for _ in 0..n {
        f.bytes(&notes(r, ids, now, whole));
    }
    f.into_vec()
}

pub fn host(r: &mut Rng) -> String {
    let base = *r.pick(&[
        "bank.com",
        "login.bank.co.uk",
        "192.168.1.10",
        "[::1]",
        "localhost",
        "xn--bcher-kva.example",
        "bücher.example",
        "a_b.com",
        "K.com",
        "",
        "evil.com/path?x",
        "user@evil.com",
        "My bank",
        "...",
        "a..b",
        "-",
        "::",
        "[",
        "2001:DB8::1",
        "[2001:db8::1]:443",
        "::ffff:1.2.3.4",
        "1::2::3",
        "[1.2.3.4]",
        "[a.com]",
        "127.1",
        "0x7F.1",
        "10.0.0.01",
        "2130706433",
        "256.1.1.1",
        "1.2.3.4.5",
        "a.com.1",
        "a.0x1",
        "a.0x",
        "08.1",
        "1.2.3.com",
        "bank.com:443",
        "bank.com:0",
        "bank.com:65536",
        "bank.com:00080",
        "bank.com:",
        "bank.com.:81",
        "[::1]x",
    ]);
    let mut s = String::new();
    if r.chance(1, 6) {
        s += "www.";
    }
    s += base;
    if r.chance(1, 6) {
        s = s.to_uppercase();
    }
    if r.chance(1, 6) {
        s += ":8443";
    }
    if r.chance(1, 5) {
        s += *r.pick(&[".", "..", ". ", " .", "\n"]);
    }
    if r.chance(1, 10) {
        s = format!(
            "{}{s}{}",
            r.pick(&[" ", "\t", "\u{a0}", "\u{3000}"]),
            r.pick(&["", " ", "\u{2028}", "\u{200b}"])
        );
    }
    if r.chance(1, 25) {
        // Around the 253 the check allows.
        let n = r.range(250, 256) as usize;
        s = format!("{}.com", "a".repeat(n - 4));
    }
    s
}

fn now(r: &mut Rng) -> u64 {
    match r.below(20) {
        0 => *r.pick(&[
            0,
            1,
            DAY,
            u64::MAX,
            u64::MAX - 1,
            (u32::MAX as u64 + 1) * DAY,
        ]),
        _ => NOW + r.below(2 * DAY),
    }
}

/// How many logins a vault of a random case has.
fn size(r: &mut Rng, most: u64) -> usize {
    (match r.below(1000) {
        0..=99 => 0,
        100..=699 => r.range(1, 12),
        700..=979 => r.range(12, 80),
        980..=996 => r.range(80, 600),
        _ => r.range(600, 5_001),
    })
    .min(most) as usize
}

/// A vault through `analyze_with_usage`, or one of the other two that take one.
pub fn vault_case(r: &mut Rng, op: &'static str, most: u64, longest: u64) -> Call {
    let now = now(r);
    let n = size(r, most);
    // About one vault in eight with an odd entry in it.
    let odd = if r.chance(1, 8) { (n as u64).max(1) } else { 0 };
    let v = vault(r, n, odd, longest, now);
    let lines = if n > 100 { 6 } else { 40 };
    let share = *r.pick(&[0, 0, 3, 10]);
    let mut args = vec![v.entries];
    if op != "breach_prefixes" {
        args.push(ranges(r, &v.passwords, share, lines));
    }
    if op == "analyze_with_usage" {
        let devices = r.below(4);
        args.push(records(r, &v.ids, now, devices, false));
    }
    if r.chance(1, 40) {
        // A damaged frame.
        let at = r.below(args.len() as u64) as usize;
        r.damage(&mut args[at]);
    }
    Call::new(op, args, if op == "breach_prefixes" { 0 } else { now })
}

/// One entry, odd or damaged, alone in its vault.
pub fn entry_case(r: &mut Rng) -> Call {
    let mut f = Frame::new();
    f.count(1).bytes(&odd_entry(r, NOW));
    let ranges = Frame::new().count(0).clone().into_vec();
    Call::new("analyze", vec![f.into_vec(), ranges], NOW)
}

fn password_bytes(r: &mut Rng, longest: u64) -> Vec<u8> {
    let mut b = password(r, longest).into_bytes();
    if r.chance(1, 50) {
        r.damage(&mut b);
    }
    b
}

/// The operations on one text.
pub fn small_case(r: &mut Rng, longest: u64) -> Call {
    match r.below(10) {
        0 => Call::new("breach_prefix", vec![password_bytes(r, longest)], 0),
        1..=3 => {
            let p = password(r, 300);
            let n = r.range(0, 30);
            let mut b = reply(r, &p, n).into_bytes();
            if r.chance(1, 20) {
                r.damage(&mut b);
            }
            Call::new("breach_count", vec![p.into_bytes(), b], 0)
        }
        4..=5 => Call::new("change_password_url", vec![host(r).into_bytes()], 0),
        _ => Call::new("estimate_bits", vec![password_bytes(r, longest)], 0),
    }
}

/// Hosts and use records read otherwise since d623a180, and guessing times
/// that round up to the next unit ([`near_unit`]).
pub fn changed_case(r: &mut Rng) -> Call {
    match r.below(3) {
        0 => Call::new("change_password_url", vec![number_host(r).into_bytes()], 0),
        1 => {
            let e = Entry {
                id: "e".into(),
                password: near_unit(r),
                updated_at: NOW,
                ..Entry::default()
            };
            let mut f = Frame::new();
            f.count(1).str(&serde_json::to_string(&e).unwrap());
            let none = Frame::new().count(0).clone().into_vec();
            Call::new("analyze", vec![f.into_vec(), none], NOW)
        }
        _ => usage_case(r),
    }
}

/// A host whose last label is, or is nearly, a number: around 2^8, 2^32 and
/// 2^64, in decimal, octal and hex.
fn number_host(r: &mut Rng) -> String {
    let number = |r: &mut Rng| {
        let big: u128 = 1 << *r.pick(&[8, 16, 24, 32, 32, 33, 36, 64, 64, 65, 100]);
        let n = if r.chance(1, 4) {
            r.below(256) as u128
        } else {
            big - 2 + r.below(4) as u128
        };
        let zeros = "0".repeat(*r.pick(&[0, 0, 0, 1, 20]));
        match r.below(5) {
            0 => format!("{n}"),
            1 => format!("0{zeros}{n:o}"),
            2 => format!("0X{zeros}{n:X}"),
            3 => format!(
                "{}{n}{}",
                r.pick(&["0x", "0", ""]),
                r.pick(&["g", "-", "8", "x"])
            ),
            _ => format!("0x{zeros}{n:x}"),
        }
    };
    let mut parts: Vec<String> = (0..r.below(5))
        .map(|_| match r.below(4) {
            0 => r.pick(&["a", "bank", "xn--p1ai"]).to_string(),
            1 => number(r),
            _ => r.below(256).to_string(),
        })
        .collect();
    parts.push(number(r));
    format!(
        "{}{}{}",
        parts.join("."),
        r.pick(&["", "", "", ":8443", ":443", ".:81"]),
        r.pick(&["", "", ".", ".."])
    )
}

/// A password whose guessing time is within two seconds of a minute or a
/// minute of an hour: one of those among the first 60,000 of a stream of its
/// own (looked for once: each has to be scored).
fn near_unit(r: &mut Rng) -> String {
    static NEAR: OnceLock<Vec<String>> = OnceLock::new();
    let near = NEAR.get_or_init(|| {
        let mut r = Rng::new(0x3600);
        let mut all = Vec::new();
        for _ in 0..60_000 {
            let p = password(&mut r, 12);
            let secs = reference::exp2(reference::estimate_bits(&p, &[])) / 2.0 / 1e5;
            if (58.0..62.0).contains(&secs) || (3_540.0..3_660.0).contains(&secs) {
                all.push(p);
            }
        }
        all
    });
    r.pick(near).clone()
}

/// A number, or what stands for one in a damaged record.
fn odd_number(r: &mut Rng, good: u64) -> String {
    match r.below(3) {
        0 => r
            .pick(&[
                "-1",
                "-0",
                "0",
                "1.5",
                "1.0",
                "1e3",
                "\"3\"",
                "null",
                "true",
                "[]",
                "{}",
                "[1]",
                "4294967295",
                "4294967296",
                "4294967301",
                "18446744073709551615",
                "18446744073709551616",
                "1e300",
            ])
            .to_string(),
        1 => (good + (1 << 32)).to_string(),
        _ => good.to_string(),
    }
}

/// Old logins with use records damaged in their parts, or from a clock that
/// was ahead, or with no day to start from.
pub fn usage_case(r: &mut Rng) -> Call {
    let now = match r.below(8) {
        0 => now(r),
        // Around the last day there is.
        1 => ((1u64 << 32) - 2 + r.below(4)) * DAY + r.below(DAY),
        _ => NOW + r.below(2 * DAY),
    };
    let today = now / DAY;
    let mut f = Frame::new();
    let ids = ["a", "b", "c", "d"];
    f.count(ids.len() as u32);
    for id in ids {
        let e = Entry {
            id: id.into(),
            password: "x7#Kp9!vQ2$m".into(),
            created_at: now.saturating_sub(900 * DAY),
            updated_at: time(r, now).min(now).saturating_sub(100 * DAY),
            ..Entry::default()
        };
        f.str(&serde_json::to_string(&e).unwrap());
    }
    let n = r.range(1, 4);
    let mut devices = Frame::new();
    devices.count(n as u32);
    for _ in 0..n {
        let since = match r.below(6) {
            0 => String::new(),
            1 | 2 => {
                let odd = odd_number(r, today.saturating_sub(400));
                format!(r#""since":{odd},"#)
            }
            _ => format!(
                r#""since":{},"#,
                today.saturating_sub(*r.pick(&[1, 180, 400])).min(u32::MAX as u64)
            ),
        };
        let uses: Vec<String> = (0..r.range(1, 6))
            .map(|_| {
                let id = r.pick(&ids).to_string();
                if r.chance(1, 8) {
                    let odd = *r.pick(&["7", "[]", "null", "\"x\"", "{}", "[[]]", "{\"0\":1}"]);
                    return format!(r#""{id}":{odd}"#);
                }
                let last = match r.below(5) {
                    // Around an hour ahead, and far ahead.
                    0 => (now.saturating_add(3_598 + r.below(4))).to_string(),
                    1 => now.saturating_add(r.below(400 * DAY)).to_string(),
                    2 => odd_number(r, now),
                    _ => time(r, now).to_string(),
                };
                let mut text = format!(r#""{id}":[{last}"#);
                for _ in 0..r.below(10) {
                    // A day and its count in turn, one of them alone at times.
                    let good = if r.chance(1, 2) {
                        today.saturating_sub(r.below(100))
                    } else {
                        r.below(9)
                    };
                    text += &format!(",{}", odd_number(r, good));
                }
                for _ in 0..r.below(3) {
                    let d = today.saturating_sub(r.below(95));
                    text += &format!(",{d},{},{d},{}", r.below(9), odd_number(r, 2));
                }
                text + "]"
            })
            .collect();
        devices.str(&format!(r#"{{"v":1,{since}"u":{{{}}}}}"#, uses.join(",")));
    }
    let none = Frame::new().count(0).clone().into_vec();
    Call::new(
        "analyze_with_usage",
        vec![f.into_vec(), none, devices.into_vec()],
        now,
    )
}

/// Replies around the MiB that is read, a line cut there: too long for the
/// vectors.
pub fn long_replies() -> Vec<Call> {
    [45, 39, 38, 0]
        .map(|short| {
            let mut b = vec![b'\n'; (1 << 20) - short];
            b.extend(b"1E4C9B93F3F0682250B6CF8331B7EE68FD8:42\r\n");
            Call::new("breach_count", vec!["password".into(), b], 0)
        })
        .to_vec()
}

/// The fixed cases behind vectors/health.jsonl.
pub fn cases() -> Vec<Call> {
    let mut r = Rng::new(0x4EA1_7400);
    let mut out = Vec::new();
    // Every password of health.rs's own tests, scored and shown.
    let own = [
        "Ölkanne",
        "meinÖlkännchen1",
        "Пароль123",
        "ÉCOLE",
        "Ωmega-Ωmega",
        "İstanbul1",
        "ǅungla",
        "ßtraße",
        "密码密码密码",
        "🔑🔑🔑🔑",
        "e\u{301}cole\u{301}",
        "BridgeOrbitTiger482!",
        "BridgeOrbitTiger",
        "BridgeOrbit482!",
        "BridgeOrbit482",
        "BridgeOrbit!",
        "BridgeOrbit",
        "BridgeOrbit4!",
        "bridgeorbit4!",
        "BridgeOrbit4",
        "Bridge4!",
        "123456",
        "password",
        "Password1",
        "P@ssw0rd!",
        "qwerty123",
        "Summer2024!",
        "letmein",
        "iloveyou",
        "aaaaaaaaaaaa",
        "abcdefgh",
        "monkey99",
        "Liverpool1892",
        "zxcvbnm,./",
        "hello",
        "Jennifer1987",
        "1q2w3e4r",
        "abc",
        "",
        "x7#Kp9!vQ2$m",
        "correct horse battery staple",
        "Tr0ub4dor&3xQ",
        "hT8@qL2!zR5w",
        "9fK2mX7pQ4vB8nL3",
        "AbandonAbandonAbandon123!",
        "AppleAppleApple",
        "AppleApple123!",
        "ArtistArtistArtist",
        "passwordpasswordpassword",
        "hello-hello-hello-hello",
        "Bridge4!Bridge4!Bridge4!",
        "x7#x7#x7#x7#x7#",
        "bridgeBridgeBRIDGE",
        "poiuytrewq",
        "1qaz2wsx3edc",
        "1qaz!QAZ2wsx@WSX",
        "zaq12wsx",
        "1q2w3e4r5t6y",
        "!@#$%^&*()",
        "!QAZ@WSX",
        "\u{E9}\"'(-\u{E8}_",
        "mlkjhgfdsq",
        "-.,mnbvcxy",
        "/.?nbvcxw",
        "25.12.1990!",
        "jo25.12.1990",
        "1990-12-25xy",
        "12/25/90!!",
        "112233445566",
        "aabbccddeeff",
        "drowssap",
        "Drowssap1!",
        "6ood1uck99",
        "5un5h1n3!77",
        "Elizabeth1",
        "Christopher1!",
        "Dolphin2019!",
        "Manchester2024!",
    ];
    for p in own {
        out.push(Call::new("estimate_bits", vec![p.into()], 0));
        out.push(Call::new("breach_prefix", vec![p.into()], 0));
    }
    let none = Frame::new().count(0).clone().into_vec();
    let mut f = Frame::new();
    f.count(own.len() as u32);
    for (i, p) in own.iter().enumerate() {
        let e = Entry {
            id: format!("e{i}"),
            password: p.to_string(),
            updated_at: NOW,
            ..Entry::default()
        };
        f.str(&serde_json::to_string(&e).unwrap());
    }
    out.push(Call::new("analyze", vec![f.into_vec(), none], NOW));
    // Around the 256 characters that are scored.
    for unit in [
        "a",
        "ab",
        "1qaz2wsx3edc",
        "BridgeOrbit4!",
        "\u{1F511}",
        "25.12.1990",
    ] {
        for n in [255, 256, 257, 5_000] {
            let p: String = unit.chars().cycle().take(n).collect();
            out.push(Call::new("estimate_bits", vec![p.into()], 0));
        }
    }
    // Runs once long enough for log2 of their length to need care, and 254 to
    // 257 words, around what the shape can count.
    for n in [1375usize, 2750, 3393] {
        out.push(Call::new("estimate_bits", vec![vec![b'a'; n]], 0));
    }
    for n in 254..258 {
        let mut f = Frame::new();
        let e = Entry {
            id: "w".into(),
            password: "Bridge".repeat(n),
            updated_at: NOW,
            ..Entry::default()
        };
        f.count(1).str(&serde_json::to_string(&e).unwrap());
        out.push(Call::new(
            "analyze",
            vec![f.into_vec(), Frame::new().count(0).clone().into_vec()],
            NOW,
        ));
    }
    // An unknown member nested past any limit: serde skips it.
    let deep = format!(
        r#"{{"id":"d","host":"","username":"","password":"p","notes":"","quick":true,"updated_at":1,"x":{}{}}}"#,
        "[".repeat(100_000),
        "]".repeat(100_000)
    );
    let mut f = Frame::new();
    f.count(1).str(&deep);
    out.push(Call::new("breach_prefixes", vec![f.into_vec()], 0));
    for h in [
        "[",
        "::1",
        "a..com",
        "256.1.1.1",
        "127.1",
        "10.0.0.01",
        "bank.com",
        "Login.Bank.co.uk.",
        "192.168.1.10:8443",
        "",
        "My bank",
        "evil.com/path?x",
        "user@evil.com",
    ] {
        out.push(Call::new("change_password_url", vec![h.into()], 0));
    }
    for _ in 0..180 {
        out.push(small_case(&mut r, 400));
    }
    for _ in 0..220 {
        out.push(entry_case(&mut r));
    }
    for _ in 0..140 {
        out.push(vault_case(&mut r, "analyze_with_usage", 40, 400));
    }
    for _ in 0..30 {
        out.push(vault_case(&mut r, "analyze", 40, 400));
        out.push(vault_case(&mut r, "breach_prefixes", 40, 400));
    }
    // What changed since d623a180.
    for h in [
        "a.0xfffffffff",
        "a.0x100000000",
        "a.0xffffffff",
        "a.0xffffffffffffffffff",
        "a.040000000000",
        "a.0877777777777777777777777777",
        "a.4294967296",
        "0xfffffffff",
        "1.0x10000000000000001",
        "a.0xfffffffffg",
        "a.0xfffffffff:8443",
        "1.2.3.4.0",
    ] {
        out.push(Call::new("change_password_url", vec![h.into()], 0));
    }
    let mut r = Rng::new(0x3f6b);
    for _ in 0..240 {
        out.push(changed_case(&mut r));
    }
    // Two common words that the generator does not have: not its shape.
    for p in ["JenniferLiverpool", "LetmeinSuperman", "LiverpoolLetmein!"] {
        let e = Entry {
            id: "e".into(),
            password: p.into(),
            updated_at: NOW,
            ..Entry::default()
        };
        let mut f = Frame::new();
        f.count(1).str(&serde_json::to_string(&e).unwrap());
        let none = Frame::new().count(0).clone().into_vec();
        out.push(Call::new("analyze", vec![f.into_vec(), none], NOW));
    }
    out
}

/// A realistic vault for the timings: `n` clean logins, replies for one in
/// ten of 800 lines each (what the service sends), three devices' records.
pub fn realistic(n: usize) -> Call {
    let mut r = Rng::new(0x5000);
    let v = vault(&mut r, n, 0, 201, NOW);
    let ranges = ranges(&mut r, &v.passwords, 1, 1_600);
    let usage = records(&mut r, &v.ids, NOW, 3, true);
    Call::new("analyze_with_usage", vec![v.entries, ranges, usage], NOW)
}
