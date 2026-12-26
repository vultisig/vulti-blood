//! Inputs: versions of one entry, whole and damaged. Deterministic.

use crate::reference::parse;
use crate::{frame_domains, frame_entries, Merge};
use serde_json::{json, Map, Value};
use vb_kit::Rng;
use vulti_core::blob::FileRef;
use vulti_core::item::Item;
use vulti_core::merge::{stamped, FIELDS};
use vulti_core::passkey::Passkey;
use vulti_core::sites::normalize_host;
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::{Entry, PastPassword, SecondFactor};

pub const OPS: [&str; 6] = ["entry", "stamp", "compact", "stamped", "versions", "combine"];

/// One call of the seam.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: String,
    /// The entries' JSON (`stamped`: the entry, then perhaps its previous).
    pub docs: Vec<Vec<u8>>,
    /// `stamp` only.
    pub field: String,
    /// `combine` only.
    pub domains: Vec<(String, String)>,
}

impl Case {
    pub fn new(op: &str, docs: Vec<Vec<u8>>) -> Case {
        let domains = if op == "combine" { domains_of(&docs) } else { Vec::new() };
        Case { op: op.into(), docs, field: String::new(), domains }
    }
}

pub fn run(m: &dyn Merge, c: &Case) -> Option<Vec<u8>> {
    match c.op.as_str() {
        "entry" => m.entry(&c.docs[0]),
        "stamp" => m.stamp(&c.docs[0], c.field.as_bytes()),
        "compact" => m.compact(&c.docs[0]),
        "stamped" => m.stamped(&c.docs[0], c.docs.get(1).map_or(&[], Vec::as_slice)),
        "versions" => m.versions(&frame_entries(&c.docs)),
        "combine" => m.combine(&frame_entries(&c.docs), &frame_domains(&c.domains)),
        op => panic!("unknown op {op}"),
    }
}

/// What a caller must pass in for these entries: each name in their sites
/// that is no address, with its registrable domain as the public suffix list
/// itself has it (`psl::domain_str`), or itself.
pub fn domains_of(docs: &[Vec<u8>]) -> Vec<(String, String)> {
    domains_with(docs, |name| psl::domain_str(name).unwrap_or(name).to_owned())
}

/// The same with what `normalize_host` gives for each name, which is as good.
pub fn normalized_domains_of(docs: &[Vec<u8>]) -> Vec<(String, String)> {
    domains_with(docs, |name| normalize_host(name).unwrap())
}

fn domains_with(docs: &[Vec<u8>], domain: fn(&str) -> String) -> Vec<(String, String)> {
    let mut out: Vec<(String, String)> = Vec::new();
    for e in docs.iter().filter_map(|d| parse(d)) {
        for h in std::iter::once(&e.host).chain(&e.alt_hosts) {
            let name = h.trim().trim_end_matches(|c: char| c == '.' || c.is_whitespace()).to_ascii_lowercase();
            if normalize_host(&name).is_ok() && !address(&name) && !out.iter().any(|(n, _)| *n == name) {
                let d = domain(&name);
                out.push((name, d));
            }
        }
    }
    out
}

/// An IP address, or a name of several labels whose last is a number.
fn address(name: &str) -> bool {
    let bare = name.strip_prefix('[').and_then(|s| s.strip_suffix(']')).unwrap_or(name);
    let number = |l: &str| match l.strip_prefix("0x") {
        Some(hex) => hex.bytes().all(|b| b.is_ascii_hexdigit()),
        None => l.bytes().all(|b| b.is_ascii_digit()),
    };
    bare.parse::<std::net::IpAddr>().is_ok() || name.rsplit_once('.').is_some_and(|(_, last)| number(last))
}

// ---------------------------------------------------------------- entries

/// Few times, so that they often tie.
const TIMES: [u64; 10] = [0, 1, 5, 10, 11, 20, 30, 1_728_000_000, u64::MAX - 1, u64::MAX];

const HOSTS: [&str; 34] = [
    "example.com",
    "www.example.com",
    " Example.COM. ",
    "login.bank.co.uk",
    "bank.co.uk",
    "live.com",
    "login.microsoftonline.com",
    "a.github.io",
    "localhost",
    "com",
    "",
    ".",
    "a..b",
    "bad host",
    "münchen.de",
    "xn--mnchen-3ya.de",
    "\u{a0}foo.org\u{3000}",
    "foo.org...",
    "10.0.1.10",
    "[10.0.1.10]",
    "01.2.3.4",
    "1.2.3",
    "1.2.3.4.5",
    "256.1.1.1",
    "::",
    "[::1]",
    "2001:DB8:0:0:1:0:0:1",
    "1:0:0:2:0:0:0:3",
    "1:2:3:4:5:6:7:8",
    "::ffff:1.2.3.4",
    "1::2.3.4.5",
    "1:2:3:4:5:6:7::",
    "1:0:3:4:5:6:7:8",
    "fe80::1%en0",
];

