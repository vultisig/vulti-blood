//! What stands behind the Blood agent's `Host`: the vault of its side, and the
//! core's own functions for sites, login pages, health, labels and codes
//! (seam/helpers_agent_desk.h).

use crate::book::{Book, Fault};
use crate::wire::{text, Fields};
use std::collections::{HashMap, VecDeque};
use vulti_core::item::{Item, NOTE, SECRET};
use vulti_core::totp::{parse_otpauth, Totp};
use vulti_core::vault::{clean_alt_hosts, clean_label, with_note_line, Entry, SecondFactor};
use vulti_core::{health, login_page, sites};

#[derive(Default)]
pub struct Core {
    pub book: Book,
    /// The vault as it was last given.
    read: Vec<Entry>,
    saves: Vec<vulti_core::agent_tools::Pending>,
    /// What the oracle drew in this op, by length in bytes: the same is given here.
    pub drawn: HashMap<usize, VecDeque<String>>,
    pub now: u64,
    pub calls: u64,
}

fn opt(v: Option<impl AsRef<[u8]>>) -> Fields {
    let ok = Fields::of("ok");
    match v {
        Some(v) => ok.add(v),
        None => ok,
    }
}

fn did(r: Result<(), Fault>) -> Fields {
    match r {
        Ok(()) => Fields::of("ok"),
        Err(Fault::Locked) => Fields::of("no").add("locked"),
        Err(Fault::Failed) => Fields::of("no").add("failed"),
    }
}

fn is_login(e: &Entry) -> bool {
    e.is_live() && e.file.is_none() && e.item.is_none() && e.passkey.is_none() && !e.host.is_empty() && !e.password.is_empty()
}

pub fn made(kind: &str, title: &str, secret: &str, notes: &str, id: &str, now: u64) -> Entry {
    let mut item = Item::default();
    let note = kind == "Secure note";
    item.kind = if note { NOTE } else { SECRET }.to_owned();
    item.title = title.to_owned();
    if !note {
        item.fields.insert("type".into(), kind.into());
        item.fields.insert("secret".into(), secret.into());
    }
    Entry {
        id: id.into(),
        notes: if note { secret } else { notes }.into(),
        created_at: now,
        updated_at: now,
        item: Some(item),
        ..Entry::default()
    }
}

/// The save a rotation makes.
pub fn proposal(id: &str, host: &str, username: &str, password: &str, quick: bool, now: u64) -> Entry {
    Entry {
        id: id.into(),
        host: host.into(),
        username: username.into(),
        password: password.into(),
        quick,
        created_at: now,
        updated_at: now,
        agent_change: true,
        ..Entry::default()
    }
}

fn totp(kind: &str, t: &str, issuer: &str, account: &str) -> Option<Totp> {
    match kind {
        "uri" => parse_otpauth(t).ok(),
        "key" => Totp::from_secret(t, issuer, account).ok(),
        _ => None,
    }
}

impl Core {
    /// The vault, as `read` and `propose` give it.
    pub fn vault(&mut self) -> Fields {
        let Some(v) = self.book.vault() else { return Fields::of("no").add("locked") };
        self.read = v.entries.iter().filter(|e| !e.deleted).cloned().collect();
        self.saves = self.book.pending();
        let mut f = Fields::of("ok").num(v.session).add(&v.name).num(self.read.len());
        for e in &self.read {
            let on = [
                (e.second_factor.is_some(), '2'), (e.login_url.is_some(), 'u'), (e.file.is_some(), 'f'), (e.item.is_some(), 'i'),
                (e.passkey.is_some(), 'k'), (!e.password.is_empty(), 'p'), (e.totp.is_some(), 'c'), (e.quick, 'q'),
            ];
            let flags: String = on.iter().filter(|(on, _)| *on).map(|(_, c)| c).collect();
            let (method, detail) = e.second_factor.as_ref().map_or(("", ""), |s| (&s.method, &s.detail));
            f = f.add(&e.id).add(&e.host).add(&e.username).add(&e.notes).add(&e.label).add(flags).add(method).add(detail);
            f = f.add(e.login_url.as_deref().unwrap_or("")).num(e.retired_at).num(e.updated_at).list(&e.alt_hosts);
        }
        f = f.num(self.saves.len());
        for p in &self.saves {
            let on = [(p.edit, 'e'), (p.retire, 'r'), (p.agent_change, 'a'), (!p.password.is_empty(), 'p')];
            let flags: String = on.iter().filter(|(on, _)| *on).map(|(_, c)| c).collect();
            f = f.add(&p.record).add(&p.host).add(&p.username).add(flags).num(p.saved_at).list(&p.matches);
        }
        f
    }

