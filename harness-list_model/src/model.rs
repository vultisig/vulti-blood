//! Entries, asks and their frames: the seam's (what the list reads, with the
//! core's answers in it) and the reference runners' (whole entries).

use std::collections::BTreeMap;
use std::rc::Rc;
use vb_kit::{Frame, Reader};
use vulti_core::item;

#[derive(Clone, Debug, Default, PartialEq)]
pub struct File {
    pub label: String,
    pub name: String,
    pub folder: String,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Item {
    pub kind: String,
    pub title: String,
    pub folder: String,
    pub fields: BTreeMap<String, String>,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Entry {
    pub id: String,
    pub host: String,
    pub username: String,
    pub password: String,
    pub notes: String,
    pub label: String,
    pub created: u64,
    pub updated: u64,
    pub retired: u64,
    pub deleted: bool,
    pub totp: bool,
    pub second: Option<(String, String)>,
    pub file: Option<File>,
    pub item: Option<Item>,
}

pub type Used = Vec<(String, u64)>;

pub const NAME: u8 = 0;
pub const NEWEST: u8 = 1;
pub const CHANGED: u8 = 2;
pub const LABEL: u8 = 3;
pub const USERNAME: u8 = 4;
pub const RETIRED: u8 = 5;

pub const PASSWORDS: u8 = 0;
pub const FILES: u8 = 1;
pub const CODES: u8 = 2;
pub const CARDS: u8 = 3;
pub const IDS: u8 = 4;
pub const WIFI: u8 = 5;
pub const NOTES: u8 = 6;
pub const SECRETS: u8 = 7;
pub const ALL: u8 = 8;

/// The 2FA filter's own choices: 0 none chosen, 1 Vulti code, 2 an address,
/// 3 a number's digits, 4 another way, 5 no 2FA.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Factor(pub u8, pub String);

#[derive(Clone, Debug, PartialEq)]
pub enum Ask {
    View { query: String, sort: u8, filter: u8, factor: Factor, only: Option<Vec<String>>, used: Used },
    Site { host: String, used: Used },
    Files { folder: String, query: String, extra: Vec<String>, from: String, to: String, parent: String, name: String, same: Option<String> },
    Used { used: Used, id: String, at: u64, other: Used },
    Text { title: String, file: String, size: u64, point: String },
}

#[derive(Clone, Debug)]
pub struct Case {
    /// The vault's number in a run, so a runner decodes it once.
    pub vault_no: usize,
    pub vault: Rc<Vec<Entry>>,
    pub ask: Ask,
}

pub const OPS: [&str; 5] = ["view", "site", "files", "used", "text"];

fn put_used(f: &mut Frame, u: &Used) {
    f.count(u.len() as u32);
    for (id, at) in u {
        f.str(id).u64(*at);
    }
}

fn put_strs(f: &mut Frame, v: &[String]) {
    f.count(v.len() as u32);
    for s in v {
        f.str(s);
    }
}

/// The core's `normalizeHost`; "" when it refuses the host.
pub fn root_of(host: &str) -> String {
    vulti_core::quick::normalize_host(host).unwrap_or_default()
}

impl Ask {
    pub fn op(&self) -> u8 {
        match self {
            Ask::View { .. } => 0,
            Ask::Site { .. } => 1,
            Ask::Files { .. } => 2,
            Ask::Used { .. } => 3,
            Ask::Text { .. } => 4,
        }
    }

    /// The seam's frame, which the runners read too.
    pub fn frame(&self) -> Vec<u8> {
        let mut f = Frame::new();
        match self {
            Ask::View { query, sort, filter, factor, only, used } => {
                f.str(query).u8(*sort).u8(*filter).u8(factor.0).str(&factor.1);
                f.u8(only.is_some() as u8);
                put_strs(&mut f, only.as_deref().unwrap_or(&[]));
                put_used(&mut f, used);
            }
            Ask::Site { host, used } => {
                f.str(host).str(&root_of(host));
                put_used(&mut f, used);
            }
            Ask::Files { folder, query, extra, from, to, parent, name, same } => {
                f.str(folder).str(query);
                put_strs(&mut f, extra);
                f.str(from).str(to).str(parent).str(name);
                f.u8(same.is_some() as u8).str(same.as_deref().unwrap_or(""));
            }
            Ask::Used { used, id, at, other } => {
                put_used(&mut f, used);
                f.str(id).u64(*at);
                put_used(&mut f, other);
            }
            Ask::Text { title, file, size, point } => {
                f.str(title).str(file).u64(*size).str(point);
            }
        }
        f.into_vec()
    }
}

pub fn core_item(i: &Item) -> item::Item {
    // Built through its own stored form, so a field added to it cannot be missed here.
    let mut it = item::Item::default();
    it.kind = i.kind.clone();
    it.title = i.title.clone();
    it.fields = i.fields.clone();
    it.folder = i.folder.clone();
    it
}

pub fn group_of(kind: &str) -> String {
    item::kind(kind).map_or(kind, |k| k.group).to_string()
}

pub const HAS_PASSWORD: u8 = 1;
pub const HAS_TOTP: u8 = 2;
pub const DELETED: u8 = 4;
pub const HAS_SECOND: u8 = 8;
pub const IS_FILE: u8 = 16;
pub const IS_ITEM: u8 = 32;

/// The vault as the seam takes it: no password, no secret, and what the
/// core says of each entry beside it.
pub fn seam_vault(v: &[Entry]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    for e in v {
        let flags = (!e.password.is_empty()) as u8 * HAS_PASSWORD
            | e.totp as u8 * HAS_TOTP
            | e.deleted as u8 * DELETED
            | e.second.is_some() as u8 * HAS_SECOND
            | e.file.is_some() as u8 * IS_FILE
            | e.item.is_some() as u8 * IS_ITEM;
        f.u8(flags).u64(e.created).u64(e.updated).u64(e.retired);
        f.str(&e.id).str(&e.host).str(&root_of(&e.host)).str(&e.username).str(&e.notes).str(&e.label);
        if let Some((m, d)) = &e.second {
            f.str(m).str(d);
        }
        if let Some(x) = &e.file {
            f.str(&x.label).str(&x.name).str(&x.folder);
        }
        if let Some(i) = &e.item {
            let c = core_item(i);
            f.str(&i.kind).str(&group_of(&i.kind)).str(&i.title).str(&c.display_title()).str(&i.folder).str(&c.search_text());
        }
    }
    f.into_vec()
}

/// The vault as the runners take it: whole entries.
pub fn runner_vault(v: &[Entry]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    for e in v {
        f.str(&e.id).str(&e.host).str(&e.username).str(&e.password).str(&e.notes).str(&e.label);
        f.u64(e.created).u64(e.updated).u64(e.retired).u8(e.deleted as u8).u8(e.totp as u8);
        f.u8(e.second.is_some() as u8);
        if let Some((m, d)) = &e.second {
            f.str(m).str(d);
        }
        f.u8(e.file.is_some() as u8);
        if let Some(x) = &e.file {
            f.str(&x.label).str(&x.name).str(&x.folder);
        }
        f.u8(e.item.is_some() as u8);
        if let Some(i) = &e.item {
            f.str(&i.kind).str(&i.title).str(&i.folder).count(i.fields.len() as u32);
            for (k, v) in &i.fields {
                f.str(k).str(v);
            }
        }
    }
    f.into_vec()
}

// ---------------------------------------------------------------- answers

#[derive(Clone, Debug, PartialEq)]
pub enum Row {
    One(u32),
    Site(String, Vec<u32>),
}

/// Marks a part a reference does not have (it is then not compared).
pub const ABSENT: u32 = u32::MAX;

#[derive(Clone, Debug, Default, PartialEq)]
pub struct View {
    pub visible: Vec<u32>,
    pub grouped: u8,
    pub groups: Vec<(String, String, Vec<u32>)>,
    pub recent: Vec<u32>,
    pub flat: Vec<u32>,
    pub long: u8,
    pub sections: Vec<(u8, Vec<Row>)>,
    pub rows: u32,
    pub sorts: Vec<u8>,
    pub filters: Vec<u8>,
    pub filtered: u8,
    pub factors: Option<Vec<(u8, String, String)>>,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Files {
    pub folders: Vec<String>,
    pub subfolders: Vec<String>,
    pub inside: Vec<u32>,
    pub count: u32,
    pub search: Vec<u32>,
    pub targets: Vec<String>,
    pub moved: Vec<(u32, String)>,
    pub named: Option<String>,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Answer {
    View(View),
    Site(Vec<u32>),
    Files(Files),
    Used { noted: Used, merged: Option<Used>, by_recent: Vec<u32> },
    Text { letter: u8, kind: String, size: String, key: String, trimmed: String },
}

fn put_ids(f: &mut Frame, v: &[u32]) {
    f.count(v.len() as u32);
    for i in v {
        f.u32(*i);
    }
}

impl Answer {
    pub fn frame(&self) -> Vec<u8> {
        let mut f = Frame::new();
        f.u8(1);
        match self {
            Answer::View(v) => {
                put_ids(&mut f, &v.visible);
                f.u8(v.grouped).count(v.groups.len() as u32);
                for (k, n, ids) in &v.groups {
                    f.str(k).str(n);
                    put_ids(&mut f, ids);
                }
                put_ids(&mut f, &v.recent);
                put_ids(&mut f, &v.flat);
                f.u8(v.long).count(v.sections.len() as u32);
                for (l, rows) in &v.sections {
                    f.u8(*l).count(rows.len() as u32);
                    for r in rows {
                        match r {
                            Row::One(i) => {
                                f.u8(0).u32(*i);
                            }
                            Row::Site(h, ids) => {
                                f.u8(1).str(h);
                                put_ids(&mut f, ids);
                            }
                        }
                    }
                }
                f.u32(v.rows).bytes(&v.sorts).bytes(&v.filters).u8(v.filtered);
                match &v.factors {
                    None => {
                        f.u32(ABSENT);
                    }
                    Some(x) => {
                        f.count(x.len() as u32);
                        for (t, k, s) in x {
                            f.u8(*t).str(k).str(s);
                        }
                    }
                }
            }
            Answer::Site(v) => put_ids(&mut f, v),
            Answer::Files(v) => {
                put_strs(&mut f, &v.folders);
                put_strs(&mut f, &v.subfolders);
                put_ids(&mut f, &v.inside);
                f.u32(v.count);
                put_ids(&mut f, &v.search);
                put_strs(&mut f, &v.targets);
                f.count(v.moved.len() as u32);
                for (i, s) in &v.moved {
                    f.u32(*i).str(s);
                }
                f.u8(v.named.is_some() as u8).str(v.named.as_deref().unwrap_or(""));
            }
            Answer::Used { noted, merged, by_recent } => {
                put_used(&mut f, noted);
                match merged {
                    None => {
                        f.u32(ABSENT);
                    }
                    Some(m) => put_used(&mut f, m),
                }
                put_ids(&mut f, by_recent);
            }
            Answer::Text { letter, kind, size, key, trimmed } => {
                f.u8(*letter).str(kind).str(size).str(key).str(trimmed);
            }
        }
        f.into_vec()
    }

    pub fn parse(op: u8, b: &[u8]) -> Option<Answer> {
        let mut r = Reader::new(b);
        if r.u8()? != 1 {
            return None;
        }
        let a = match op {
            0 => {
                let mut v = View { visible: ids(&mut r)?, grouped: r.u8()?, ..Default::default() };
                for _ in 0..r.count()? {
                    v.groups.push((s(&mut r)?, s(&mut r)?, ids(&mut r)?));
                }
                v.recent = ids(&mut r)?;
                v.flat = ids(&mut r)?;
                v.long = r.u8()?;
                for _ in 0..r.count()? {
                    let l = r.u8()?;
                    let mut rows = vec![];
                    for _ in 0..r.count()? {
                        rows.push(if r.u8()? == 0 { Row::One(r.u32()?) } else { Row::Site(s(&mut r)?, ids(&mut r)?) });
                    }
                    v.sections.push((l, rows));
                }
                v.rows = r.u32()?;
                v.sorts = r.bytes()?.to_vec();
                v.filters = r.bytes()?.to_vec();
                v.filtered = r.u8()?;
                let n = r.u32()?;
                if n != ABSENT {
                    let mut x = vec![];
                    for _ in 0..n {
                        x.push((r.u8()?, s(&mut r)?, s(&mut r)?));
                    }
                    v.factors = Some(x);
                }
                Answer::View(v)
            }
            1 => Answer::Site(ids(&mut r)?),
            2 => {
                let mut v = Files {
                    folders: strs(&mut r)?,
                    subfolders: strs(&mut r)?,
                    inside: ids(&mut r)?,
                    count: r.u32()?,
                    search: ids(&mut r)?,
                    targets: strs(&mut r)?,
                    ..Default::default()
                };
                for _ in 0..r.count()? {
                    v.moved.push((r.u32()?, s(&mut r)?));
                }
                let some = r.u8()? == 1;
                let n = s(&mut r)?;
                v.named = some.then_some(n);
                Answer::Files(v)
            }
            3 => {
                let n = r.count()?;
                let noted = used(&mut r, n)?;
                let n = r.count()?;
                let merged = if n == ABSENT { None } else { Some(used(&mut r, n)?) };
                Answer::Used { noted, merged, by_recent: ids(&mut r)? }
            }
            _ => Answer::Text { letter: r.u8()?, kind: s(&mut r)?, size: s(&mut r)?, key: s(&mut r)?, trimmed: s(&mut r)? },
        };
        r.finished().then_some(a)
    }
}

fn s(r: &mut Reader) -> Option<String> {
    r.str().map(str::to_owned)
}
fn ids(r: &mut Reader) -> Option<Vec<u32>> {
    let n = r.count()?;
    (0..n).map(|_| r.u32()).collect()
}
fn strs(r: &mut Reader) -> Option<Vec<String>> {
    let n = r.count()?;
    (0..n).map(|_| s(r)).collect()
}
fn used(r: &mut Reader, n: u32) -> Option<Used> {
    (0..n).map(|_| Some((s(r)?, r.u64()?))).collect()
}
