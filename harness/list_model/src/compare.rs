//! What two answers to one case differ in, and why, in words: the counts
//! behind DIFFERENCES.md.

use crate::model::*;
use crate::rule;
use std::collections::{BTreeMap, BTreeSet};

pub type Why = &'static str;

/// Why `e` is in one list and not in the other.
fn listed(e: &Entry, query: &str, sort: u8, filter: u8) -> Why {
    if filter == CODES && !e.totp && e.second.is_some() {
        return "2FA filter: a second factor kept elsewhere";
    }
    if rule::trim(query).is_empty() {
        return if !query.is_empty() {
            "query of line breaks or odd spaces"
        } else if sort == LABEL {
            "label group lost its row"
        } else {
            "filter"
        };
    }
    let q = rule::key(rule::trim(query));
    let has = |s: &str| rule::key(s).contains(&q);
    if let Some((_, d)) = &e.second {
        let n: String = q.chars().filter(char::is_ascii_digit).collect();
        let own: String = d.chars().filter(char::is_ascii_digit).collect();
        if has(d) || (n.len() >= 4 && own.contains(&n)) {
            return "search: 2FA address or number";
        }
    }
    if e.item.is_none() && has(&e.notes) {
        return "search: notes of a login or file";
    }
    "search: text matching"
}

/// What sets two texts apart where two orders first part.
fn order(a: &str, b: &str, files: bool) -> Why {
    let (p, q) = (rule::key(a), rule::key(b));
    if p == q {
        return if files { "file order: one text but for case" } else { "row order: one text but for case" };
    }
    let mark = |s: &str| s.chars().any(|c| ('\u{300}'..='\u{36f}').contains(&c));
    let at = p.chars().zip(q.chars()).position(|(x, y)| x != y);
    let (x, y) = at.map_or(('a', 'a'), |n| (p.chars().nth(n).unwrap(), q.chars().nth(n).unwrap()));
    if mark(a) || mark(b) {
        return if files { "file order: decomposed accents" } else { "row order: decomposed accents" };
    }
    if !files {
        return if x > '\u{ffff}' || y > '\u{ffff}' { "row order: characters above U+FFFF" } else { "row order: other letters" };
    }
    if x.is_ascii_digit() || y.is_ascii_digit() {
        "file order: numbers"
    } else if !x.is_ascii() || !y.is_ascii() {
        "file order: accents and other scripts"
    } else {
        "file order: spaces and punctuation"
    }
}

fn first<'a, T: PartialEq>(x: &'a [T], y: &'a [T]) -> Option<(&'a T, &'a T)> {
    x.iter().zip(y).find(|(a, b)| a != b)
}

/// The parts of an answer, each with its name.
fn parts(a: &Answer) -> Vec<(Why, String)> {
    macro_rules! p { ($($n:literal: $x:expr),* $(,)?) => { vec![$(($n, format!("{:?}", $x))),*] } }
    match a {
        Answer::View(v) => p!["rows": v.visible, "grouped": v.grouped, "groups": v.groups, "recent": v.recent, "recent first": v.flat, "long": v.long,
            "sections": v.sections, "section rows": v.rows, "sorts": v.sorts, "filters": v.filters, "filter offered": v.filtered, "2FA by kind": v.factors],
        Answer::Site(v) => p!["site page": v],
        Answer::Files(f) => p!["folders": f.folders, "subfolders": f.subfolders, "files": f.inside, "count": f.count, "found files": f.search,
            "move targets": f.targets, "moved": f.moved, "new folder": f.named],
        Answer::Used { noted, by_recent, .. } => p!["noted": noted, "by recent": by_recent],
        Answer::Text { letter, kind, size, key, trimmed } => p!["letter": letter, "file type": kind, "file size": size, "key": key, "trimmed": trimmed],
    }
}

