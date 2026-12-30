//! Vaults and asks. Deterministic (vb_kit::Rng).

use crate::model::*;
use std::rc::Rc;
use vb_kit::Rng;

const SITES: &[&str] = &[
    "apple.com", "Apple.com", "www.bank.com", "bank.com", "WWW.Bank.com", "beta.foreflight.com", "foreflight.com",
    "login.bbc.co.uk", "bbc.co.uk", "9gag.com", "1password.com", "localhost", "192.168.1.1", "10.0.0.1", "::1", "[::1]",
    "www.com", "xn--mnchen-3ya.de", "github.io", "me.github.io", "amazon.co.jp", "zoo.com", "Zeta.example",
    "shop.example", "mail.example", "a.b.c.example", "jira.com", "air.com", "4chan.org", "example.com.", "-x.com", "co.uk",
];
/// Hosts the core refuses, kept as they are (an old import, another device).
const ODD_SITES: &[&str] = &[
    "école.example", "éclair.fr", "www.München.de", "ÅNGSTRÖM.se", "Почта.рф", "例え.jp", "my router", "_dmarc.x", "a..b",
    ".hidden", "١٢٣", "½.¼", "WWW.a b.c", "straße.de", "İstanbul.tr", "😀.ws", "www.", "Ａ.com",
];
const LATIN: &[&str] = &[
    "alice", "Bob", "amy", "Zed", "me@mail.example", "Me@Mail.example", " me@mail.example", "sam", "Sam", "SAM", "bob",
    "0400 111 222", "user_1", "user-2", "User 10", "user 2", "o'neil", "x", "Lease", "Passport", "Tax return", "tax return",
    "Visa", "Birth certificate", "amazon invoice", "file10", "file2", "File 1", "(old)", "#notes", "~tmp", "[a]", "a-b", "a b", "a_b",
];
const ACCENTED: &[&str] = &[
    "Élodie", "élodie", "Zoë", "zoe", "Ångström", "ångström", "Müller", "muller", "MÜLLER", "Øyvind", "Łukasz", "łukasz", "naïve", "Çelik",
    "España", "éa", "ez", "Ñandú", "Đorđe", "Æsir", "œuvre", "Þór",
];
const OTHER: &[&str] = &[
    "Иван", "иван", "Ёлка", "елка", "Ωmega", "ωmega", "Σίσυφος", "σίσυφος", "ΟΔΟΣ", "οδος", "οδοσ", "中文", "日本語", "データ", "한국어", "محمد", "علي", "שלום",
    "😀 party", "🔑", "👨‍👩‍👧 family", "👩", "👍🏽", "👍", "❤️", "❤", "🇦🇺",
];
/// Where the platforms are known to part: special casing, decomposed and full-width forms.
const HARD: &[&str] = &[
    "straße", "STRASSE", "STRAẞE", "ß", "ẞ", "İstanbul", "istanbul", "ISTANBUL", "ısı", "I", "ı", "e\u{301}clair", "éclair", "E\u{301}clair", "ＡＢＣ", "ａｂｃ", "abc",
    "ﬁle", "ſet", "K", "①", "½", "Ǆ", "\u{a0}x", "\u{2003}wide\u{2003}", "\tTab", "\u{200b}zw", "a\nb", "a\r\nb", "ﾃﾞ", "\u{1d400}", "\u{ff21}", "\u{fffd}", "µ", "ŉ",
];
const FOLDERS: &[&str] = &["", "", "", "Taxes", "Taxes/2025", "Taxes/2024", "Taxes2", "taxes", "Photos", "Photos/Trips", "Scans", "École", "Year 10", "Year 9", "a-b", "a b", "Архив", "ＡＢＣ"];
const LABELS: &[&str] = &[
    "", "", "", "finance", "work", "home", "travel", "other", "education", "Pets", "pets", "PETS", "Boat", "Someday", "someday", "Kids", "Élan", "élan",
];
const HARD_LABELS: &[&str] = &["ΟΔΟΣ", "οδος", "İx", "i\u{307}x", "ı", "i", "I", "ſ", "s", "K", "k", "ß", "ẞ", "Finance", "é", "e\u{301}", "日本"];
const KINDS: &[&str] = &["card", "identity", "wifi", "note", "secret", "ssh", "future"];

/// How far from ASCII a vault's words go.
#[derive(Clone, Copy, PartialEq, PartialOrd, Debug)]
pub enum Script {
    Ascii,
    Latin,
    World,
    Hard,
}

pub const SCRIPTS: [Script; 4] = [Script::Ascii, Script::Latin, Script::World, Script::Hard];

fn word(r: &mut Rng, s: Script) -> String {
    let n = if s == Script::Ascii { 1 } else { r.below(s as u64 + 1) + 1 };
    let from = match n {
        1 => LATIN,
        2 => ACCENTED,
        3 => OTHER,
        _ => HARD,
    };
    let w = r.pick(from).to_string();
    match r.below(12) {
        0 => format!("{w} {}", r.below(30)),
        1 => format!("{w} {}", r.pick(from)),
        2 => w.to_lowercase(),
        3 => w.to_uppercase(),
        _ => w,
    }
}