/// Hosts that sites.rs reads otherwise than at f20e784a.
const SITES: [&str; 40] = [
    "bank.com", "bank.com.", "bank.com..", "www.Bank.com...", "bank.com. .", " bank.com.. ", "login.bank.com..", "bank..com",
    "acme.okta.com", "beta.okta.com", "a.acme.okta.com", "okta.com", "www.okta.com", "acme.okta.com..", "ACME.okta.com.",
    "acme.eu.auth0.com", "acme.zendesk.com", "beta.zendesk.com", "bucket.s3.amazonaws.com", "acme.blob.core.windows.net",
    "10.0.0.1", "10.0.0.01", "10.0.0.1..", "127.1", "127.0.0.1", "0x7f.0.0.1", "0X7F.1", "10.0.0.010", "nas.01", "nas.1", "256.1.1.1",
    "163", "1.2.65536", "1.2.3.4.5", "a.0xfffffffff", "a.0x", "localhost..", "[::1]..", "1.18446744073709551616", "1.2.65535",
];

/// Logins put together whose sites are among [`SITES`].
pub fn random_sites(r: &mut Rng) -> Case {
    let at = r.below(40) as usize;
    let near = |r: &mut Rng| {
        let i = if r.chance(2, 3) { at + r.below(8) as usize } else { r.below(40) as usize };
        SITES[i % 40].to_string()
    };
    let docs: Vec<Vec<u8>> = (0..1 + r.below(3))
        .map(|i| {
            let host = near(r);
            let alt_hosts = (0..r.below(7)).map(|_| near(r)).collect();
            crate::reference::write(&Entry { host, alt_hosts, ..by_hand(&format!("e{i}"), 20 + r.below(9)) })
        })
        .collect();
    Case::new("combine", docs)
}

/// [`random_cases`], one in six of them of [`random_sites`].
pub fn any_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    (0..n).map(|_| if r.chance(1, 6) { random_sites(&mut r) } else { random_case(&mut r) }).collect()
}

pub fn time(r: &mut Rng) -> u64 {
    if r.chance(1, 8) {
        r.next_u64()
    } else {
        *r.pick(&TIMES)
    }
}

pub fn host(r: &mut Rng) -> String {
    if r.chance(1, 40) {
        // Either side of the longest name (253).
        let n = 244 + r.below(6) as usize;
        return format!("{}.org", vec!["a"; n / 2 + 1].join(".") + &"b".repeat(n % 2));
    }
    r.pick(&HOSTS).to_string()
}

fn text(r: &mut Rng) -> String {
    match r.below(8) {
        0 => String::new(),
        1..=4 => {
            let n = 1 + r.below(12) as usize;
            r.ascii(n)
        }
        5 => {
            let n = 20 + r.below(200) as usize;
            r.text(n)
        }
        _ => {
            let n = 1 + r.below(10) as usize;
            r.text(n)
        }
    }
}

/// From a few, so that versions often share or repeat one.
fn password(r: &mut Rng) -> String {
    match r.below(10) {
        0 => String::new(),
        1 => text(r),
        _ => format!("pw{}", r.below(14)),
    }
}

fn notes(r: &mut Rng) -> String {
    match r.below(5) {
        0 => String::new(),
        1 => "PIN".into(),
        2 => "PIN 1234\nmore".into(),
        3 => format!("note {}", r.below(4)),
        _ => text(r),
    }
}

fn totp(r: &mut Rng) -> Totp {
    Totp {
        secret: r.pick(&["JBSWY3DPEHPK3PXP", "GEZDGNBVGY3TQOJQ", ""]).to_string(),
        issuer: text(r),
        account: text(r),
        digits: *r.pick(&[0, 6, 6, 8, 255]),
        period: *r.pick(&[0, 30, 30, 60, u32::MAX]),
        algorithm: *r.pick(&[Algorithm::Sha1, Algorithm::Sha256, Algorithm::Sha512]),
        piece: *r.pick(&[0, 0, 1, 255]),
        alone: r.chance(1, 3),
        fixed: r.chance(1, 4),
    }
}

fn some_bytes(r: &mut Rng, max: u64) -> Vec<u8> {
    let n = r.below(max + 1) as usize;
    r.bytes(n)
}

fn passkey(r: &mut Rng) -> Passkey {
    Passkey {
        rp_id: host(r),
        credential_id: some_bytes(r, 16),
        user_handle: some_bytes(r, 64),
        user_name: text(r),
        user_display_name: text(r),
        private_key: some_bytes(r, 32),
        created_at: time(r),
    }
}

fn file(r: &mut Rng) -> FileRef {
    FileRef {
        label: text(r),
        name: text(r),
        mime: r.pick(&["", "image/png", "application/pdf"]).to_string(),
        size: time(r),
        blob: "ab".repeat(r.below(3) as usize * 16),
        key: "0f".repeat(32),
        folder: r.pick(&["", "", "Taxes/2025"]).to_string(),
    }
}

fn item(r: &mut Rng) -> Item {
    let mut it = Item::default();
    it.kind = r.pick(&["card", "wifi", "note", "ssh", "of tomorrow"]).to_string();
    it.title = text(r);
    it.folder = r.pick(&["", "", "Work"]).to_string();
    for _ in 0..r.below(5) {
        let key = match r.below(4) {
            0 => text(r),
            _ => r.pick(&["number", "cvv", "name", "ssid", "é", "Z", "a"]).to_string(),
        };
        it.fields.insert(key, text(r));
    }
    it
}

