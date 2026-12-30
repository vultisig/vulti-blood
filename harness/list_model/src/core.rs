//! The reference: vulti-core's own `list_model` at the pin, asked what
//! vulti-ffi's `EntryIndex` and its functions without an index are asked; and
//! the frames of seam/list_model.h for each question and answer.

use crate::model::{core_item, Ask, Entry, Used};
use std::collections::HashMap;
use std::sync::Arc;
use vb_kit::{Frame, Rng};
use vulti_core::list_model::{self as list, Factor, Index, Kind, Pill, Rows, Sort, KINDS};
use vulti_core::{blob, item, passkey, sites, totp, vault};

pub fn entry(e: &Entry) -> vault::Entry {
    let mut c = vault::Entry {
        id: e.id.clone(),
        host: e.host.clone(),
        username: e.username.clone(),
        password: e.password.clone(),
        notes: e.notes.clone(),
        label: e.label.clone(),
        created_at: e.created,
        updated_at: e.updated,
        retired_at: e.retired,
        deleted: e.deleted,
        ..Default::default()
    };
    if e.totp {
        c.totp = Some(totp::parse_otpauth("otpauth://totp/Shop:bob?secret=JBSWY3DPEHPK3PXP&issuer=Shop").unwrap());
    }
    c.second_factor = e.second.as_ref().map(|(m, d)| vault::SecondFactor { method: m.clone(), detail: d.clone() });
    c.file = e.file.as_ref().map(|f| blob::FileRef { label: f.label.clone(), name: f.name.clone(), folder: f.folder.clone(), ..Default::default() });
    c.item = e.item.as_ref().map(core_item);
    c.passkey = e.passkey.as_ref().map(|rp| passkey::Passkey {
        rp_id: rp.clone(),
        credential_id: vec![1; 16],
        user_handle: vec![2; 8],
        user_name: e.username.clone(),
        user_display_name: String::new(),
        private_key: vec![3; 32],
        created_at: 1,
    });
    c
}

/// One state of a vault: the core's index of it, and the port's LIST.
pub struct List {
    pub index: Index,
    pub frame: Vec<u8>,
    pub rows: usize,
}

pub type Words = HashMap<String, String>;

impl List {
    pub fn of(v: &[Entry], words: &Words) -> List {
        let v: Vec<vault::Entry> = v.iter().map(entry).collect();
        List { frame: frame(&v, words), rows: v.len(), index: Index::new(Arc::new(Rows::of(&v)), words) }
    }
}

/// LIST: what `Rows::of` reads of the entries, which it keeps to itself.
pub fn frame(entries: &[vault::Entry], words: &Words) -> Vec<u8> {
    let at: HashMap<&str, usize> = entries.iter().enumerate().map(|(i, e)| (e.id.as_str(), i)).collect();
    let with: HashMap<usize, u32> = passkey::folds(entries).iter().map(|f| (at[f.passkey.as_str()], at[f.login.as_str()] as u32)).collect();
    let mut f = Frame::new();
    f.count(entries.len() as u32);
    for (i, e) in entries.iter().enumerate() {
        let flags = [!e.password.is_empty(), e.totp.is_some(), e.deleted, e.second_factor.is_some(), e.file.is_some(), e.item.is_some(), with.contains_key(&i)];
        f.u8(flags.iter().enumerate().fold(0, |b, (n, on)| b | (*on as u8) << n));
        f.u64(e.created_at).u64(e.updated_at).u64(e.retired_at);
        f.str(&e.id).str(&e.host).str(&sites::site_of_login(&e.host).unwrap_or_default()).str(&e.username).str(&e.label);
        if let Some(s) = &e.second_factor {
            f.str(&s.method).str(&s.detail);
        }
        if let Some(x) = &e.file {
            f.str(&x.label).str(&x.name).str(&x.folder);
        }
        if let Some(i) = &e.item {
            let kind = item::kind(&i.kind);
            let shown = i.display_title();
            let word = i.title.trim().is_empty() && kind.is_none_or(|k| shown == k.name || k.types.contains(&shown.as_str()));
            f.str(kind.map_or(i.kind.as_str(), |k| k.group)).u8((i.kind == "note") as u8);
            f.str(&i.title).str(&shown).u8(word as u8).str(&i.folder).str(&i.search_text()).str(&e.notes);
        }
        if let Some(l) = with.get(&i) {
            f.u32(*l);
        }
    }
    let mut words: Vec<_> = words.iter().collect();
    words.sort();
    f.count(words.len() as u32);
    for (a, b) in words {
        f.str(a).str(b);
    }
    f.into_vec()
}

