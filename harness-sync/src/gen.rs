//! Random entries and damaged JSON: harness-vault's, with what a sync needs
//! added at the end.

use crate::Rng;
use vulti_core::blob::FileRef;
use vulti_core::item::Item;
use vulti_core::passkey::Passkey;
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::{Entry, PastPassword, SecondFactor};

pub const NOW: u64 = 1_800_000_000;
pub const DAY: u64 = 86_400;

const HOSTS: [&str; 24] = [
    "bank.com", "www.bank.com", " Bank.COM ", "shop.example.co.uk", "login.shop.example.co.uk", "acme.okta.com", "okta.com",
    "www.okta.com", "10.0.0.1", "192.168.1.10", "[::1]", "localhost", "a.localhost", "münchen.de", "ÉCOLE.fr", "0x7f.1",
    "bank.com.", "not a host", "", "co.uk", "x.github.io", "bank.co.uk", "İstanbul", "ΑΣ",
];

/// One character of any sort: letters mostly, and what JSON escapes, control
/// characters, white space, and characters of every length in UTF-8.
fn letter(r: &mut Rng) -> char {
    match r.below(16) {
        0 => *r.pick(&['"', '\\', '/', '\n', '\r', '\t', '\u{8}', '\u{c}']),
        1 => char::from(r.below(0x20) as u8),
        2 => char::from_u32(0x7f + r.below(0x22) as u32).unwrap(),
        3 => *r.pick(&['é', 'ß', 'İ', 'Σ', 'ǅ', '\u{a0}', '\u{ad}', '\u{301}']),
        4 => *r.pick(&['€', '中', '\u{2028}', '\u{2003}', '\u{feff}', '\u{200b}', 'ﬁ', '\u{ffff}']),
        5 => *r.pick(&['😀', '𝒳', '\u{10ffff}', '\u{e0001}']),
        6 => loop {
            if let Some(c) = char::from_u32(r.below(0x11_0000) as u32) {
                return c;
            }
        },
        _ => char::from(b'a' + r.below(26) as u8),
    }
}

/// A text; its lengths gather at the module's limits (32, 96).
pub fn text(r: &mut Rng) -> String {
    let n = match r.below(12) {
        0 => 0,
        1 => 28 + r.below(10),
        2 => 90 + r.below(12),
        3 => r.below(400),
        _ => r.below(14),
    };
    if r.one_in(3) {
        (0..n).map(|_| letter(r)).collect()
    } else {
        (0..n).map(|_| char::from(b'a' + r.below(26) as u8)).collect()
    }
}

pub fn site(r: &mut Rng) -> String {
    if r.one_in(6) { text(r) } else { (*r.pick(&HOSTS)).into() }
}

/// A clock: near NOW, on the edge of the day that is believed, or gone wrong.
pub fn clock(r: &mut Rng) -> u64 {
    match r.below(12) {
        0 => 0,
        1 => u64::MAX - r.below(3),
        2 => u64::MAX - DAY - 1 + r.below(3),
        3 => NOW + DAY - 1 + r.below(3),
        4 => r.next(),
        5 => r.below(100),
        _ => NOW - 50 + r.below(100),
    }
}

/// `json` with a few bytes changed, taken out or put in; often still JSON.
pub fn damage(r: &mut Rng, json: &[u8]) -> Vec<u8> {
    const BITS: [&[u8]; 30] = [
        b"\"", b"\\", b"[", b"]", b"{", b"}", b",", b":", b"0", b"-", b"1e0", b"1.0", b"-0", b"null", b"true", b" ", b"\t",
        b"\x0b", b"\\u0041", b"\\ud800", b"\\udc00", b"\\ud83d\\ude00", b"\\n", b"\\x", b"\x00", b"\xff", b"\xc3\xa9",
        b"256", b"4294967296", b"18446744073709551616",
    ];
    let mut b = json.to_vec();
    for _ in 0..1 + r.below(3) {
        let at = r.below(b.len() as u64 + 1) as usize;
        match r.below(6) {
            0 if at < b.len() => b[at] = r.next() as u8,
            1 if at < b.len() => {
                b.remove(at);
            }
            2 => {
                b.truncate(at);
            }
            3 => {
                // A piece of it twice, or gone.
                let to = (at + r.below(40) as usize).min(b.len());
                let piece = b[at..to].to_vec();
                if r.one_in(2) {
                    b.splice(at..at, piece);
                } else {
                    b.drain(at..to);
                }
            }
            4 => {
                // A number for a number.
                let digits: Vec<usize> = (0..b.len()).filter(|&i| b[i].is_ascii_digit()).collect();
                if !digits.is_empty() {
                    let at = *r.pick(&digits);
                    let bit = *r.pick(&BITS);
                    b.splice(at..at + 1, bit.iter().copied());
                }
            }
            _ => {
                let bit = *r.pick(&BITS);
                b.splice(at..at, bit.iter().copied());
            }
        }
    }
    b
}