fn maybe(r: &mut Rng, s: Script) -> String {
    if r.chance(1, 6) { String::new() } else { word(r, s) }
}

fn second(r: &mut Rng) -> (String, String) {
    let p = |x: &str| x.to_string();
    match r.below(6) {
        0 => (p("sms"), p(r.pick(&["+1 555 0100", "+1 (555) 0100", "15550100", "0400 111 222", ""]))),
        1 => (p("email"), p(r.pick(&["Me@mail.example", " me@mail.example ", "bob@x.example", ""]))),
        2 => (p("app"), p("Authenticator")),
        3 => (p("key"), p("YubiKey on keychain 5550")),
        4 => (p("other"), String::new()),
        _ => (p("sms"), p("+61 400 111 222")),
    }
}

pub fn entry(r: &mut Rng, n: usize, s: Script, crowd: u64) -> Entry {
    let mut e = Entry {
        id: format!("{:08x}{n:04x}", r.next_u64() as u32),
        created: 1_700_000_000 + r.below(40),
        updated: 1_700_000_000 + r.below(60),
        ..Default::default()
    };
    match r.below(10) {
        0 | 1 => {
            let label = word(r, s);
            let ext = *r.pick(&[".pdf", ".PDF", ".txt", "", ".tar.gz"]);
            e.file = Some(File { name: format!("{}{ext}", if r.chance(1, 2) { label.clone() } else { word(r, s) }), label, folder: folder(r, s) });
            e.notes = maybe(r, s);
        }
        2 | 3 => {
            let kind = r.pick(KINDS).to_string();
            let mut fields = std::collections::BTreeMap::new();
            for k in ["issuer", "number", "network", "name", "ssid", "password", "public", "type", "public_key", "country"] {
                if r.chance(1, 4) {
                    fields.insert(k.to_string(), word(r, s));
                }
            }
            let folder = if kind == "note" { folder(r, s) } else { String::new() };
            e.item = Some(Item { kind, title: maybe(r, s), folder, fields });
            e.notes = maybe(r, s);
        }
        _ => {
            e.host = if r.chance(1, 20) {
                String::new()
            } else if s >= Script::Latin && r.chance(1, 5) {
                r.pick(ODD_SITES).to_string()
            } else if r.chance(crowd, 10) {
                format!("{}site{}.com", r.pick(&["", "www.", "Login."]), r.below(4000))
            } else {
                r.pick(SITES).to_string()
            };
            e.username = maybe(r, s);
            e.password = if r.chance(5, 6) { "secret-word".into() } else { String::new() };
            e.notes = if r.chance(1, 3) { word(r, s) } else { String::new() };
            e.label = if s == Script::Hard && r.chance(1, 3) { r.pick(HARD_LABELS) } else { r.pick(LABELS) }.to_string();
            if s == Script::Ascii && !e.label.is_ascii() {
                e.label.clear();
            }
            e.second = r.chance(1, 6).then(|| second(r));
            e.totp = r.chance(1, 5);
            if r.chance(1, 9) {
                e.retired = 1_700_000_000 + r.below(20);
            }
        }
    }
    // The model never sees most deleted entries; the file tree checks for them itself.
    e.deleted = r.chance(1, 25);
    e
}

fn folder(r: &mut Rng, s: Script) -> String {
    let f = *r.pick(FOLDERS);
    if s == Script::Ascii && !f.is_ascii() { String::new() } else { f.to_string() }
}

pub fn vault(r: &mut Rng, n: usize, s: Script) -> Vec<Entry> {
    let crowd = if n > 200 { 8 } else { 2 };
    (0..n).map(|i| entry(r, i, s, crowd)).collect()
}

/// A query: often part of something the vault holds.
fn query(r: &mut Rng, v: &[Entry], s: Script) -> String {
    if v.is_empty() || r.chance(1, 4) {
        return match r.below(8) {
            0 => "zzz-nothing".into(),
            1 => r.pick(&["0100", "555 0100", "+1 (555)", "15550100", "400-111", "5550", "010"]).to_string(),
            2 => r.pick(&["  ", " bank ", "\tbob", "me@", ".com", "foreflight.com", "bank.c", "beta", "com", "card", "wi-fi", "secure note", "."]).to_string(),
            3 => "\n".into(),
            _ => word(r, s),
        };
    }
    let e = r.pick(v);
    let from = match (&e.file, &e.item) {
        (Some(f), _) => r.pick(&[&f.label, &f.name, &e.notes]).to_string(),
        (_, Some(i)) => r.pick(&[&i.title, &e.notes, &i.kind]).to_string(),
        _ => r.pick(&[&e.host, &e.username, &e.username, &e.notes, &e.label]).to_string(),
    };
    let c: Vec<char> = from.chars().collect();
    let (a, b) = match r.below(4) {
        0 => (0, c.len()),
        1 => (0, r.below(c.len() as u64 + 1) as usize),
        _ => {
            let a = r.below(c.len() as u64 + 1) as usize;
            (a, a + r.below((c.len() - a) as u64 + 1) as usize)
        }
    };
    let q: String = c[a..b].iter().collect();
    let q = match r.below(5) {
        0 => q.to_uppercase(),
        1 => q.to_lowercase(),
        // Other accents: é as e and a combining mark, or with none.
        2 if s >= Script::Hard => q.replace('é', "e\u{301}"),
        3 if s >= Script::Latin => q.replace(['é', 'É'], "e").replace('ü', "u"),
        _ => q,
    };
    if s == Script::Ascii && !q.is_ascii() { String::new() } else { q }
}

