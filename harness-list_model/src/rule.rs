//! The defined behaviour (blood/list_model/DIFFERENCES.md, "The rule"),
//! written in Rust from that text, apart from the Blood port: what the
//! Blood answers are checked against.

use crate::model::*;
use std::cmp::{Ordering, Reverse};
use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet};
use vulti_core::vault::LABELS;

/// The text key: each character's own lowercase, with final sigma as sigma.
pub fn key(s: &str) -> String {
    s.chars().flat_map(char::to_lowercase).map(|c| if c == 'ς' { 'σ' } else { c }).collect()
}

/// An entry with its keys.
struct E<'a> {
    e: &'a Entry,
    at: u32,
    shown: String,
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
    s.chars().filter(char::is_ascii_digit).collect()
}

fn root_name(shown: &str) -> String {
    let r = key(shown);
    if r.contains(':') || r.split('.').all(|p| p.bytes().all(|b| b.is_ascii_digit())) {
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

fn by_factor(e: &Entry, f: &Factor) -> bool {
    let m = |want: &str| e.second.as_ref().is_some_and(|s| s.0 == want);
    let d = || &e.second.as_ref().unwrap().1;
    match f.0 {
        1 => e.totp,
        2 => m("email") && key(d().trim()) == f.1,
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
    has(d) || (n.len() >= 4 && q.chars().all(|c| c.is_ascii_digit() || " +-().".contains(c)) && digits(d).contains(&n))
}

fn name_order(a: &E, b: &E) -> Ordering {
    (&a.title, &a.user, &a.e.id).cmp(&(&b.title, &b.user, &b.e.id))
}

fn label_of(e: &Entry) -> &str {
    if login(e) { &e.label } else { "" }
}

fn label_groups<'a>(rows: &[&'a E<'a>]) -> Vec<(String, String, Vec<&'a E<'a>>)> {
    let mut own: Vec<&str> = vec![];
    for r in rows {
        let l = label_of(r.e);
        if !l.is_empty() && !LABELS.contains(&l) && !own.iter().any(|o| key(o) == key(l)) {
            own.push(l);
        }
    }
    own.sort_by_key(|o| key(o));
    let mut menu: Vec<&str> = LABELS[..LABELS.len() - 1].to_vec();
    menu.extend(own);
    menu.push("other");
    let mut by: Vec<Vec<&E>> = vec![vec![]; menu.len() + 1];
    for r in rows {
        let l = label_of(r.e);
        let at = if l.is_empty() { menu.len() } else { menu.iter().position(|m| key(m) == key(l)).unwrap() };
        by[at].push(r);
    }
    menu.push("");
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
    let mut by: BTreeMap<String, Vec<&E>> = BTreeMap::new();
    for r in rows {
        by.entry(if login(r.e) { key(r.e.username.trim()) } else { String::new() }).or_default().push(r);
    }
    let none = by.remove("");
    let mut out: Vec<_> = by
        .into_iter()
        .map(|(k, mut g)| {
            g.sort_by(|a, b| name_order(a, b));
            let head = g[0].e.username.trim().to_string();
            (format!("user:{k}"), head, g)
        })
        .collect();
    if let Some(mut g) = none {
        g.sort_by(|a, b| name_order(a, b));
        out.push(("user:".into(), String::new(), g));
    }
    out
}

/// The base letters of the accented Latin blocks, as DIFFERENCES.md says:
/// by compatibility decomposition, marks dropped, uppercased.
pub fn letter(title: &str) -> u8 {
    let Some(c) = title.trim().chars().next() else { return b'#' };
    let c = c as u32;
    let base = match c {
        0..=0x7F => c as u8,
        0xC0..=0x24F => LATIN[(c - 0xC0) as usize],
        0x1E00..=0x1EFF => LATIN_MORE[(c - 0x1E00) as usize],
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
        site.entry(key(&r.shown)).or_default().push(r);
    }
    let mut out: BTreeMap<u8, Vec<Row>> = BTreeMap::new();
    let mut placed = HashSet::new();
    for r in rows {
        let row = match site.get(&key(&r.shown)) {
            Some(same) if groupable(r.e) && same.len() > 1 => {
                if !placed.insert(key(&r.shown)) {
                    continue;
                }
                let mut s = same.clone();
                s.sort_by(|a, b| (&a.user, &a.e.id).cmp(&(&b.user, &b.e.id)));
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
        .map(|(i, e)| E { e, at: i as u32, shown: shown_site(&e.host), title: key(&title_of(e)), user: key(&e.username) })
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
                emails.insert(key(d.trim()));
            }
            Some((m, d)) if m == "sms" => {
                numbers.entry(digits(d)).or_insert_with(|| d.trim().to_string());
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
    let q = key(query.trim());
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
    recent.sort_by_key(|x| (Reverse(when[x.e.id.as_str()]), &x.e.id));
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
        x.sort_by_key(|f| (key(f.3), &f.1.id));
        x.iter().map(|f| f.0).collect()
    };
    let mut sub: Vec<&str> = all.iter().copied().filter(|p| parent(p) == folder).collect();
    sub.sort_by_key(|p| (key(name(p)), *p));
    let mut targets: Vec<&str> = all.iter().copied().collect();
    targets.sort_by_key(|p| (key(p), *p));
    targets.insert(0, "");
    let q = key(query.trim());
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
        v.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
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
        Some(i) if i > 0 && i + 1 < n.len() => n[i + 1..].chars().map(upper).collect(),
        _ => "FILE".into(),
    }
}

fn file_size(n: u64) -> String {
    match n {
        0..=999 => format!("{n} B"),
        1000..=999_499 => format!("{} KB", (n + 500) / 1000),
        _ => {
            let t = n / 100_000 + (n % 100_000 >= 50_000) as u64;
            format!("{}.{} MB", t / 10, t % 10)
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
            let site = key(&shown_site(host));
            let mut m: Vec<&E> = all.iter().filter(|x| groupable(x.e) && x.e.retired == 0 && key(&x.shown) == site).collect();
            m.sort_by_key(|x| (Reverse(when.get(x.e.id.as_str()).copied()), &x.user, &x.e.id));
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
        Ask::Text { title, file, size } => Answer::Text {
            letter: letter(title),
            kind: file_kind(file),
            size: file_size(*size),
            key: key(title),
            trimmed: title.trim().to_string(),
        },
    }
}