fn some<T>(r: &mut Rng, one_in: u64, f: impl FnOnce(&mut Rng) -> T) -> Option<T> {
    r.one_in(one_in).then(|| f(r))
}

fn texts(r: &mut Rng, most: u64) -> Vec<String> {
    (0..r.below(most + 1)).map(|_| if r.one_in(3) { site(r) } else { text(r) }).collect()
}

/// A code: most have a secret that decodes, in every spelling a stored one
/// can have; some are pieces already, kept alone, or fixed.
pub fn code(r: &mut Rng) -> Totp {
    let n = r.below(40) as usize;
    let mut secret: String = r.bytes(n).iter().map(|b| b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"[*b as usize % 32] as char).collect();
    match r.below(12) {
        0 => secret = text(r),
        1 => secret = secret.to_lowercase(),
        2 => secret.push_str("=="),
        3 => secret = secret.chars().flat_map(|c| [c, ' ']).collect(),
        4 => secret.push(*r.pick(&['1', '8', '0', '-', 'é', '='])),
        _ => {}
    }
    Totp {
        secret,
        issuer: if r.one_in(3) { text(r) } else { "X".into() },
        account: if r.one_in(3) { text(r) } else { String::new() },
        digits: if r.one_in(6) { r.next() as u8 } else { 6 },
        period: if r.one_in(6) { r.next() as u32 } else { 30 },
        algorithm: *r.pick(&[Algorithm::Sha1, Algorithm::Sha256, Algorithm::Sha512]),
        piece: if r.one_in(10) { r.next() as u8 } else { 0 },
        alone: r.one_in(8),
        fixed: r.one_in(10),
    }
}

fn passkey(r: &mut Rng) -> Passkey {
    let n = r.below(40) as usize;
    Passkey {
        rp_id: site(r),
        credential_id: r.bytes(16),
        user_handle: r.bytes(n),
        user_name: text(r),
        user_display_name: if r.one_in(2) { text(r) } else { String::new() },
        private_key: r.bytes(32),
        created_at: clock(r),
    }
}

fn item(r: &mut Rng) -> Item {
    let mut fields: std::collections::BTreeMap<String, String> = Default::default();
    for _ in 0..r.below(5) {
        let k = if r.one_in(4) { text(r) } else { (*r.pick(&["cvv", "pin", "number", "holder", "expiry", "text"])).into() };
        let v = match r.below(4) {
            0 => format!("{}", r.below(10_000)),
            1 => format!(" {} ", r.below(1000)),
            2 => String::new(),
            _ => text(r),
        };
        fields.insert(k, v);
    }
    let kind: String = if r.one_in(8) { text(r) } else { (*r.pick(&["card", "card", "wifi", "note", "ssh", "Card"])).into() };
    Item { kind, title: text(r), fields, folder: if r.one_in(3) { text(r) } else { String::new() } }
}

fn file(r: &mut Rng) -> FileRef {
    FileRef {
        label: text(r),
        name: text(r),
        mime: text(r),
        size: clock(r),
        blob: hex::encode(r.bytes(32)),
        key: hex::encode(r.bytes(32)),
        folder: if r.one_in(3) { text(r) } else { String::new() },
    }
}

/// An entry with anything an entry can hold.
pub fn entry(r: &mut Rng) -> Entry {
    let mut e = Entry {
        id: if r.one_in(8) { text(r) } else { format!("{:08x}", r.below(6)) },
        host: site(r),
        username: text(r),
        password: if r.one_in(5) { String::new() } else { text(r) },
        notes: if r.one_in(3) { text(r) } else { String::new() },
        quick: r.one_in(2),
        created_at: clock(r),
        updated_at: clock(r),
        deleted: r.one_in(8),
        file: some(r, 8, file),
        totp: some(r, 3, code),
        passkey: some(r, 6, passkey),
        edit_of: some(r, 12, text),
        password_history: (0..if r.one_in(3) { r.below(13) } else { 0 })
            .map(|i| PastPassword { password: if r.one_in(4) { format!("p{}", i % 3) } else { text(r) }, replaced_at: clock(r) })
            .collect(),
        item: some(r, 4, item),
        login_url: some(r, 6, text),
        retired_at: if r.one_in(6) { clock(r) } else { 0 },
        second_factor: some(r, 6, |r| SecondFactor { method: text(r), detail: if r.one_in(2) { text(r) } else { String::new() } }),
        keeps_password: r.one_in(12),
        changes: if r.one_in(12) { texts(r, 4) } else { vec![] },
        note_line: if r.one_in(12) { text(r) } else { String::new() },
        label: if r.one_in(4) { text(r) } else { String::new() },
        alt_hosts: if r.one_in(5) { texts(r, 14) } else { vec![] },
        agent_change: r.one_in(20),
        ..Entry::default()
    };
    if r.one_in(3) {
        for f in vulti_core::merge::FIELDS {
            if r.one_in(2) {
                e.stamps.insert(f.to_string(), clock(r));
            }
        }
        if r.one_in(5) {
            e.stamps.insert(text(r), clock(r));
        }
    }
    if r.one_in(20) {
        e.id = format!("vulti-activity-{}", r.below(300));
    }
    e
}

/// `e` as a user might have edited it.
pub fn edited(r: &mut Rng, e: &Entry) -> Entry {
    let mut out = e.clone();
    let other = entry(r);
    for i in 0..12 {
        if !r.one_in(4) {
            continue;
        }
        match i {
            0 => out.password = other.password.clone(),
            1 => out.notes = other.notes.clone(),
            2 => out.username = other.username.clone(),
            3 => out.totp = other.totp.clone(),
            4 => out.item = other.item.clone(),
            5 => out.host = other.host.clone(),
            6 => out.label = other.label.clone(),
            7 => out.alt_hosts = other.alt_hosts.clone(),
            8 => out.login_url = other.login_url.clone(),
            9 => out.deleted = r.one_in(3),
            10 => out.file = other.file.clone(),
            _ => out.retired_at = other.retired_at,
        }
    }
    out.updated_at = clock(r);
    out
}

/// `json` with one value in it another (of another type, mostly), a member
/// gone, twice or unknown, or an object as the list of its values: still
/// JSON, and read as serde reads the type or refused. (`damage` changes
/// bytes, and seldom gives JSON of another shape.)
pub fn reshape(r: &mut Rng, json: &[u8]) -> Vec<u8> {
    use serde_json::{json, Value};
    fn count(v: &Value) -> u64 {
        1 + match v {
            Value::Object(m) => m.values().map(count).sum(),
            Value::Array(l) => l.iter().map(count).sum(),
            _ => 0,
        }
    }
    fn at<'a>(v: &'a mut Value, n: &mut u64) -> Option<&'a mut Value> {
        if *n == 0 {
            return Some(v);
        }
        *n -= 1;
        match v {
            Value::Object(m) => m.values_mut().find_map(|x| at(x, n)),
            Value::Array(l) => l.iter_mut().find_map(|x| at(x, n)),
            _ => None,
        }
    }
    let mut v: Value = serde_json::from_slice(json).unwrap();
    let mut n = r.below(count(&v));
    let to = r.pick(&[json!(null), json!(null), json!(true), json!(0), json!(-1), json!(1.5), json!(256), json!(""), json!("a"), json!([]), json!({}), json!(["a"])]).clone();
    let kind = r.below(8);
    let twice = format!("\"{}\":{},", r.pick(&["id", "username", "recent", "totp", "digits", "body", "nobody"]), to);
    let x = at(&mut v, &mut n).expect("a value there is");
    match kind {
        0 => {
            if let Value::Object(m) = x {
                let keys: Vec<String> = m.keys().cloned().collect();
                if !keys.is_empty() {
                    m.remove(r.pick(&keys));
                }
            }
        }
        1 => {
            if let Value::Object(m) = x {
                // In the order the type has them, which `json` was written in.
                let text = String::from_utf8_lossy(json);
                let mut all: Vec<(&String, &Value)> = m.iter().collect();
                all.sort_by_key(|(k, _)| text.find(&format!("\"{k}\":")));
                *x = Value::Array(all.into_iter().map(|(_, v)| v.clone()).collect());
            }
        }
        2 => {
            // A member before the others, perhaps one that comes again.
            let b = serde_json::to_vec(&v).unwrap();
            return [b"{", twice.as_bytes(), &b[1..]].concat();
        }
        _ => *x = to,
    }
    serde_json::to_vec(&v).unwrap()
}