/// The parts in which `a` and `b` are not the same.
pub fn changed(a: &Answer, b: &Answer) -> Vec<Why> {
    parts(a).iter().zip(parts(b)).filter(|(x, y)| x.1 != y.1).map(|(x, _)| x.0).collect()
}

/// The lists of an answer that are in an order.
fn orders(a: &Answer) -> Vec<Vec<String>> {
    let s = |v: &[u32]| v.iter().map(u32::to_string).collect::<Vec<_>>();
    match a {
        Answer::View(v) => vec![s(&v.visible), v.groups.iter().map(|g| g.1.clone()).collect()],
        Answer::Site(v) => vec![s(v)],
        Answer::Files(f) => vec![f.subfolders.clone(), f.targets.clone(), s(&f.inside), s(&f.search)],
        _ => vec![],
    }
}

/// Where the two apps answer alike and `port` does not: the parts of the
/// answer, and any two things the port alone has the other way round, though
/// the apps differ elsewhere in the same list.
pub fn overruled(kotlin: &Answer, swift: &Answer, port: &Answer) -> BTreeSet<Why> {
    let mut out: BTreeSet<Why> =
        parts(kotlin).iter().zip(parts(swift)).zip(parts(port)).filter(|((k, s), p)| k.1 == s.1 && k.1 != p.1).map(|((k, _), _)| k.0).collect();
    for ((k, s), p) in orders(kotlin).iter().zip(orders(swift)).zip(orders(port)) {
        let at = |l: &[String]| l.iter().enumerate().map(|(i, x)| (x.clone(), i)).collect::<BTreeMap<_, _>>();
        let (k, s) = (at(k), at(&s));
        for (i, x) in p.iter().enumerate() {
            for y in &p[i + 1..] {
                if let (Some(a), Some(b), Some(c), Some(d)) = (k.get(x), k.get(y), s.get(x), s.get(y)) {
                    if a > b && c > d {
                        out.insert("the order of two");
                    }
                }
            }
        }
    }
    out
}

