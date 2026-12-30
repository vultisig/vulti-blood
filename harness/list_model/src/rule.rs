//! The defined behaviour (blood/list_model/DIFFERENCES.md, "The rule"),
//! written in Rust from that text, apart from the Blood port: what the
//! Blood answers are checked against.

use crate::model::*;
use std::cmp::{Ordering, Reverse};
use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet};
use vulti_core::vault::LABELS;

/// The text key (`Sites.fold`): each character's own lowercase, with final
/// sigma as sigma.
pub fn key(s: &str) -> String {
    s.chars().flat_map(char::to_lowercase).map(|c| if c == 'ς' { 'σ' } else { c }).collect()
}

/// `Sites.lower`: only Latin, Greek, Cyrillic, Armenian and full-width
/// letters, one by one; what tells sites apart.
fn site_key(s: &str) -> String {
    s.chars()
        .flat_map(|c| if matches!(c, '\0'..'\u{590}' | '\u{1E00}'..='\u{1FFF}' | 'Ａ'..='Ｚ') { c.to_lowercase().collect::<Vec<_>>() } else { vec![c] })
        .collect()
}

/// `Sites.trim`.
pub fn trim(s: &str) -> &str {
    s.trim_matches(|c: char| c.is_whitespace() || matches!(c, '\u{1C}'..='\u{1F}' | '\u{200B}' | '\u{FEFF}'))
}

/// Swift's `.whitespaces`.
fn trim_blank(s: &str) -> &str {
    s.trim_matches(|c: char| c == '\t' || c == '\u{200B}' || (c.is_whitespace() && !matches!(c, '\n'..='\r' | '\u{85}' | '\u{2028}' | '\u{2029}')))
}

/// Kotlin's order of strings: by UTF-16 unit.
fn units(s: &str) -> Vec<u16> {
    s.encode_utf16().collect()
}

/// Kotlin's CASE_INSENSITIVE_ORDER: each character's capital's small letter.
pub fn caseless(s: &str) -> String {
    s.chars()
        .map(|c| {
            let u = upper(c);
            if u == 'İ' { 'i' } else { u.to_lowercase().next().unwrap() }
        })
        .collect()
}

/// Of names equal but for case, the one with a small letter first is first:
/// the order of both apps.
fn small_first(a: &str, b: &str) -> Ordering {
    // "ǅ" is between "ǆ" and "Ǆ".
    let capital = |c: char| if c.to_lowercase().next() == Some(c) { 0 } else if upper(c) != c { 1 } else { 2 };
    match a.chars().zip(b.chars()).find(|(x, y)| x != y) {
        Some((x, y)) => capital(x).cmp(&capital(y)).then(x.cmp(&y)),
        None => Ordering::Equal,
    }
}

/// `Char.isDigit`: the zeros of the decimal digits up to U+FFFF.
const ZEROS: [u32; 37] = [
    0x30, 0x660, 0x6f0, 0x7c0, 0x966, 0x9e6, 0xa66, 0xae6, 0xb66, 0xbe6, 0xc66, 0xce6, 0xd66, 0xde6, 0xe50, 0xed0, 0xf20, 0x1040, 0x1090,
    0x17e0, 0x1810, 0x1946, 0x19d0, 0x1a80, 0x1a90, 0x1b50, 0x1bb0, 0x1c40, 0x1c50, 0xa620, 0xa8d0, 0xa900, 0xa9d0, 0xa9f0, 0xaa50, 0xabf0, 0xff10,
];

fn digit(c: char) -> bool {
    ZEROS.iter().any(|z| (*z..z + 10).contains(&(c as u32)))
}

/// For src/bin/tables.rs: what is written as an escape.
pub fn is_mark(c: char) -> bool {
    matches!(c as u32, 0x300..=0x36F | 0x1AB0..=0x1AFF | 0x1DC0..=0x1DFF | 0x20D0..=0x20FF)
}

/// An entry with its keys.
struct E<'a> {
    e: &'a Entry,
    at: u32,
    shown: String,
    site: String,
    title: String,
    user: String,
}

fn without_www(host: &str) -> &str {
    match host.get(..4) {
        Some(p) if p.eq_ignore_ascii_case("www.") && host[4..].contains('.') => &host[4..],
        _ => host,
    }
}

fn shown_site(host: &str) -> String {
    if host.is_empty() {
        return String::new();
    }
    let r = root_of(host);
    if r.is_empty() { without_www(host).to_string() } else { r }
}