fn history(r: &mut Rng) -> Vec<PastPassword> {
    let n = if r.chance(1, 2) { 0 } else { r.below(13) };
    (0..n)
        .map(|_| PastPassword { password: password(r), replaced_at: time(r) })
        .collect()
}

fn alt_hosts(r: &mut Rng) -> Vec<String> {
    let n = if r.chance(1, 2) { 0 } else { r.below(9) };
    (0..n).map(|_| host(r)).collect()
}

fn some<T>(r: &mut Rng, num: u64, den: u64, f: impl FnOnce(&mut Rng) -> T) -> Option<T> {
    r.chance(num, den).then(|| f(r))
}

fn second_factor(r: &mut Rng) -> SecondFactor {
    SecondFactor { method: r.pick(&["app", "sms", "email", ""]).to_string(), detail: text(r) }
}

/// An entry with each optional part there about a third of the time.
pub fn entry(r: &mut Rng, id: &str) -> Entry {
    Entry {
        id: id.into(),
        host: host(r),
        username: text(r),
        password: password(r),
        notes: notes(r),
        quick: r.chance(1, 2),
        created_at: time(r),
        updated_at: time(r),
        deleted: false,
        file: some(r, 1, 10, file),
        totp: some(r, 1, 3, totp),
        passkey: some(r, 1, 4, passkey),
        edit_of: some(r, 1, 8, text),
        password_history: history(r),
        item: some(r, 1, 4, item),
        login_url: some(r, 1, 3, |r| format!("https://{}/{}", r.pick(&HOSTS), r.below(5))),
        retired_at: if r.chance(1, 5) { time(r) } else { 0 },
        second_factor: some(r, 1, 3, second_factor),
        keeps_password: r.chance(1, 8),
        changes: (0..if r.chance(1, 8) { 3 } else { 0 }).map(|_| text(r)).collect(),
        note_line: if r.chance(1, 8) { text(r) } else { String::new() },
        label: r.pick(&["", "", "finance", "work", "Mine"]).to_string(),
        alt_hosts: alt_hosts(r),
        agent_change: r.chance(1, 8),
        stamps: Default::default(),
    }
}

/// `field` given another value (perhaps the same by chance).
fn change(r: &mut Rng, e: &mut Entry, field: &str) {
    match field {
        "host" => e.host = host(r),
        "username" => e.username = text(r),
        "password" => e.password = password(r),
        "notes" => e.notes = notes(r),
        "quick" => e.quick = !e.quick,
        "totp" => e.totp = some(r, 2, 3, totp),
        "passkey" => e.passkey = some(r, 2, 3, passkey),
        "item" => e.item = some(r, 2, 3, item),
        "file" => e.file = some(r, 1, 3, file),
        "login_url" => e.login_url = some(r, 2, 3, |r| format!("https://{}/", r.pick(&HOSTS))),
        "retired_at" => e.retired_at = time(r),
        "second_factor" => e.second_factor = some(r, 2, 3, second_factor),
        "label" => e.label = r.pick(&["", "home", "health", "Mine"]).to_string(),
        "alt_hosts" => e.alt_hosts = alt_hosts(r),
        _ => unreachable!("not a field"),
    }
}

/// Another version made from `from`: some fields edited, sealed the way
/// some build or other might have.
pub fn version_of(r: &mut Rng, from: &Entry) -> Entry {
    let mut e = Entry { updated_at: time(r), ..from.clone() };
    for _ in 0..r.below(4) {
        let f = *r.pick(FIELDS);
        change(r, &mut e, f);
    }
    if r.chance(1, 5) {
        e.created_at = time(r);
    }
    if r.chance(1, 4) {
        e.password_history = history(r);
    }
    match r.below(8) {
        // An older build: no change times.
        0 | 1 => e.stamps.clear(),
        // Change times from nowhere, some past the version's own date, one
        // for a field nobody knows.
        2 => {
            e.stamps.clear();
            for f in FIELDS {
                if r.chance(1, 2) {
                    e.stamps.insert(f.to_string(), time(r));
                }
            }
            if r.chance(1, 3) {
                e.stamps.insert("of tomorrow".into(), time(r));
            }
        }
        // As seal_entry does it.
        _ => {
            e = stamped(&e, Some(from));
            if r.chance(3, 4) {
                e = vulti_core::merge::compact(e);
            }
        }
    }
    if r.chance(1, 12) {
        e.deleted = true;
    }
    e
}

/// Two to six versions of one entry, the newest by date first (one in ten
/// times in any order: the caller's mistake).
pub fn family(r: &mut Rng) -> Vec<Entry> {
    let id = match r.below(8) {
        0 => format!(
            "vulti-activity-{}",
            r.pick(&["3", "+07", "000255", "256", "", "+", "-1", "1x", "é"])
        ),
        _ => "3f2a90".into(),
    };
    let first = entry(r, &id);
    let mut all = vec![first];
    for _ in 0..1 + r.below(5) {
        let from = r.pick(&all).clone();
        let mut v = version_of(r, &from);
        if r.chance(1, 20) {
            v.id = "another".into();
        }
        all.push(v);
    }
    if r.chance(1, 10) {
        // The same version from two places.
        let again = r.pick(&all).clone();
        all.truncate(5);
        all.push(again);
    }
    if !r.chance(1, 10) {
        all.sort_by_key(|e| std::cmp::Reverse(e.updated_at));
    }
    all
}