/// A question. Those before `FoldersInOrder` are of a list.
#[derive(Clone, Debug)]
pub enum Q {
    View { query: String, sort: usize, kind: usize, factor: Option<Factor>, pill: usize, used: Used, only: Option<Vec<String>> },
    Factors { only: Option<Vec<String>> },
    Site { host: String, used: Used },
    Pick { ids: Vec<String> },
    Passkeys,
    Folders { extra: Vec<String> },
    FilesIn { folder: String },
    CountIn { folder: String },
    FilesFound { query: String },
    Moved { from: String, to: String },
    FoldersInOrder { paths: Vec<String> },
    FoldersInside { folder: String, paths: Vec<String> },
    FolderMoved { path: String, from: String, to: String },
    FolderNamed { parent: String, name: String, taken: Vec<String>, same: Option<String> },
    FileType { name: String },
    FileSize { bytes: u64, point: String },
    TitleLetter { title: String },
}

/// What a function of the seam is given.
#[derive(Clone, Debug, PartialEq)]
pub enum Arg {
    /// The LIST of the state asked about.
    List,
    Bytes(Vec<u8>),
    Number(u64),
}

fn texts(v: &[String]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    v.iter().for_each(|s| {
        f.str(s);
    });
    f.into_vec()
}

fn numbers(f: &mut Frame, v: &[u32]) {
    f.count(v.len() as u32);
    v.iter().for_each(|i| {
        f.u32(*i);
    });
}

fn rows(v: &[u32]) -> Vec<u8> {
    let mut f = Frame::new();
    numbers(&mut f, v);
    f.into_vec()
}

fn put_used(f: &mut Frame, u: &Used) {
    f.count(u.len() as u32);
    for (id, at) in u {
        f.str(id).u64(*at);
    }
}

fn put_factor(f: &mut Frame, x: &Factor) {
    match x {
        Factor::Vulti => f.u8(0),
        Factor::Email(a) => f.u8(1).str(a),
        Factor::Number(n) => f.u8(2).str(n),
        Factor::Other => f.u8(3),
        Factor::None => f.u8(4),
    };
}

/// ONLY, by what `pick` gives for the ids: found here by the entries' own ids.
fn only(ids: &Option<Vec<String>>, v: &[Entry]) -> Vec<u8> {
    let mut f = Frame::new();
    let Some(ids) = ids else { return vec![0] };
    f.u8(1);
    numbers(&mut f, &(0..v.len() as u32).filter(|i| ids.contains(&v[*i as usize].id)).collect::<Vec<_>>());
    f.into_vec()
}

pub const OPS: [&str; 17] = [
    "view", "factors", "site", "pick", "passkeys", "folders", "files_in", "count_in", "files_found", "moved", "folders_in_order", "folders_inside", "folder_moved",
    "folder_named", "file_type", "file_size", "title_letter",
];