pub fn why(c: &Case, a: &Answer, b: &Answer) -> BTreeSet<Why> {
    let mut out = BTreeSet::new();
    if a == b {
        return out;
    }
    let sorted = |v: &[u32]| {
        let mut v = v.to_vec();
        v.sort_unstable();
        v
    };
    match (a, b, &c.ask) {
        (Answer::View(x), Answer::View(y), Ask::View { query, sort, filter, .. }) => {
            let (p, q): (BTreeSet<u32>, BTreeSet<u32>) = (x.visible.iter().copied().collect(), y.visible.iter().copied().collect());
            // Line breaks searched for find nothing at all.
            let odd = rule::trim(query).is_empty() && query.chars().any(|c| c != ' ') && (p.is_empty() || q.is_empty());
            for i in p.symmetric_difference(&q) {
                out.insert(if odd { "query of line breaks or odd spaces" } else { listed(&c.vault[*i as usize], query, *sort, *filter) });
            }
            if p == q {
                // As shown: the headings and their rows; and the keys, which are not.
                let parts = |v: &View| v.groups.iter().map(|g| (g.1.clone(), sorted(&g.2))).collect::<Vec<_>>();
                let any = |v: &View| {
                    let mut p: Vec<_> = v.groups.iter().map(|g| sorted(&g.2)).collect();
                    p.sort();
                    p
                };
                if any(x) != any(y) {
                    out.insert("groups: rows put together or apart");
                } else if parts(x) != parts(y) {
                    out.insert("groups: their order or heading");
                } else if x.visible != y.visible {
                    let t = |i: u32| {
                        let e = &c.vault[i as usize];
                        let t = e.file.as_ref().map(|f| f.label.clone()).or(e.item.as_ref().map(|i| core_item(i).display_title()));
                        (t.unwrap_or(e.host.clone()), e.username.clone())
                    };
                    let (p, q) = first(&x.visible, &y.visible).unwrap();
                    let (p, q) = (t(*p), t(*q));
                    out.insert(if rule::key(&p.0) == rule::key(&q.0) { order(&p.1, &q.1, false) } else { order(&p.0, &q.0, false) });
                } else if x.groups != y.groups {
                    out.insert("groups: the key only (not shown)");
                }
                if x.long != y.long {
                    out.insert("query of line breaks or odd spaces");
                } else if x.sections != y.sections {
                    let letters = |v: &View| v.sections.iter().map(|s| (s.0, s.1.len())).collect::<Vec<_>>();
                    if letters(x) != letters(y) {
                        out.insert("letter sections: another letter");
                    } else if x.visible == y.visible {
                        out.insert("site row: order of its logins");
                    }
                }
            }
            if x.filtered != y.filtered {
                out.insert("filter offered for a second factor alone");
            }
            if x.sorts != y.sorts || x.filters != y.filters {
                out.insert("menu options");
            }
            if let (Some(f), Some(g)) = (&x.factors, &y.factors) {
                if f != g {
                    out.insert("2FA by kind: choices");
                }
            }
        }
        (Answer::Site(x), Answer::Site(y), _) => {
            out.insert(if sorted(x) == sorted(y) { "site page: order" } else { "site page: which logins" });
        }
        (Answer::Files(x), Answer::Files(y), _) => {
            if x.folders != y.folders || x.count != y.count || sorted(&x.inside) != sorted(&y.inside) {
                out.insert("folders: which there are");
            } else {
                for (p, q) in [(&x.subfolders, &y.subfolders), (&x.targets, &y.targets)] {
                    if let Some((p, q)) = first(p, q) {
                        out.insert(match order(p, q, true) {
                            "file order: numbers" => "folder order: numbers",
                            "file order: one text but for case" => "folder order: one text but for case",
                            "file order: accents and other scripts" => "folder order: accents and other scripts",
                            _ => "folder order: spaces and punctuation",
                        });
                    }
                }
            }
            if sorted(&x.search) != sorted(&y.search) {
                out.insert("files: search matching");
            } else {
                let label = |i: u32| {
                    let e = &c.vault[i as usize];
                    e.file.as_ref().map(|f| f.label.clone()).or(e.item.as_ref().map(|i| i.title.clone())).unwrap()
                };
                for (p, q) in [(&x.search, &y.search), (&x.inside, &y.inside)] {
                    if let Some((p, q)) = first(p, q) {
                        out.insert(order(&label(*p), &label(*q), true));
                    }
                }
            }
            if x.moved != y.moved || x.named != y.named {
                out.insert("folders: move or name");
            }
        }
        (Answer::Used { noted: p, merged: q, by_recent: r }, Answer::Used { noted: x, merged: y, by_recent: z }, _) => {
            if p != x || r != z || (q.is_some() && y.is_some() && q != y) {
                out.insert("recents");
            }
        }
        (
            Answer::Text { letter: a1, kind: a2, size: a3, key: a4, trimmed: a5 },
            Answer::Text { letter: b1, kind: b2, size: b3, key: b4, trimmed: b5 },
            _,
        ) => {
            for (d, w) in [
                (a1 != b1, "letter of a title"),
                (a2 != b2, "file type"),
                (a3 != b3, "file size words"),
                // The rule's sigma and the apps' differ by design here; only matching shows it.
                (a4 != b4, "lowercase text"),
                (a5 != b5, "trimmed text"),
            ] {
                if d {
                    out.insert(w);
                }
            }
        }
        _ => {
            out.insert("another kind of answer");
        }
    }
    out
}

/// Counts by script and reason, with the first case of each.
#[derive(Default)]
pub struct Counts {
    pub cases: BTreeMap<String, usize>,
    pub differ: BTreeMap<String, usize>,
    pub by: BTreeMap<(Why, String), usize>,
    pub first: BTreeMap<Why, String>,
}