/// Two to five logins for one site, username and password under ids of
/// their own.
fn logins(r: &mut Rng) -> Vec<Entry> {
    let mut all = family(r);
    let password = password(r);
    let n = all.len() as u64;
    for e in &mut all {
        if r.chance(5, 6) {
            e.id = format!("id{}", r.below(n * 2));
            e.password = password.clone();
        }
    }
    if r.chance(1, 3) {
        // More alternates than are kept.
        for e in &mut all {
            e.alt_hosts = (0..r.below(8)).map(|_| format!("s{}.org", r.below(30))).collect();
        }
    }
    all
}

// ------------------------------------------------------------------- JSON

/// The structs' members in serde's order, each with its default's JSON
/// ("" for a member that must be there): what the array form needs.
fn members(name: &str) -> &'static [(&'static str, &'static str)] {
    match name {
        "" => &[
            ("id", ""),
            ("host", ""),
            ("username", ""),
            ("password", ""),
            ("notes", ""),
            ("quick", ""),
            ("created_at", "0"),
            ("updated_at", ""),
            ("deleted", "false"),
            ("file", "null"),
            ("totp", "null"),
            ("passkey", "null"),
            ("edit_of", "null"),
            ("password_history", "[]"),
            ("item", "null"),
            ("login_url", "null"),
            ("retired_at", "0"),
            ("second_factor", "null"),
            ("keeps_password", "false"),
            ("changes", "[]"),
            ("note_line", "\"\""),
            ("label", "\"\""),
            ("alt_hosts", "[]"),
            ("agent_change", "false"),
            ("stamps", "{}"),
        ],
        "file" => &[
            ("label", ""),
            ("name", ""),
            ("mime", ""),
            ("size", ""),
            ("blob", ""),
            ("key", ""),
            ("folder", "\"\""),
        ],
        "totp" => &[
            ("secret", ""),
            ("issuer", ""),
            ("account", ""),
            ("digits", ""),
            ("period", ""),
            ("algorithm", "\"Sha1\""),
            ("piece", "0"),
            ("alone", "false"),
            ("fixed", "false"),
        ],
        "passkey" => &[
            ("rp_id", ""),
            ("credential_id", ""),
            ("user_handle", ""),
            ("user_name", ""),
            ("user_display_name", "\"\""),
            ("private_key", ""),
            ("created_at", "0"),
        ],
        "item" => &[("kind", ""), ("title", "\"\""), ("fields", "{}"), ("folder", "\"\"")],
        "second_factor" => &[("method", ""), ("detail", "\"\"")],
        "password_history" => &[("password", ""), ("replaced_at", "")],
        _ => &[],
    }
}

/// An entry's JSON as another writer might have it: members in any order,
/// spaces, escapes, defaults left out or written out, unknown members, the
/// array form of a struct. All of it still reads (unless `odd` strikes).
struct Loose<'a> {
    r: &'a mut Rng,
    /// One value in this many is something serde takes only here, or not
    /// at all; 0 for none.
    odd: u64,
}