impl Q {
    pub fn op(&self) -> &'static str {
        OPS[match self {
            Q::View { .. } => 0,
            Q::Factors { .. } => 1,
            Q::Site { .. } => 2,
            Q::Pick { .. } => 3,
            Q::Passkeys => 4,
            Q::Folders { .. } => 5,
            Q::FilesIn { .. } => 6,
            Q::CountIn { .. } => 7,
            Q::FilesFound { .. } => 8,
            Q::Moved { .. } => 9,
            Q::FoldersInOrder { .. } => 10,
            Q::FoldersInside { .. } => 11,
            Q::FolderMoved { .. } => 12,
            Q::FolderNamed { .. } => 13,
            Q::FileType { .. } => 14,
            Q::FileSize { .. } => 15,
            Q::TitleLetter { .. } => 16,
        }]
    }

    /// What the port is given: `v`, the entries the list is of.
    pub fn args(&self, v: &[Entry]) -> Vec<Arg> {
        let s = |s: &String| Arg::Bytes(s.clone().into_bytes());
        let b = Arg::Bytes;
        match self {
            Q::View { query, sort, kind, factor, pill, used, only: ids } => {
                let mut f = Frame::new();
                f.str(query).u8(*sort as u8).u8(*kind as u8).u8(factor.is_some() as u8);
                if let Some(x) = factor {
                    put_factor(&mut f, x);
                }
                f.u8(*pill as u8);
                put_used(&mut f, used);
                vec![Arg::List, b(f.into_vec()), b(only(ids, v))]
            }
            Q::Factors { only: ids } => vec![Arg::List, b(only(ids, v))],
            Q::Site { host, used } => {
                let mut f = Frame::new();
                put_used(&mut f, used);
                vec![Arg::List, s(host), s(&sites::site_of_login(host).unwrap_or_default()), b(f.into_vec())]
            }
            Q::Pick { ids } => vec![Arg::List, b(texts(ids))],
            Q::Passkeys => vec![Arg::List],
            Q::Folders { extra } => vec![Arg::List, b(texts(extra))],
            Q::FilesIn { folder } | Q::CountIn { folder } => vec![Arg::List, s(folder)],
            Q::FilesFound { query } => vec![Arg::List, s(query)],
            Q::Moved { from, to } => vec![Arg::List, s(from), s(to)],
            Q::FoldersInOrder { paths } => vec![b(texts(paths))],
            Q::FoldersInside { folder, paths } => vec![s(folder), b(texts(paths))],
            Q::FolderMoved { path, from, to } => vec![s(path), s(from), s(to)],
            Q::FolderNamed { parent, name, taken, same } => vec![s(parent), s(name), b(texts(taken)), s(&same.clone().unwrap_or_default())],
            Q::FileType { name } => vec![s(name)],
            Q::FileSize { bytes, point } => vec![Arg::Number(*bytes), s(point)],
            Q::TitleLetter { title } => vec![s(title)],
        }
    }

    /// The core's answer, as the seam frames it.
    pub fn answer(&self, l: &List) -> Vec<u8> {
        let ix = &l.index;
        let text = |s: String| {
            let mut f = Frame::new();
            f.str(&s);
            f.into_vec()
        };
        match self {
            Q::View { query, sort, kind, factor, pill, used, only } => {
                let pill = [None, Some(Pill::All), Some(Pill::Shared), Some(Pill::Decoy)][*pill];
                let sort = [Sort::Name, Sort::Newest, Sort::Changed, Sort::Label, Sort::Username, Sort::Retired][*sort];
                let only = only.as_ref().map(|o| ix.pick(o));
                let v = ix.view(&list::Ask { query, sort, kind: KINDS[*kind], factor: factor.clone(), pill, used }, only.as_ref());
                let mut f = Frame::new();
                numbers(&mut f, &v.rows);
                numbers(&mut f, &v.recent);
                f.u8(v.long as u8).count(v.sections.len() as u32);
                for (l, n) in &v.sections {
                    f.u8(*l).u32(*n);
                }
                numbers(&mut f, &v.lines);
                f.count(v.sites.len() as u32);
                for s in &v.sites {
                    f.u32(s.line).str(&s.shown);
                    numbers(&mut f, &s.logins);
                }
                f.count(v.groups.len() as u32);
                for g in &v.groups {
                    f.str(&g.key).str(&g.name).u32(g.count);
                }
                numbers(&mut f, &v.counts);
                f.count(v.held.len() as u32);
                v.held.iter().for_each(|h| {
                    f.u8(*h as u8);
                });
                let kind: Kind = v.kind.expect("a view says its kind");
                f.u8(v.filter as u8).u8(KINDS.iter().position(|k| *k == kind).unwrap() as u8).u8(v.retired as u8);
                f.into_vec()
            }
            Q::Factors { only } => {
                let only = only.as_ref().map(|o| ix.pick(o));
                let all = ix.factors(only.as_ref());
                let mut f = Frame::new();
                f.count(all.len() as u32);
                for (x, shown, n) in &all {
                    put_factor(&mut f, x);
                    f.str(shown).u32(*n);
                }
                f.into_vec()
            }
            Q::Site { host, used } => rows(&ix.site(host, used)),
            Q::Pick { ids } => {
                // `Pick` does not say its rows: a view of everything in it does.
                let ask = list::Ask { query: "", sort: Sort::Name, kind: Kind::All, factor: None, pill: None, used: &[] };
                let mut v = ix.view(&ask, Some(&ix.pick(ids))).rows;
                v.sort();
                rows(&v)
            }
            Q::Passkeys => {
                let mut f = Frame::new();
                let all = ix.passkeys();
                f.count(all.len() as u32);
                for (p, l) in all {
                    f.u32(p).u32(l);
                }
                f.into_vec()
            }
            Q::Folders { extra } => texts(&ix.folders(extra)),
            Q::FilesIn { folder } => rows(&ix.files_in(folder)),
            Q::CountIn { folder } => ix.count_in(folder).to_le_bytes().to_vec(),
            Q::FilesFound { query } => rows(&ix.files_found(query)),
            Q::Moved { from, to } => {
                let mut f = Frame::new();
                let all = ix.moved(from, to);
                f.count(all.len() as u32);
                for (i, folder) in &all {
                    f.u32(*i).str(folder);
                }
                f.into_vec()
            }
            Q::FoldersInOrder { paths } => texts(&list::folders_in_order(paths.clone())),
            Q::FoldersInside { folder, paths } => texts(&list::folders_inside(folder, paths.clone())),
            Q::FolderMoved { path, from, to } => text(list::folder_moved(path, from, to)),
            Q::FolderNamed { parent, name, taken, same } => {
                let mut f = Frame::new();
                match list::folder_named(parent, name, taken, same.as_deref()) {
                    Some(p) => f.u8(1).str(&p),
                    None => f.u8(0),
                };
                f.into_vec()
            }
            Q::FileType { name } => text(list::file_type(name)),
            Q::FileSize { bytes, point } => text(list::file_size(*bytes, point)),
            Q::TitleLetter { title } => vec![list::letter(title)],
        }
    }
}