fn title_of(e: &Entry) -> String {
    match (&e.file, &e.item) {
        (Some(f), _) => f.label.clone(),
        (_, Some(i)) => core_item(i).display_title(),
        _ => shown_site(&e.host),
    }
}

fn digits(s: &str) -> String {
    s.chars().filter(|c| digit(*c)).collect()
}

fn root_name(shown: &str) -> String {
    let r = key(shown);
    if r.contains(':') || r.chars().all(|c| c == '.' || digit(c)) {
        return r;
    }
    r.split('.').next().unwrap().to_string()
}

fn login(e: &Entry) -> bool {
    e.file.is_none() && e.item.is_none()
}

/// The filter, retired or not.
fn of_kind(e: &Entry, filter: u8) -> bool {
    match filter {
        ALL => true,
        PASSWORDS => login(e) && !(e.password.is_empty() && e.username.is_empty() && e.totp),
        FILES => e.file.is_some(),
        CODES => e.totp || (e.second.is_some() && login(e)),
        _ => {
            let want = ["card", "identity", "wifi", "note", "secret"][(filter - CARDS) as usize];
            e.item.as_ref().is_some_and(|i| group_of(&i.kind) == want)
        }
    }
}

/// An address as 2FA by kind has it: Swift's `lowercased()`.
fn address(s: &str) -> String {
    trim_blank(s).chars().flat_map(char::to_lowercase).collect()
}

fn by_factor(e: &Entry, f: &Factor) -> bool {
    let m = |want: &str| e.second.as_ref().is_some_and(|s| s.0 == want);
    let d = || &e.second.as_ref().unwrap().1;
    match f.0 {
        1 => e.totp,
        2 => m("email") && address(d()) == f.1,
        3 => m("sms") && digits(d()) == f.1,
        4 => e.second.is_some() && !m("email") && !m("sms"),
        _ => !e.totp && e.second.is_none() && of_kind(e, PASSWORDS),
    }
}

fn found(x: &E, q: &str) -> bool {
    let e = x.e;
    let has = |s: &str| key(s).contains(q);
    if let Some(f) = &e.file {
        return has(&f.label) || has(&f.name);
    }
    if let Some(i) = &e.item {
        return has(&core_item(i).search_text()) || has(&e.notes);
    }
    if root_name(&x.shown).contains(q) || (q.contains('.') && key(&x.shown).starts_with(q)) || x.user.contains(q) {
        return true;
    }
    let Some((_, d)) = &e.second else { return false };
    let n = digits(q);
    has(d) || (n.chars().count() >= 4 && q.chars().all(|c| digit(c) || " +-().".contains(c)) && digits(d).contains(&n))
}

fn name_order(a: &E, b: &E) -> Ordering {
    let by = |x: &E| [units(&x.title), units(&x.user), units(&x.e.id)];
    by(a).cmp(&by(b))
}

fn label_of(e: &Entry) -> &str {
    if login(e) { &e.label } else { "" }
}

fn label_groups<'a>(rows: &[&'a E<'a>]) -> Vec<(String, String, Vec<&'a E<'a>>)> {
    // Which labels there are, and which are one, is the core's to say.
    let mut menu = vulti_core::vault::label_menu(rows.iter().map(|r| label_of(r.e)));
    let mut by: Vec<Vec<&E>> = vec![vec![]; menu.len() + 1];
    for r in rows {
        let l = label_of(r.e);
        let own = |m: &String| !LABELS.contains(&m.as_str()) && m.to_lowercase() == l.to_lowercase();
        let at = if l.is_empty() { menu.len() } else { menu.iter().position(|m| m == l).or(menu.iter().position(own)).unwrap() };
        by[at].push(r);
    }
    menu.push(String::new());
    menu.iter()
        .zip(by)
        .filter(|(_, g)| !g.is_empty())
        .map(|(l, mut g)| {
            g.sort_by(|a, b| name_order(a, b));
            (l.to_string(), l.to_string(), g)
        })
        .collect()
}

fn username_groups<'a>(rows: &[&'a E<'a>]) -> Vec<(String, String, Vec<&'a E<'a>>)> {
    let mut by: BTreeMap<Vec<u16>, Vec<&E>> = BTreeMap::new();
    for r in rows {
        by.entry(units(&if login(r.e) { key(trim(&r.e.username)) } else { String::new() })).or_default().push(r);
    }
    let none = by.remove(&vec![]);
    let mut out: Vec<_> = by
        .into_iter()
        .map(|(k, mut g)| {
            g.sort_by(|a, b| name_order(a, b));
            let head = trim(&g[0].e.username).to_string();
            (format!("user:{}", String::from_utf16(&k).unwrap()), head, g)
        })
        .collect();
    if let Some(mut g) = none {
        g.sort_by(|a, b| name_order(a, b));
        out.push(("user:".into(), String::new(), g));
    }
    out
}