// ------------------------------------------------- what a sync needs besides

/// Hosts that one version reads as another host of the same site, or that are
/// an address in one of the forms browsers read, with dots and capitals.
pub fn address(r: &mut Rng) -> String {
    let mut h: String = (*r.pick(&[
        "okta.com", "acme.okta.com", "evil.okta.com", "www.okta.com", "bank.com", "login.bank.com", "al.0", "10.0.0.01",
        "0x7f.1", "127.1", "0x7f000001", "1.2.3.4.5", "256.1.1.1", "4294967295", "4294967296", "0x", "08.1.1.1", "[::1]", "::1", "[::ffff:1.2.3.4]",
        "[1:2:3:4:5:6:7:8]", "fe80::1", "a_b.com", "xn--mnchen-3ya.de", "bbc.co.uk", "x.blogspot.com", "x.github.io", "github.io",
        "18446744073709551616", "1.0x100", "localhost", "a..b.com", "-a.com", "a.b.c.windows.net",
    ]))
    .into();
    match r.below(6) {
        0 => h.push('.'),
        1 => h.push_str(".."),
        2 => h = h.to_uppercase(),
        3 => h = format!(" {h}\t"),
        _ => {}
    }
    h
}

/// An address of a login page: of any form a user or a browser may give, with
/// parameters and parts that are kept and that are not.
pub fn page(r: &mut Rng) -> String {
    let piece = |r: &mut Rng| -> String {
        match r.below(10) {
            0 => text(r),
            1 => r.bytes(12).iter().map(|b| char::from(b'!' + b % 94)).collect(),
            2 => hex::encode(r.bytes(16)),
            3 => "3f2504e0-4f89-11d3-9a0c-0305e82c3301".into(),
            4 => format!("{}{}", r.pick(&["User", "account", "b", "signin_v", "CustomerPortal"]), r.below(20_000)),
            5 => (*r.pick(&["(S(abc123))", "x;jsessionid=1A2B", "a%3Bb", "a%3bq", "%", "%4", "AbCdEfGhIjKlMnOpQrStUvWx", "aGVsbG8td29ybGQtaGVsbG8"])).into(),
            _ => (*r.pick(&["login", "signin", "auth", "index.php", "com_users", "account", "", "b2b", "v2"])).into(),
        }
    };
    let host = match r.below(3) {
        0 => address(r),
        1 => site(r),
        _ => (*r.pick(&["bank.com", "www.bank.com", "login.bank.com", "acme.okta.com", "x.com"])).into(),
    };
    let mut out = (*r.pick(&["https://", "https://", "HTTPS://", "http://", "", "", "ftp://", "mailto:", "//"])).to_string();
    if r.one_in(12) {
        out.push_str(r.pick(&["jo@", "jo:pw@", "a@b@"]));
    }
    out.push_str(host.trim());
    if r.one_in(5) {
        out.push_str(r.pick(&[":443", ":80", ":8443", ":0", ":65536", ":65535", ":", ":x", ":000080"]));
    }
    for _ in 0..r.below(4) {
        out.push('/');
        out.push_str(&piece(r));
    }
    if r.one_in(2) {
        out.push('?');
        for i in 0..r.below(4) {
            if i > 0 {
                out.push('&');
            }
            match r.below(4) {
                0 => out.push_str(r.pick(&["login", "SignIn", "token", "sign-in"])),
                1 => out.push_str(&format!("token={}", piece(r))),
                _ => out.push_str(&format!("{}={}", r.pick(&["action", "Page", "a", "view", "option", "TASK"]), piece(r))),
            }
        }
    }
    if r.one_in(6) {
        out.push_str(r.pick(&["#", "#x", "#?a=b", "\\"]));
    }
    if r.one_in(60) {
        out.push_str(&"a".repeat(2000 + r.below(80) as usize));
    }
    out
}