// --------------------------------------------------------- the questions

/// What the older generators have none of: logins' passkeys, two entries with
/// one id, items without a title, and the words an app shows for them.
pub fn dress(r: &mut Rng, v: &mut Vec<Entry>) -> Words {
    if !v.is_empty() && r.chance(1, 2) {
        for _ in 0..1 + r.below(3) {
            let of = r.pick(v).clone();
            let logins = of.file.is_none() && of.item.is_none();
            if logins && r.chance(1, 2) && !of.password.is_empty() {
                // Its passkey, as it is kept: an entry of its own.
                let p = Entry {
                    id: format!("pk{:06x}", r.below(1 << 24)),
                    password: String::new(),
                    totp: r.chance(1, 8),
                    second: if r.chance(1, 8) { of.second.clone() } else { None },
                    retired: if r.chance(1, 8) { 5 } else { 0 },
                    passkey: Some(r.pick(&[of.host.as_str(), "bank.com", "login.example.com"]).to_string()),
                    username: if r.chance(1, 4) { of.username.to_uppercase() } else { of.username.clone() },
                    ..of
                };
                let at = r.below(v.len() as u64 + 1) as usize;
                v.insert(at, p);
            } else if r.chance(1, 4) {
                let at = r.below(v.len() as u64) as usize;
                v[at].id = of.id;
            }
        }
    }
    for e in v.iter_mut() {
        if let Some(i) = e.item.as_mut().filter(|_| r.chance(1, 4)) {
            i.title = r.pick(&["", "", " ", "\u{85}", "\u{200B}", "Card"]).to_string();
            if r.chance(1, 2) {
                i.fields.clear();
            }
        }
    }
    let mut words = Words::new();
    if r.chance(1, 2) {
        for w in ["Card", "ID", "Wi-Fi", "Secure note", "Secret key", "SSH key", "future"] {
            if r.chance(2, 3) {
                words.insert(w.into(), r.pick(&["Karte", "Ärger", "", "😀 x", "\u{85}Zed", "ＩＤ", "card", "Note"]).to_string());
            }
        }
    }
    words
}