/// Swift's letter: the first character without accent, case or width.
pub fn letter(title: &str) -> u8 {
    let Some(c) = trim_blank(title).chars().next() else { return b'#' };
    let c = c as u32;
    let base = match c {
        0..=0x7F => c as u8,
        0xC0..=0x24F => LATIN[(c - 0xC0) as usize],
        0x1E00..=0x1EFF => LATIN_MORE[(c - 0x1E00) as usize],
        0x212A => b'K',
        0x212B => b'A',
        0xFB00..=0xFB04 => b'F',
        0xFB05 | 0xFB06 => b'S',
        0xFF21..=0xFF3A => (c - 0xFF21) as u8 + b'A',
        0xFF41..=0xFF5A => (c - 0xFF41) as u8 + b'A',
        _ => b'#',
    };
    if base.is_ascii_alphabetic() { base.to_ascii_uppercase() } else { b'#' }
}

include!("latin.rs");

fn groupable(e: &Entry) -> bool {
    login(e) && !e.host.is_empty()
}

fn sections(rows: &[&E]) -> Vec<(u8, Vec<Row>)> {
    let mut site: HashMap<String, Vec<&E>> = HashMap::new();
    for r in rows.iter().filter(|r| groupable(r.e)) {
        site.entry(r.site.clone()).or_default().push(r);
    }
    let mut out: BTreeMap<u8, Vec<Row>> = BTreeMap::new();
    let mut placed = HashSet::new();
    for r in rows {
        let row = match site.get(&r.site) {
            Some(same) if groupable(r.e) && same.len() > 1 => {
                if !placed.insert(r.site.clone()) {
                    continue;
                }
                let mut s = same.clone();
                s.sort_by_key(|x| (units(&x.user), units(&x.e.id)));
                Row::Site(r.shown.clone(), s.iter().map(|x| x.at).collect())
            }
            _ => Row::One(r.at),
        };
        // "#" sorts before "A".
        out.entry(letter(&title_of(r.e))).or_default().push(row);
    }
    out.into_iter().collect()
}

fn keyed(v: &[Entry]) -> Vec<E<'_>> {
    v.iter()
        .enumerate()
        .map(|(i, e)| E { e, at: i as u32, shown: shown_site(&e.host), site: site_key(&shown_site(&e.host)), title: key(&title_of(e)), user: key(&e.username) })
        .collect()
}

fn recents(used: &Used) -> HashMap<&str, u64> {
    used.iter().map(|(i, t)| (i.as_str(), *t)).collect()
}

fn factors(v: &[Entry]) -> Vec<(u8, String, String)> {
    let live: Vec<&Entry> = v.iter().filter(|e| e.retired == 0 && login(e)).collect();
    let mut out = vec![];
    if live.iter().any(|e| e.totp) {
        out.push((1, String::new(), String::new()));
    }
    let mut emails = BTreeSet::new();
    let mut numbers: BTreeMap<String, String> = BTreeMap::new();
    for e in &live {
        match &e.second {
            Some((m, d)) if m == "email" => {
                emails.insert(address(d));
            }
            Some((m, d)) if m == "sms" => {
                numbers.entry(digits(d)).or_insert_with(|| trim_blank(d).to_string());
            }
            _ => {}
        }
    }
    out.extend(emails.into_iter().map(|a| (2, a.clone(), a)));
    out.extend(numbers.into_iter().map(|(d, s)| (3, d, s)));
    for t in [4, 5] {
        if live.iter().any(|e| by_factor(e, &Factor(t, String::new()))) {
            out.push((t, String::new(), String::new()));
        }
    }
    out
}