fn used(r: &mut Rng, v: &[Entry]) -> Used {
    if r.chance(1, 4) {
        return vec![];
    }
    let mut out = Used::new();
    for _ in 0..r.below(25) {
        let id = if v.is_empty() || r.chance(1, 5) { format!("gone{}", r.below(30)) } else { r.pick(v).id.clone() };
        if out.iter().all(|u| u.0 != id) {
            out.push((id, 1_700_000_000 + r.below(30)));
        }
    }
    out
}

pub fn ask(r: &mut Rng, v: &[Entry], s: Script) -> Ask {
    match r.below(12) {
        0 => {
            let host = if v.is_empty() { "bank.com".into() } else { r.pick(v).host.clone() };
            Ask::Site { host, used: used(r, v) }
        }
        1 | 2 => {
            let mut extra: Vec<String> = (0..r.below(4)).map(|_| folder(r, s)).collect();
            if r.below(3) == 0 {
                // The same names in other cases: what only a tie decides.
                let word: String = (0..2 + r.below(5)).map(|_| (b'a' + r.below(26) as u8) as char).collect();
                extra.extend((0..3).map(|k| word.char_indices().map(|(i, c)| if i + 1 == k { c.to_ascii_uppercase() } else { c }).collect()));
            }
            let from = folder(r, s);
            let to = r.pick(&["", "Tax", "Photos/New", " Taxes / ", "Moved"]).to_string();
            let name = if r.chance(1, 4) { r.pick(&["a/b", "  ", " 2026 ", "..", "2025"]).to_string() } else { folder(r, s) };
            let same = r.chance(1, 3).then(|| folder(r, s));
            Ask::Files { folder: folder(r, s), query: query(r, v, s), extra, from, to, parent: folder(r, s), name, same }
        }
        3 => Ask::Used { used: used(r, v), id: format!("gone{}", r.below(30)), at: 1_700_000_000 + r.below(40), other: used(r, v) },
        4 => {
            let size = match r.below(5) {
                0 => r.below(1100),
                1 => 995_000 + r.below(10_000),
                2 => r.below(20_000_000),
                3 => r.below(200) * 50_000,
                _ => r.below(2_000_000),
            };
            let ext = *r.pick(&["", ".pdf", ".Txt", ".", ".tar.gz", ".a b"]);
            Ask::Text { title: word(r, s), file: format!("{}{ext}", maybe(r, s)), size, point: ".".into() }
        }
        _ => {
            let sort = r.below(6) as u8;
            let filter = if r.chance(1, 2) { ALL } else { r.below(9) as u8 };
            let factor = match r.below(6) {
                _ if filter != CODES => Factor::default(),
                0 => Factor(1, String::new()),
                1 => Factor(2, "me@mail.example".into()),
                2 => Factor(3, "15550100".into()),
                3 => Factor(4, String::new()),
                4 => Factor(5, String::new()),
                _ => Factor::default(),
            };
            let query = if r.chance(2, 5) { String::new() } else { query(r, v, s) };
            let only = r.chance(1, 6).then(|| v.iter().filter(|_| r.chance(1, 2)).map(|e| e.id.clone()).collect());
            Ask::View { query, sort, filter, factor, only, used: used(r, v) }
        }
    }
}

/// `vaults` vaults, a script each in turn, `asks` asks of each.
pub fn cases(seed: u64, vaults: usize, asks: usize, size: impl Fn(&mut Rng, usize) -> usize) -> Vec<(Script, Case)> {
    let mut r = Rng::new(seed);
    let mut out = vec![];
    for no in 0..vaults {
        let s = SCRIPTS[no % 4];
        let n = size(&mut r, no);
        let v = Rc::new(vault(&mut r, n, s));
        for _ in 0..asks {
            let ask = ask(&mut r, &v, s);
            out.push((s, Case { vault_no: no, vault: v.clone(), ask }));
        }
    }
    out
}

/// A big vault with ASCII words mostly, as people have them, for timing.
pub fn long_vault(n: usize) -> Vec<Entry> {
    let mut r = Rng::new(5000);
    (0..n).map(|i| { let s = if r.chance(1, 10) { Script::World } else { Script::Ascii }; entry(&mut r, i, s, 8) }).collect()
}