impl Counts {
    pub fn add(&mut self, script: &str, c: &Case, a: &Answer, b: &Answer) {
        *self.cases.entry(script.into()).or_default() += 1;
        let w = why(c, a, b);
        *self.differ.entry(script.into()).or_default() += !w.is_empty() as usize;
        for x in w {
            *self.by.entry((x, script.into())).or_default() += 1;
            self.first.entry(x).or_insert_with(|| {
                let mut s = format!("{:?}", c.ask);
                if s.len() > 300 {
                    let mut n = 300;
                    while !s.is_char_boundary(n) {
                        n -= 1;
                    }
                    s.truncate(n);
                }
                s
            });
        }
    }

    pub fn total(&self) -> (usize, usize) {
        (self.cases.values().sum(), self.differ.values().sum())
    }

    pub fn report(&self, title: &str) -> String {
        let (n, d) = self.total();
        let mut s = format!("{title}: {n} cases, {d} differ\n");
        for (k, n) in &self.cases {
            s += &format!("  {k}: {} of {n}\n", self.differ[k]);
        }
        let whys: BTreeSet<Why> = self.by.keys().map(|k| k.0).collect();
        for w in whys {
            let per: Vec<String> = self.by.iter().filter(|(k, _)| k.0 == w).map(|(k, n)| format!("{} {n}", k.1)).collect();
            let sum: usize = self.by.iter().filter(|(k, _)| k.0 == w).map(|(_, n)| n).sum();
            s += &format!("  - {w}: {sum} ({})\n", per.join(", "));
        }
        s
    }
}

/// The rows two answers place differently, with their texts.
pub fn detail(c: &Case, a: &Answer, b: &Answer) -> String {
    let name = |i: u32| {
        let e = &c.vault[i as usize];
        let t = e.file.as_ref().map(|f| f.label.clone()).or(e.item.as_ref().map(|i| core_item(i).display_title())).unwrap_or(e.host.clone());
        format!("{i}:{t:?}/{:?}/l{:?}/n{:?}/2{:?}", e.username, e.label, e.notes, e.second)
    };
    let rows = |x: &[u32], y: &[u32]| {
        let gone = |x: &[u32], y: &[u32]| x.iter().filter(|i| !y.contains(i)).map(|i| name(*i)).collect::<Vec<_>>();
        let at = x.iter().zip(y).position(|(p, q)| p != q);
        let near = |v: &[u32]| at.map(|n| v[n..(n + 3).min(v.len())].iter().map(|i| name(*i)).collect::<Vec<_>>());
        format!("only a {:?}\n   only b {:?}\n   a from {:?}\n   b from {:?}", gone(x, y), gone(y, x), near(x), near(y))
    };
    let ask = match &c.ask {
        Ask::View { query, sort, filter, factor, .. } => format!("query {query:?} sort {sort} filter {filter} {factor:?}"),
        x => format!("{x:?}"),
    };
    let what = match (a, b) {
        (Answer::View(x), Answer::View(y)) => format!(
            "{}\n   groups {:?}\n          {:?}\n   sections {:?}\n            {:?}",
            rows(&x.visible, &y.visible),
            x.groups.iter().map(|g| (&g.0, &g.1, g.2.len())).collect::<Vec<_>>(),
            y.groups.iter().map(|g| (&g.0, &g.1, g.2.len())).collect::<Vec<_>>(),
            x.sections.iter().map(|g| (g.0 as char, g.1.len())).collect::<Vec<_>>(),
            y.sections.iter().map(|g| (g.0 as char, g.1.len())).collect::<Vec<_>>(),
        ),
        (Answer::Files(x), Answer::Files(y)) => format!(
            "{}\n   {:?}\n   {:?}\n   {:?} {:?}\n   {:?} {:?}",
            rows(&x.search, &y.search), x.targets, y.targets, x.moved, x.named, y.moved, y.named
        ),
        (Answer::Site(x), Answer::Site(y)) => rows(x, y),
        _ => format!("{a:?}\n   {b:?}"),
    };
    format!("== {ask}\n   {what}")
}