fn view(v: &[Entry], query: &str, sort: u8, filter: u8, factor: &Factor, only: Option<&[String]>, used: &Used) -> View {
    let all = keyed(v);
    let q = key(trim(query));
    let mut m: Vec<&E> = all
        .iter()
        .filter(|x| only.is_none_or(|o| o.contains(&x.e.id)))
        .filter(|x| {
            if sort == RETIRED {
                x.e.retired != 0
            } else {
                (only.is_some() || x.e.retired == 0)
                    && if filter == CODES && factor.0 != 0 { by_factor(x.e, factor) } else { of_kind(x.e, filter) }
            }
        })
        .filter(|x| q.is_empty() || found(x, &q))
        .collect();
    let newest = |m: &mut Vec<&E>, at: fn(&Entry) -> u64| m.sort_by(|a, b| at(b.e).cmp(&at(a.e)).then(name_order(a, b)));
    let mut groups = vec![];
    match sort {
        NEWEST => newest(&mut m, |e| e.created),
        CHANGED => newest(&mut m, |e| e.updated),
        RETIRED => newest(&mut m, |e| e.retired),
        LABEL | USERNAME => {
            let g = if sort == LABEL { label_groups } else { username_groups };
            m = g(&m).into_iter().flat_map(|x| x.2).collect();
            groups = g(&m).into_iter().map(|(k, n, r)| (k, n, r.iter().map(|x| x.at).collect())).collect();
        }
        _ => m.sort_by(|a, b| name_order(a, b)),
    }
    let when = recents(used);
    let mut recent: Vec<&E> = m.iter().copied().filter(|x| when.contains_key(x.e.id.as_str())).collect();
    recent.sort_by_key(|x| (Reverse(when[x.e.id.as_str()]), units(&x.e.id)));
    recent.truncate(5);
    let first: HashSet<&str> = recent.iter().map(|x| x.e.id.as_str()).collect();
    let flat = recent.iter().chain(m.iter().filter(|x| !first.contains(x.e.id.as_str()))).map(|x| x.at).collect();
    let long = sort == NAME && q.is_empty() && only.is_none();
    let secs = if long { sections(&m) } else { vec![] };
    let live = |f: u8| v.iter().any(|e| e.retired == 0 && of_kind(e, f));
    View {
        visible: m.iter().map(|x| x.at).collect(),
        grouped: match sort {
            LABEL => 1,
            USERNAME => 2,
            _ => 0,
        },
        groups,
        recent: recent.iter().map(|x| x.at).collect(),
        flat,
        long: long as u8,
        rows: secs.iter().map(|s| s.1.len() as u32).sum(),
        sections: secs,
        sorts: (0..=RETIRED).filter(|s| *s != RETIRED || sort == RETIRED || v.iter().any(|e| e.retired != 0)).collect(),
        filters: (0..=ALL).filter(|f| !(CARDS..ALL).contains(f) || *f == filter || live(*f)).collect(),
        filtered: v.iter().any(|e| e.retired == 0 && (e.file.is_some() || e.totp || e.item.is_some())) as u8,
        factors: Some(factors(v)),
    }
}

pub fn folder_path(s: &str) -> String {
    vulti_core::blob::folder_path(s)
}

fn parent(p: &str) -> &str {
    p.rfind('/').map_or("", |i| &p[..i])
}
fn name(p: &str) -> &str {
    p.split('/').rev().find(|s| !s.is_empty()).unwrap_or("")
}
fn within(p: &str, f: &str) -> bool {
    f.is_empty() || p == f || p.strip_prefix(f).is_some_and(|r| r.starts_with('/'))
}

fn files(v: &[Entry], a: &Ask) -> Files {
    let Ask::Files { folder, query, extra, from, to, parent: up, name: named, same } = a else { unreachable!() };
    let fs: Vec<(u32, &Entry, &str, &str)> = v
        .iter()
        .enumerate()
        .filter(|(_, e)| !e.deleted)
        .filter_map(|(i, e)| match (&e.file, &e.item) {
            (Some(f), _) => Some((i as u32, e, f.folder.as_str(), f.label.as_str())),
            (_, Some(t)) if t.kind == "note" => Some((i as u32, e, t.folder.as_str(), t.title.as_str())),
            _ => None,
        })
        .collect();
    let mut all: BTreeSet<&str> = BTreeSet::new();
    for start in fs.iter().map(|f| f.2).chain(extra.iter().map(String::as_str)) {
        let mut p = start;
        while !p.is_empty() && all.insert(p) {
            p = parent(p);
        }
    }
    let sorted = |mut x: Vec<&(u32, &Entry, &str, &str)>| -> Vec<u32> {
        x.sort_by_key(|f| (caseless(f.3), units(&f.1.id)));
        x.iter().map(|f| f.0).collect()
    };
    let mut sub: Vec<&str> = all.iter().copied().filter(|p| parent(p) == folder).collect();
    sub.sort_by(|a, b| caseless(name(a)).cmp(&caseless(name(b))).then(small_first(a, b)));
    let mut targets: Vec<&str> = all.iter().copied().collect();
    targets.sort_by(|a, b| caseless(a).cmp(&caseless(b)).then(small_first(a, b)));
    targets.insert(0, "");
    let q = key(trim(query));
    let path = folder_path(&if up.is_empty() { named.replace('/', "-") } else { format!("{up}/{}", named.replace('/', "-")) });
    let ok = !path.is_empty() && parent(&path) == up && (same.as_deref() == Some(&path) || !all.contains(path.as_str()));
    Files {
        subfolders: sub.iter().map(|s| s.to_string()).collect(),
        inside: sorted(fs.iter().filter(|f| f.2 == folder).collect()),
        count: fs.iter().filter(|f| within(f.2, folder)).count() as u32,
        search: sorted(
            fs.iter()
                .filter(|f| {
                    let other = f.1.file.as_ref().map_or(&f.1.notes, |x| &x.name);
                    [f.3, other, f.2].iter().any(|s| key(s).contains(&q))
                })
                .collect(),
        ),
        targets: targets.iter().map(|s| s.to_string()).collect(),
        moved: fs
            .iter()
            .filter(|f| !from.is_empty() && within(f.2, from))
            .map(|f| (f.0, f.2, folder_path(&format!("{to}{}", &f.2[from.len()..]))))
            .filter(|(_, old, new)| old != new)
            .map(|(i, _, new)| (i, new))
            .collect(),
        named: ok.then_some(path),
        folders: all.iter().map(|s| s.to_string()).collect(),
    }
}