/// Vaults and questions by hand, for what chance hardly makes: each point on
/// which the port before parted from the core, and the edges beside it.
pub fn edges() -> Vec<(Vec<Entry>, Vec<Q>)> {
    let login = |id: &str, host: &str, user: &str| Entry { id: id.into(), host: host.into(), username: user.into(), password: "x".into(), ..Entry::default() };
    let to = |id: &str, method: &str, detail: &str| Entry { second: Some((method.into(), detail.into())), ..login(id, "a.com", "me") };
    let view = |query: &str, sort, pill| Q::View { query: query.into(), sort, kind: 8, factor: None, pill, used: vec![], only: None };
    let every = |pill| (0..6).map(move |sort| view("", sort, pill));
    let mut out = vec![];
    // Hosts that are none, or only without their `www.`.
    let hosts = [
        "www.::ffff:1.2.3.4", "::ffff:1.2.3.4", "www. a.b", "a.b", "www.a_b.c", "a_b.c", "www.www.a_b.c", "www.[::1].x", "www.gov.uk", "gov.uk", "www.www.gov.uk", "WWW.bank.com", "bank.com..",
        "www.1.2.3.4", "1.2.3.4", "www.127.1", "010.0.0.1", "10.0.0.1", "8.0.0.1", "256.1.1.1", "acme.okta.com", "www.acme.okta.com", "okta.com", ".hidden", "..", "", "www.", "www.\u{A0}a.b", "ΟΔΟΣ", "οδος", "οδοσ",
        "\u{2028}bank.com", "\u{200B}zoo.com",
    ];
    let v: Vec<Entry> = hosts.iter().enumerate().map(|(i, h)| login(&format!("{i:02}"), h, ["me", "you"][i % 2])).collect();
    let mut q: Vec<Q> = every(0).chain(["a.b", "www", "::", "1.2", "hidden", ".hid", "okta", "gov", "οδος", "ΟΔΟΣ", "127", "a_b"].map(|s| view(s, 0, 1))).collect();
    for h in hosts {
        q.push(Q::Site { host: h.into(), used: vec![("00".into(), 5), ("05".into(), 9), ("05".into(), 1), ("04".into(), 3), ("04".into(), 7)] });
        q.push(Q::Site { host: format!("www.{h}"), used: vec![] });
    }
    out.push((v, q));
    // Titles that start with what does not count, and files of no type.
    let starts = ["\n", "\r\n", "\u{85}", "\u{2028}", "\u{FEFF}", "\u{200B}", "\u{1C}", " ", "\u{180E}", "\0", "", "é", "e\u{301}", "Ⓐ"];
    let file = |id: String, label: String, name: &str, folder: &str| Entry { id, file: Some(crate::model::File { label, name: name.into(), folder: folder.into() }), ..Entry::default() };
    let v: Vec<Entry> = starts.iter().enumerate().map(|(i, s)| file(format!("{i}"), format!("{s}bank"), "a", "\u{200B}/ x")).collect();
    let mut q: Vec<Q> = every(0).chain(every(2)).collect();
    q.extend(starts.iter().map(|s| Q::TitleLetter { title: format!("{s}bank") }));
    q.extend(["", ".", "a", ".a", "a.", "a.b.", "..", "a.ß", "a.b c", "a.\u{149}", "é.é"].map(|n| Q::FileType { name: n.into() }));
    q.extend([0, 999, 1000, 1499, 1500, 999_499, 999_500, 1_049_999, 1_050_000, u64::MAX].map(|bytes| Q::FileSize { bytes, point: ",".into() }));
    for s in starts {
        q.push(Q::FolderMoved { path: format!("a/{s}b{s}/c"), from: "a".into(), to: format!("{s}/{s}x") });
        q.push(Q::FolderNamed { parent: "a".into(), name: format!("{s}b/c{s}"), taken: vec!["a/b-c".into()], same: None });
        q.push(Q::FolderNamed { parent: String::new(), name: s.into(), taken: vec![], same: None });
        q.push(Q::Moved { from: "\u{200B}".into(), to: format!("{s}") });
    }
    out.push((v, q));
    // The ways of a second factor: only a passkey's, a retired login's, one
    // address in other letters, one number otherwise spaced.
    let passkey = Entry { id: "p".into(), password: String::new(), passkey: Some("a.com".into()), second: None, ..login("p", "a.com", "me") };
    let q = |more: &[&str]| -> Vec<Q> {
        let mut q: Vec<Q> = vec![Q::Factors { only: None }, Q::Factors { only: Some(vec!["p".into(), "r".into(), "1".into()]) }, Q::Passkeys, view("", 0, 0), view("", 0, 1)];
        q.extend(more.iter().map(|s| view(s, 0, 0)));
        for f in [Factor::Vulti, Factor::Email("οδοσ@x".into()), Factor::Email("οδος@x".into()), Factor::Number("100".into()), Factor::Number("1234".into()), Factor::Other, Factor::None] {
            for pill in 0..4 {
                q.push(Q::View { query: String::new(), sort: 0, kind: 2, factor: Some(f.clone()), pill, used: vec![], only: None });
            }
        }
        q
    };
    out.push((vec![to("1", "email", "ΟΔΟΣ@x"), passkey.clone()], q(&[])));
    out.push((vec![to("1", "app", ""), Entry { second: Some(("sms".into(), "100".into())), ..passkey }], q(&[])));
    let retired = Entry { retired: 5, ..to("r", "email", "gone@x") };
    let v = vec![to("1", "email", " οδος@x\n"), to("2", "email", "ΟΔΟΣ@x"), retired, to("3", "sms", "\n1 00\u{200B}"), to("4", "sms", "12 34"), to("5", "sms", "+(12)-34"), to("6", "sms", "x")];
    out.push((v, q(&["1 00", "100", "1-2-3", "12-34", "1234", "123 4", "1234x", "2 3", "ΟΔΟΣ", "\u{200B}", "٣", "\0", "a\0", "me\0"])));
    out
}