impl Loose<'_> {
    fn space(&mut self, out: &mut String) {
        while self.r.chance(1, 12) {
            out.push(*self.r.pick(&[' ', '\n', '\t', '\r']));
        }
    }

    fn string(&mut self, s: &str, out: &mut String) {
        out.push('"');
        for c in s.chars() {
            if self.r.chance(1, 12) || matches!(c, '"' | '\\' | '\0'..='\x1f') {
                match c {
                    '/' => out.push_str("\\/"),
                    '\n' if self.r.chance(1, 2) => out.push_str("\\n"),
                    '"' if self.r.chance(1, 2) => out.push_str("\\\""),
                    _ => {
                        for u in c.encode_utf16(&mut [0; 2]) {
                            let hex = if self.r.chance(1, 2) {
                                format!("\\u{u:04x}")
                            } else {
                                format!("\\u{u:04X}")
                            };
                            out.push_str(&hex);
                        }
                    }
                }
            } else {
                out.push(c);
            }
        }
        out.push('"');
    }

    /// A value serde passes over, or refuses where it is used.
    fn oddity(&mut self) -> String {
        match self.r.below(18) {
            0 => "1e400".into(),
            1 => "-0".into(),
            2 => "1.0".into(),
            3 => "18446744073709551616".into(),
            4 => "\"\\ud800\"".into(),
            5 => "\"\\udc00x\"".into(),
            6 => "{\"\\ud83d\":1}".into(),
            7 => "[".repeat(200) + &"]".repeat(200),
            8 => "{\"a\":".repeat(140) + "0" + &"}".repeat(140),
            9 => "null".into(),
            10 => "true".into(),
            11 => "\"\u{FFFD}\"".into(),
            12 => "{\"\u{FFFD}\":\"\\uFFFD\"}".into(),
            13 => "{}".into(),
            14 => "[]".into(),
            15 => "{\"Sha256\":null}".into(),
            16 => "[1,{\"a\":[null,-1.5e-7]},\"x\"]".into(),
            _ => "256".into(),
        }
    }

    /// `v`, the value of member `name` (or an element of it).
    fn value(&mut self, name: &str, v: &Value, out: &mut String) {
        if self.odd > 0 && self.r.chance(1, self.odd) {
            let o = self.oddity();
            out.push_str(&o);
            return;
        }
        match v {
            Value::String(s) => self.string(s, out),
            Value::Array(list) => {
                out.push('[');
                for (i, x) in list.iter().enumerate() {
                    if i > 0 {
                        out.push(',');
                    }
                    self.space(out);
                    self.value(name, x, out);
                    self.space(out);
                }
                out.push(']');
            }
            Value::Object(m) if members(name).is_empty() => self.map(m, out),
            Value::Object(m) if self.r.chance(1, 15) => self.array_form(name, m, out),
            Value::Object(m) => self.object(name, m, out),
            other => out.push_str(&other.to_string()),
        }
    }

    fn map(&mut self, m: &Map<String, Value>, out: &mut String) {
        out.push('{');
        for (i, (k, x)) in m.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            self.space(out);
            if self.r.chance(1, 15) {
                // An earlier member with the same key: the later one counts.
                self.string(k, out);
                out.push_str(if x.is_string() { ":\"earlier\"," } else { ":77," });
            }
            self.string(k, out);
            self.space(out);
            out.push(':');
            self.space(out);
            self.value("", x, out);
        }
        self.space(out);
        out.push('}');
    }

    fn array_form(&mut self, name: &str, m: &Map<String, Value>, out: &mut String) {
        let all = members(name);
        // The members after the last one there may be left out.
        let last = all.iter().rposition(|(k, _)| m.contains_key(*k)).map_or(0, |i| i + 1);
        let upto = last + self.r.below((all.len() - last) as u64 + 1) as usize;
        out.push('[');
        for (i, (k, default)) in all[..upto].iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            match m.get(*k) {
                Some(x) => self.value(k, x, out),
                None => out.push_str(default),
            }
        }
        out.push(']');
    }

    fn object(&mut self, name: &str, m: &Map<String, Value>, out: &mut String) {
        let mut parts: Vec<String> = Vec::new();
        for (k, default) in members(name) {
            let mut s = String::new();
            self.string(k, &mut s);
            self.space(&mut s);
            s.push(':');
            self.space(&mut s);
            match m.get(*k) {
                Some(x) => {
                    // A member at its default may as well not be there.
                    if x.to_string() == *default && self.r.chance(1, 2) {
                        continue;
                    }
                    self.value(k, x, &mut s);
                }
                None if self.r.chance(1, 6) => s.push_str(default),
                None => continue,
            }
            parts.push(s);
        }
        while self.r.chance(1, 5) {
            let mut s = String::new();
            let key = self
                .r
                .pick(&["of_tomorrow", "Id", "id ", "", "stamp", "é", "\u{FFFD}", "nested"])
                .to_string();
            self.string(&key, &mut s);
            s.push(':');
            let v = self.oddity();
            s.push_str(&v);
            parts.push(s);
        }
        if self.odd > 0 && self.r.chance(1, 10) {
            // A member given twice, or a name that is no text: refused.
            let twice = match self.r.below(3) {
                0 => "\"\\ud800\":1".to_string(),
                _ if parts.is_empty() => "\"kind\":\"\",\"kind\":\"\"".to_string(),
                _ => self.r.pick(&parts).clone(),
            };
            parts.push(twice);
        }
        // Mostly in the order written; else any.
        if self.r.chance(1, 3) {
            for i in (1..parts.len()).rev() {
                parts.swap(i, self.r.below(i as u64 + 1) as usize);
            }
        }
        out.push('{');
        for (i, p) in parts.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            self.space(out);
            out.push_str(p);
            self.space(out);
        }
        out.push('}');
    }
}

/// An entry's JSON from another writer; still the same entry.
pub fn loose(r: &mut Rng, e: &Entry) -> Vec<u8> {
    written(r, e, 0)
}

fn written(r: &mut Rng, e: &Entry, odd: u64) -> Vec<u8> {
    let v = serde_json::to_value(e).unwrap();
    let mut out = String::new();
    let mut w = Loose { r, odd };
    w.space(&mut out);
    w.value("", &v, &mut out);
    w.space(&mut out);
    // The entry itself is `members("")`, never a bare map.
    out.into_bytes()
}

/// An entry's JSON: as Vulti writes it, as another writer might, with an
/// odd value or two, or damaged.
fn doc(r: &mut Rng, e: &Entry, harm: bool) -> Vec<u8> {
    let plain = serde_json::to_vec(e).unwrap();
    match r.below(12) {
        0 if harm => {
            let mut v = plain;
            r.damage(&mut v);
            v
        }
        1 if harm => {
            let mut v = loose(r, e);
            for _ in 0..1 + r.below(3) {
                r.damage(&mut v);
            }
            v
        }
        2 | 3 if harm => {
            let odd = 10 + r.below(60);
            written(r, e, odd)
        }
        4..=6 => loose(r, e),
        _ => plain,
    }
}