fn newest(m: BTreeMap<String, u64>) -> Used {
    let mut v: Used = m.into_iter().collect();
    if v.len() > 20 {
        v.sort_by_key(|x| (Reverse(x.1), units(&x.0)));
        v.truncate(20);
        v.sort();
    }
    v
}

/// Unicode's simple capital of one character. Rust has only the full
/// mapping: where that is several characters the simple one is the character
/// itself, but for the Greek letters with iota subscript (UnicodeData.txt).
fn upper(c: char) -> char {
    let mut u = c.to_uppercase();
    if let (Some(x), None) = (u.next(), u.next()) {
        return x;
    }
    let n = c as u32;
    let up = match n {
        0x1F80..=0x1FAF if n % 16 < 8 => n + 8,
        0x1FB3 | 0x1FC3 | 0x1FF3 => n + 9,
        _ => n,
    };
    char::from_u32(up).unwrap()
}

fn file_kind(n: &str) -> String {
    match n.rfind('.') {
        // An extension, and something before its dot.
        Some(i) if i > 0 && i + 1 < n.len() => n[i + 1..].to_uppercase(),
        _ => "FILE".into(),
    }
}

fn file_size(n: u64, point: &str) -> String {
    match n {
        0..=999 => format!("{n} B"),
        1000..=999_499 => format!("{} KB", (n + 500) / 1000),
        _ => {
            let t = n / 100_000 + (n % 100_000 >= 50_000) as u64;
            format!("{}{point}{} MB", t / 10, t % 10)
        }
    }
}

pub fn answer(c: &Case) -> Answer {
    let v = c.vault.as_slice();
    match &c.ask {
        Ask::View { query, sort, filter, factor, only, used } => {
            Answer::View(view(v, query, *sort, *filter, factor, only.as_deref(), used))
        }
        Ask::Site { host, used } => {
            let all = keyed(v);
            let when = recents(used);
            let site = site_key(&shown_site(host));
            let mut m: Vec<&E> = all.iter().filter(|x| groupable(x.e) && x.e.retired == 0 && x.site == site).collect();
            m.sort_by_key(|x| (Reverse(when.get(x.e.id.as_str()).copied()), units(&x.user), units(&x.e.id)));
            Answer::Site(m.iter().map(|x| x.at).collect())
        }
        a @ Ask::Files { .. } => Answer::Files(files(v, a)),
        Ask::Used { used, id, at, other } => {
            let base: BTreeMap<String, u64> = used.iter().cloned().collect();
            let mut noted = base.clone();
            noted.insert(id.clone(), *at);
            let mut merged = base;
            for (i, t) in other {
                let e = merged.entry(i.clone()).or_insert(*t);
                *e = (*e).max(*t);
            }
            let when = recents(used);
            let mut by: Vec<u32> = (0..v.len() as u32).collect();
            by.sort_by_key(|i| Reverse(when.get(v[*i as usize].id.as_str()).copied()));
            Answer::Used { noted: newest(noted), merged: Some(newest(merged)), by_recent: by }
        }
        Ask::Text { title, file, size, point } => Answer::Text {
            letter: letter(title),
            kind: file_kind(file),
            size: file_size(*size, point),
            key: key(title),
            trimmed: trim(title).to_string(),
        },
    }
}