/// The questions behind an older ask, and what only the core is asked.
pub fn questions(r: &mut Rng, v: &[Entry], l: &List, ask: &Ask) -> Vec<Q> {
    let ids = |r: &mut Rng| -> Vec<String> {
        let mut ids: Vec<String> = v.iter().filter(|_| r.chance(1, 2)).map(|e| e.id.clone()).collect();
        if r.chance(1, 4) {
            ids.extend(ids.first().cloned());
            ids.push(r.pick(&["", "gone", "\u{10FFFF}"]).to_string());
        }
        ids
    };
    match ask {
        Ask::View { query, sort, filter, factor, only, used } => {
            let mut only = only.clone();
            let mut used = used.clone();
            if r.chance(1, 6) {
                only = Some(ids(r));
            }
            if r.chance(1, 8) {
                // One id twice.
                used.extend(used.first().map(|u| (u.0.clone(), u.1 + 1)));
            }
            let held = l.index.factors(None);
            let factor = match factor.0 {
                _ if !held.is_empty() && r.chance(1, 2) => Some(r.pick(&held).0.clone()),
                1 => Some(Factor::Vulti),
                2 => Some(Factor::Email(factor.1.clone())),
                3 => Some(Factor::Number(factor.1.clone())),
                4 => Some(Factor::Other),
                5 => Some(Factor::None),
                _ => None,
            };
            let kind = if r.chance(1, 8) { 2 } else { *filter as usize };
            let pill = if r.chance(1, 2) { 0 } else { 1 + r.below(3) as usize };
            let view = |query: String, r: &mut Rng| Q::View { query, sort: if r.chance(1, 6) { 0 } else { *sort as usize }, kind, factor: factor.clone(), pill, used: used.clone(), only: only.clone() };
            let mut out = vec![view(query.clone(), r)];
            if r.chance(1, 8) {
                // Typed letter by letter, as the core's index is asked.
                let c: Vec<char> = query.chars().collect();
                out.extend((1..=c.len().min(12)).map(|n| view(c[..n].iter().collect(), r)));
            }
            out.push(Q::Factors { only: only.clone() });
            if r.chance(1, 4) {
                out.extend([Q::Pick { ids: ids(r) }, Q::Passkeys]);
            }
            out
        }
        Ask::Site { host, used } => {
            let host = match r.below(4) {
                0 => format!("www.{host}"),
                1 => format!("{}.", host.to_uppercase()),
                _ => host.clone(),
            };
            vec![Q::Site { host, used: used.clone() }]
        }
        Ask::Files { folder, query, extra, from, to, parent, name, same } => {
            let all = l.index.folders(extra);
            let mut paths = all.clone();
            paths.extend(extra.iter().cloned());
            paths.extend(r.chance(1, 3).then(|| format!("{folder}//{name}/")));
            let path = if all.is_empty() { folder.clone() } else { r.pick(&all).clone() };
            let to = if r.chance(1, 4) { list_above(from) } else { to.clone() };
            vec![
                Q::Folders { extra: extra.clone() },
                Q::FilesIn { folder: folder.clone() },
                Q::CountIn { folder: folder.clone() },
                Q::FilesFound { query: query.clone() },
                Q::Moved { from: from.clone(), to: to.clone() },
                Q::FoldersInOrder { paths: paths.clone() },
                Q::FoldersInside { folder: if r.chance(1, 2) { list_above(&path) } else { folder.clone() }, paths },
                Q::FolderMoved { path: path.clone(), from: if r.chance(1, 2) { list_above(&path) } else { from.clone() }, to },
                Q::FolderNamed { parent: parent.clone(), name: name.clone(), taken: all, same: same.clone() },
            ]
        }
        Ask::Used { .. } => vec![],
        Ask::Text { title, file, size, point } => {
            let bytes = if r.chance(1, 8) { r.next_u64() } else { *size };
            let point = if r.chance(1, 4) { r.pick(&[",", "", "٫"]).to_string() } else { point.clone() };
            vec![Q::TitleLetter { title: title.clone() }, Q::FileType { name: file.clone() }, Q::FileSize { bytes, point }]
        }
    }
}

fn list_above(path: &str) -> String {
    path.rfind('/').map_or(String::new(), |i| path[..i].to_owned())
}