// ------------------------------------------------------------------ cases

/// `n` random cases.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    (0..n).map(|_| random_case(&mut r)).collect()
}

fn random_case(r: &mut Rng) -> Case {
    let op = *r.pick(&[
        "entry", "entry", "entry", "stamp", "compact", "compact", "stamped", "stamped", "stamped",
        "versions", "versions", "versions", "versions", "versions", "versions", "versions",
        "combine", "combine", "combine", "combine",
    ]);
    // A list is damaged as a whole more often than one of its entries.
    let harm = r.chance(1, if matches!(op, "versions" | "combine") { 4 } else { 1 });
    let entries = if op == "combine" { logins(r) } else { family(r) };
    let mut docs: Vec<Vec<u8>> = entries.iter().map(|e| doc(r, e, harm)).collect();
    match op {
        "entry" | "stamp" | "compact" => docs.truncate(1),
        "stamped" => {
            docs.truncate(2);
            if r.chance(1, 6) {
                docs.truncate(1);
            }
            if r.chance(1, 2) {
                docs.reverse();
            }
        }
        _ => {}
    }
    let mut c = Case::new(op, docs);
    if op == "stamp" {
        c.field = match r.below(6) {
            0 => r.pick(&["of tomorrow", "", "id", "Host"]).to_string(),
            _ => r.pick(FIELDS).to_string(),
        };
    }
    c
}

fn by_hand(id: &str, at: u64) -> Entry {
    Entry {
        id: id.into(),
        host: "bank.com".into(),
        username: "alice".into(),
        password: "pw1".into(),
        notes: "blue".into(),
        quick: true,
        created_at: 10,
        updated_at: at,
        ..Entry::default()
    }
}