    fn entry(&self, id: &str) -> Option<&Entry> {
        self.read.iter().find(|e| e.id == id)
    }

    pub fn call(&mut self, name: &str, a: &[&[u8]]) -> Vec<u8> {
        self.calls += 1;
        let t = |i: usize| text(a[i]);
        let n = |i: usize| text(a[i]).parse::<u64>().expect("a number");
        let yes = |b: bool| opt(b.then_some("1"));
        let f = match name {
            "read" => self.vault(),
            "password" => {
                let e = self.entry(t(0)).expect("a login that was read");
                let earlier = e.password_history.iter().map(|p| &p.password);
                opt(std::iter::once(&e.password).chain(earlier).nth(n(1) as usize))
            }
            "same" => yes(self.entry(t(0)).is_some_and(|e| e.password == t(1))),
            "pending_same" => yes(self.saves.iter().any(|p| p.record == t(0) && *p.password == t(1))),
            "pending_password" => opt(self.saves.iter().find(|p| p.record == t(0)).map(|p| p.password.as_str())),
            "health" => {
                let logins: Vec<Entry> = self.read.iter().filter(|e| is_login(e)).cloned().collect();
                let report = health::analyze(&logins, n(0), &HashMap::new());
                let mut f = Fields::of("ok");
                assert_eq!(logins.len(), a.len() - 1, "the logins");
                for id in &a[1..] {
                    let id = text(id);
                    let h = report.logins.iter().find(|h| h.id == id);
                    let on = |b: bool, c| if b { c } else { "" };
                    f.push(h.map_or(String::new(), |h| [on(h.weak.is_some(), "w"), on(h.reused > 1, "r"), on(h.old, "o")].concat()));
                }
                f
            }
            "code" => opt(self.entry(t(0)).and_then(|e| e.totp.as_ref()).and_then(|c| c.code_at(n(1)).ok()).map(|c| c.0)),
            "save" => {
                let mut e = self.entry(t(0)).expect("an entry that was read").clone();
                (e.host, e.username, e.notes, e.label) = (t(1).into(), t(2).into(), t(3).into(), t(4).into());
                e.second_factor = t(5).contains('2').then(|| SecondFactor { method: t(6).into(), detail: t(7).into() });
                e.login_url = t(5).contains('u').then(|| t(8).into());
                (e.retired_at, e.updated_at) = (n(9), n(10));
                if !t(11).is_empty() {
                    e.totp = Some(totp(t(11), t(12), &e.host, &e.username).expect("a code that was asked about"));
                }
                e.alt_hosts = a[13..].iter().map(|s| text(s).to_owned()).collect();
                did(self.book.save(e))
            }
            "add" => did(self.book.save(made(t(1), t(2), t(3), t(4), t(0), n(5)))),
            "resolve" => did(self.book.resolve(t(0), a.get(1).map(|s| text(s)), self.now)),
            "random" => {
                let next = self.drawn.get_mut(&(n(0) as usize)).and_then(VecDeque::pop_front);
                Fields::of("ok").add(next.unwrap_or_else(|| format!("not drawn by the oracle {}", self.calls)))
            }
            "site" => opt(sites::site_of_login(t(0))),
            "page_site" => opt(sites::normalize_host(t(0)).ok()),
            "clean" => Fields::of("ok").add(sites::clean(t(0))),
            "typed_host" => opt(sites::typed_host(t(0))),
            "without_www" => Fields::of("ok").add(sites::without_www(t(0))),
            "login_page" => opt(login_page::normalize_login_url(t(0), t(1))),
            "change_url" => opt(health::change_password_url(t(0))),
            "alt_hosts" => {
                let all: Vec<String> = a[1..].iter().map(|s| text(s).to_owned()).collect();
                clean_alt_hosts(t(0), &all).iter().fold(Fields::of("ok"), Fields::add)
            }
            "label" => opt(clean_label(t(0))),
            "note_line" => Fields::of("ok").add(with_note_line(t(0), t(1))),
            "lower" => Fields::of("ok").add(sites::lower(t(0))),
            "is_code" => yes(totp(t(0), t(1), t(2), t(3)).is_some()),
            other => panic!("the core has no {other}"),
        };
        f.0
    }
}