/// The vectors: the same every run.
pub fn cases() -> Vec<Case> {
    let mut r = Rng::new(0x4D45_5247_4542_4C44); // "MERGEBLD"
    let mut out = Vec::new();
    let j = |e: &Entry| serde_json::to_vec(e).unwrap();

    // ---- each field alone: two versions made apart, both ways round ----
    let base = stamped(&by_hand("a", 20), None);
    for f in FIELDS {
        for (at, other_at) in [(100, 101), (100, 100), (0, u64::MAX), (u64::MAX, 0)] {
            let mut mine = Entry { updated_at: at, ..base.clone() };
            while serde_json::to_value(&mine).unwrap()[*f] == serde_json::to_value(&base).unwrap()[*f] {
                change(&mut r, &mut mine, f);
            }
            let other_field = if *f == "notes" { "label" } else { "notes" };
            let mut other = Entry { updated_at: other_at, ..base.clone() };
            if other_field == "label" {
                other.label = "work".into();
            } else {
                other.notes = "green".into();
            }
            let mine = stamped(&mine, Some(&base));
            let other = stamped(&other, Some(&base));
            out.push(Case::new("versions", vec![j(&other), j(&mine)]));
            out.push(Case::new("versions", vec![j(&mine), j(&other), j(&base)]));
        }
        // The change times of a version with and without its own.
        let mut c = Case::new("stamp", vec![j(&base)]);
        c.field = f.to_string();
        out.push(c);
    }

    // ---- what hardening changed (blood/merge/HARDENING.md) ----
    let made = |at: u64, f: &dyn Fn(&mut Entry)| {
        let mut e = Entry { updated_at: at, ..base.clone() };
        f(&mut e);
        e.carry_password_history(&base, at);
        vulti_core::merge::compact(stamped(&e, Some(&base)))
    };
    let mut merge = |all: &[&Entry]| {
        out.push(Case::new("versions", all.iter().map(|e| j(e)).collect()));
    };
    // Only the password, on two devices.
    let (a, b) = (made(400, &|e| e.password = "pw2".into()), made(300, &|e| e.password = "pw3".into()));
    merge(&[&a, &b]);
    merge(&[&a, &b, &base]);
    // The same value from two times.
    let (b, c) = (made(243, &|e| e.label = "home".into()), made(304, &|e| e.label = "home".into()));
    merge(&[&c, &b]);
    merge(&[&made(400, &|e| e.notes = "n".into()), &c, &b]);
    merge(&[&Entry { updated_at: 500, ..b.clone() }, &c]);
    // An earlier date added; none is not earlier.
    for (new, old) in [(200, 100), (100, 200), (0, 100), (100, 0), (100, 100)] {
        let (new, old) = (Entry { created_at: new, ..a.clone() }, Entry { created_at: old, ..base.clone() });
        merge(&[&new, &old]);
        // Not for the app's own records.
        let id = || "vulti-uses-2".to_string();
        merge(&[&Entry { id: id(), ..new }, &Entry { id: id(), ..old }]);
    }
    // Change times and history dates past their version's own.
    let mut late = made(300, &|e| e.password = "pw3".into());
    late.stamps.insert("password".into(), 900);
    late.password_history.push(PastPassword { password: "pw9".into(), replaced_at: 900 });
    merge(&[&a, &late]);
    merge(&[&late, &a]);
    let mut c = Case::new("stamp", vec![j(&late)]);
    c.field = "password".into();
    out.push(c);
    out.push(Case::new("combine", vec![]));
    // Each field changed on both in one second, the newer version either's.
    for f in FIELDS {
        for (x, y) in [(300, 300), (301, 300), (300, 301), (301, 300), (300, 301), (300, 300)] {
            let mut both = Vec::new();
            for at in [x, y] {
                let mut e = Entry { updated_at: 300, ..base.clone() };
                change(&mut r, &mut e, f);
                let mut e = stamped(&e, Some(&base));
                e.updated_at = at;
                e.stamps.insert(f.to_string(), 300);
                both.push(j(&e));
            }
            out.push(Case::new("versions", both));
        }
    }

    // ---- entries as other builds wrote them ----
    let old = r#"{"id":"x","host":"h.com","username":"u","password":"p","notes":"","quick":true,"updated_at":1}"#;
    for doc in [
        old.to_string(),
        old.replace("\"updated_at\":1", "\"updated_at\":1,\"of_tomorrow\":{\"a\":[1,2]}"),
        old.replace("\"updated_at\":1", "\"updated_at\":1,\"updated_at\":2"),
        old.replace("\"updated_at\":1", "\"updated_at\":1,\"x\":1,\"x\":2"),
        old.replace("\"updated_at\":1", "\"updated_at\":1.0"),
        old.replace("\"updated_at\":1", "\"updated_at\":-0"),
        old.replace("\"updated_at\":1", "\"updated_at\":-1"),
        old.replace("\"updated_at\":1", "\"updated_at\":18446744073709551615"),
        old.replace("\"updated_at\":1", "\"updated_at\":18446744073709551616"),
        old.replace("\"updated_at\":1", "\"updated_at\":null"),
        old.replace(",\"updated_at\":1", ""),
        old.replace("true", "null"),
        old.replace("true", "1"),
        old.replace("\"id\"", "\"\\u0069d\""),
        old.replace("\"id\":\"x\"", "\"id\":\"\\ud83d\\ude00\\u0000\\u001f\\u007f\\b\\f/\""),
        old.replace("\"id\":\"x\"", "\"id\":\"\\ud83d\""),
        old.replace("{\"id\"", "{\"\\ud83d\":1,\"id\""),
        old.replace("{\"id\"", "{\"\u{FFFD}\":1,\"\\uFFFD\":[ ] , \"id\""),
        old.replace("{\"id\"", "{\"y\":\"\\ud83d\",\"id\""),
        old.replace("{\"id\"", "{\"y\":{\"\\ud83d\":1e999},\"id\""),
        old.replace("{\"id\"", &format!("{{\"y\":{}{},\"id\"", "[".repeat(5000), "]".repeat(5000))),
        old.replace("1}", "1,\"file\":null,\"totp\":null,\"stamps\":{}}"),
        old.replace("1}", "1,\"stamps\":null}"),
        old.replace("1}", "1,\"stamps\":{\"b\":1,\"a\":2,\"b\":3}}"),
        old.replace("1}", "1,\"changes\":null}"),
        old.replace("1}", "1,\"label\":null}"),
        old.replace("1}", "1,}"),
        format!("{old} "),
        format!("{old}x"),
        format!("\u{FEFF}{old}"),
        format!("[{old}]"),
        r#"["x","h.com","u","p","",true,1,2]"#.into(),
        r#"["x","h.com","u","p","",true,1]"#.into(),
        r#"["x","h","u","p","",true,1,2,false,null,null,null,null,[["old",3]],["note"],null,0,["sms"],false,[],"","",[],false,{}]"#.into(),
        r#"["x","h","u","p","",true,1,2,false,null,null,null,null,[],null,null,0,null,false,[],"","",[],false,{},0]"#.into(),
        "[]".into(),
        "{}".into(),
        "null".into(),
        "".into(),
        " ".into(),
        "{".into(),
    ] {
        out.push(Case::new("entry", vec![doc.into_bytes()]));
    }
    // Members of the types inside.
    let with = |m: Value| {
        let mut v = serde_json::to_value(by_hand("a", 20)).unwrap();
        for (k, x) in m.as_object().unwrap() {
            v[k] = x.clone();
        }
        Case::new("entry", vec![v.to_string().into_bytes()])
    };
    let t = json!({"secret":"A","issuer":"","account":"","digits":6,"period":30});
    let set = |v: &Value, k: &str, x: Value| {
        let mut v = v.clone();
        v[k] = x;
        v
    };
    for x in [
        t.clone(),
        set(&t, "digits", json!(256)),
        set(&t, "period", json!(4_294_967_295u64)),
        set(&t, "period", json!(4_294_967_296u64)),
        set(&t, "piece", json!(256)),
        set(&t, "algorithm", json!("Sha512")),
        set(&t, "algorithm", json!("sha1")),
        set(&t, "algorithm", json!(null)),
        set(&t, "algorithm", json!({"Sha256": null})),
        set(&t, "algorithm", json!({"Sha256": 1})),
        set(&t, "algorithm", json!({"Sha256": null, "x": null})),
        set(&t, "algorithm", json!({})),
    ] {
        out.push(with(json!({ "totp": x })));
    }
    let p = json!({"rp_id":"a.com","credential_id":"00ff","user_handle":"","user_name":"","private_key":"0A0b"});
    for x in [
        p.clone(),
        set(&p, "credential_id", json!("0")),
        set(&p, "credential_id", json!("zz")),
        set(&p, "credential_id", json!("é")),
        set(&p, "credential_id", json!([0, 255])),
        set(&p, "user_display_name", json!("Al")),
        json!({"rp_id":"a.com"}),
    ] {
        out.push(with(json!({ "passkey": x })));
    }
    for x in [
        json!({"kind":"card","fields":{"z":"1","a":"2","é":"3","Z":"4"}}),
        json!({"kind":"card","fields":{"z":1}}),
        json!({"kind":"card","fields":null}),
        json!({"title":"no kind"}),
    ] {
        out.push(with(json!({ "item": x })));
    }

    // ---- notes, sites and ids of logins added twice ----
    for (a, b) in [("", "x"), ("x", ""), ("same", "same"), ("a long note", "long"), ("n", "a n"), ("one", "two")] {
        let x = Entry { notes: a.into(), ..by_hand("b", 30) };
        let y = Entry { notes: b.into(), created_at: 11, ..by_hand("a", 20) };
        out.push(Case::new("combine", vec![j(&x), j(&y)]));
    }
    for h in HOSTS {
        let x = Entry { host: h.into(), alt_hosts: vec!["b.org".into()], ..by_hand("b", 30) };
        let y = Entry {
            alt_hosts: vec![h.into(), "www.b.org".into(), "www.bank.com".into()],
            ..by_hand("a", 20)
        };
        out.push(Case::new("combine", vec![j(&x), j(&y)]));
    }
    // One, none, and none at all of the versions.
    out.push(Case::new("combine", vec![j(&base)]));
    out.push(Case::new("combine", vec![]));
    out.push(Case::new("versions", vec![j(&base)]));
    out.push(Case::new("versions", vec![]));

    let n = 1000 - out.len();
    out.extend((0..n).map(|_| random_case(&mut r)));
    // ---- the site rules since f20e784a ----
    for h in SITES {
        let x = Entry { host: h.into(), alt_hosts: vec!["b.org".into()], ..by_hand("b", 30) };
        let y = Entry { alt_hosts: vec![h.into(), "10.0.0.1".into(), "bank.com".into(), "okta.com".into()], ..by_hand("a", 20) };
        out.push(Case::new("combine", vec![j(&x), j(&y)]));
    }
    out.extend((0..160).map(|_| random_sites(&mut r)));
    // Every domain of the table.
    for h in vulti_core::sites::SHARED_HOSTING {
        let x = Entry { host: "bank.com".into(), alt_hosts: vec![format!("acme.{h}"), format!("b.acme.{h}"), format!("www.{h}")], ..by_hand("b", 30) };
        out.push(Case::new("combine", vec![j(&x)]));
    }
    out
}

// ---------------------------------------------------------------- vectors

fn text_or_hex(b: &[u8]) -> Value {
    match std::str::from_utf8(b) {
        Ok(s) => json!(s),
        Err(_) => json!({ "hex": b.iter().map(|x| format!("{x:02x}")).collect::<String>() }),
    }
}

fn from_text_or_hex(v: &Value) -> Vec<u8> {
    match v {
        Value::String(s) => s.clone().into_bytes(),
        v => {
            let h = v["hex"].as_str().expect("text or hex");
            (0..h.len() / 2)
                .map(|i| u8::from_str_radix(&h[2 * i..2 * i + 2], 16).unwrap())
                .collect()
        }
    }
}

/// A line of vectors/merge.jsonl.
pub fn to_line(c: &Case, out: Option<&[u8]>) -> String {
    let mut v = json!({
        "op": c.op,
        "docs": c.docs.iter().map(|d| text_or_hex(d)).collect::<Vec<_>>(),
        "out": out.map(text_or_hex),
    });
    if c.op == "stamp" {
        v["field"] = json!(c.field);
    }
    if c.op == "combine" {
        v["domains"] = json!(c.domains);
    }
    v.to_string()
}

pub fn from_line(line: &str) -> (Case, Option<Vec<u8>>) {
    let v: Value = serde_json::from_str(line).expect("a line is JSON");
    let c = Case {
        op: v["op"].as_str().unwrap().into(),
        docs: v["docs"].as_array().unwrap().iter().map(from_text_or_hex).collect(),
        field: v["field"].as_str().unwrap_or_default().into(),
        domains: v["domains"]
            .as_array()
            .into_iter()
            .flatten()
            .map(|p| (p[0].as_str().unwrap().into(), p[1].as_str().unwrap().into()))
            .collect(),
    };
    let out = (!v["out"].is_null()).then(|| from_text_or_hex(&v["out"]));
    (c, out)
}
