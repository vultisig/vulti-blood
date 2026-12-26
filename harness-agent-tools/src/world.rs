//! The core's tools over a vault in memory, by the rules of the other two
//! stand-ins (`kotlin/Session.kt`, `swift/Core.swift`).

use serde_json::{json, Value};
use std::collections::HashMap;
use vulti_core::agent_tools::{
    AfterSubmit, AgentTools, Answer, Call, Choice, Pending, Report, Step, Vault,
};
use vulti_core::sites::site_of_login;
use vulti_core::totp::Totp;
use vulti_core::vault::{clean_alt_hosts, Entry, PastPassword, SecondFactor};
use zeroize::Zeroizing;

#[derive(Clone, Default)]
pub struct Session {
    pub name: String,
    pub number: u64,
    pub entries: Vec<Entry>,
    pub waiting: Vec<Entry>,
    /// Record numbers of `waiting`.
    pub records: Vec<u64>,
    last: u64,
}

pub struct World {
    pub now: u64,
    pub tools: AgentTools,
    pub open: Option<String>,
    pub vaults: HashMap<String, Session>,
    sessions: u64,
    pub choice: Option<(Vec<String>, u32)>,
    pub yes: Option<bool>,
    pub asked: Vec<Value>,
    passwords: u64,
}

impl Session {
    /// An agent's save for a login that is not there is dropped, as the engine does.
    fn settle(&mut self) {
        let lost: Vec<bool> = self.waiting.iter().map(|p| p.agent_change && matches(self, p).is_empty()).collect();
        let (mut a, mut b) = (lost.iter(), lost.iter());
        self.waiting.retain(|_| !a.next().unwrap());
        self.records.retain(|_| !b.next().unwrap());
    }
}

/// The logins a save is for, retired ones too, as in the engine.
fn matches(s: &Session, p: &Entry) -> Vec<String> {
    let site = site_of_login(&p.host);
    let user = p.edit_of.as_ref().unwrap_or(&p.username);
    let there = s.entries.iter().filter(|e| {
        !e.deleted && e.item.is_none() && e.file.is_none() && e.passkey.is_none()
            && site.is_some() && site_of_login(&e.host) == site && e.username == *user
    });
    there.map(|e| e.id.clone()).collect()
}

pub fn text<'a>(o: &'a Value, k: &str) -> &'a str {
    o[k].as_str().unwrap_or("")
}

fn texts(o: &Value) -> Vec<String> {
    o.as_array().into_iter().flatten().filter_map(|v| v.as_str().map(str::to_owned)).collect()
}

pub fn entry(o: &Value) -> Entry {
    let n = |k: &str| o[k].as_u64().unwrap_or(0);
    let mut e = Entry {
        id: text(o, "id").into(),
        host: text(o, "host").into(),
        username: text(o, "username").into(),
        password: text(o, "password").into(),
        notes: text(o, "notes").into(),
        quick: o["quick"] == true,
        created_at: n("created"),
        updated_at: n("updated"),
        deleted: o["deleted"] == true,
        password_history: texts(&o["history"]).into_iter().enumerate().map(|(i, password)| PastPassword { password, replaced_at: 100 - i as u64 }).collect(),
        // Only on what is proposed: an edit of the login named so, one that keeps its password, an agent's new password.
        edit_of: o["edit"].as_str().map(str::to_owned),
        keeps_password: o["keeps"] == true,
        agent_change: o["agent"] == true,
        login_url: o["page"].as_str().map(str::to_owned),
        retired_at: n("retired"),
        label: text(o, "label").into(),
        alt_hosts: clean_alt_hosts(text(o, "host"), &texts(&o["alts"])),
        ..Entry::default()
    };
    if !text(o, "totp").is_empty() {
        e.totp = Some(Totp::from_secret(text(o, "totp"), "i", "a").unwrap());
    }
    if let [m, d] = &texts(&o["second"])[..] {
        e.second_factor = Some(SecondFactor { method: m.clone(), detail: d.clone() });
    }
    if !text(o, "item").is_empty() {
        let mut item = vulti_core::item::Item::default();
        item.kind = text(o, "item").into();
        item.title = "t".into();
        e.item = Some(item);
    }
    if o["passkey"] == true {
        e.passkey = Some(vulti_core::passkey::Passkey { rp_id: "x.example".into(), credential_id: vec![0], user_handle: vec![0], user_name: "u".into(), user_display_name: String::new(), private_key: vec![0], created_at: 0 });
    }
    e
}

fn shown(e: &Entry) -> Value {
    json!({"id": e.id, "host": e.host, "username": e.username, "password": e.password, "notes": e.notes, "quick": e.quick,
        "updated": e.updated_at, "retired": e.retired_at, "totp": e.totp.as_ref().map(|t| json!([t.secret, t.issuer, t.account])),
        "history": e.password_history.iter().map(|p| &p.password).collect::<Vec<_>>(), "page": e.login_url,
        "second": e.second_factor.as_ref().map(|s| json!([s.method, s.detail])), "label": e.label, "alts": e.alt_hosts,
        "item": e.item.as_ref().map(|i| json!({"kind": i.kind, "title": i.title, "fields": i.fields}))})
}

fn unhex(s: &str) -> Vec<u8> {
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

impl World {
    pub fn new(now: u64) -> Self {
        Self {
            now,
            tools: AgentTools::new("0"),
            open: None,
            vaults: HashMap::new(),
            sessions: 0,
            choice: None,
            yes: None,
            asked: Vec::new(),
            passwords: 0,
        }
    }

    pub fn session(&mut self) -> Option<&mut Session> {
        self.vaults.get_mut(self.open.as_ref()?)
    }

    fn vault(&mut self) -> Answer {
        let Some(s) = self.session() else {
            return Answer::Locked;
        };
        let pending = s.waiting.iter().zip(&s.records).map(|(p, n)| Pending {
            record: format!("record-{n}"),
            host: p.host.clone(),
            username: p.username.clone(),
            password: Zeroizing::new(p.password.clone()),
            edit: p.edit_of.is_some(),
            keeps_password: p.keeps_password,
            saved_at: p.updated_at,
            matches: matches(s, p),
            retire: false,
            agent_change: p.agent_change,
        });
        Answer::Vault(Vault::new(s.number, s.name.clone().into_bytes(), s.entries.clone(), pending.collect()))
    }

    fn save(&mut self, e: Entry) {
        if let Some(s) = self.session() {
            match s.entries.iter_mut().find(|x| x.id == e.id) {
                Some(there) => *there = e,
                None => s.entries.push(e),
            }
            s.settle();
        }
    }

    fn propose(&mut self, e: Entry) {
        if let Some(s) = self.session() {
            s.last += 1;
            s.records.push(s.last);
            s.waiting.push(e);
            s.settle();
        }
    }

    pub fn resolve(&mut self, record: &str, keep: Option<&str>) {
        let now = self.now / 1000;
        let Some(s) = self.session() else { return };
        let Some(i) = s.records.iter().position(|n| format!("record-{n}") == record) else { return };
        s.records.remove(i);
        let p = s.waiting.remove(i);
        if let Some(old) = keep.and_then(|id| s.entries.iter().find(|e| e.id == id)).cloned() {
            let mut e = old.clone();
            if !p.keeps_password {
                e.password = p.password.clone();
            }
            if p.edit_of.is_some() {
                (e.host, e.username) = (p.host.clone(), p.username.clone());
            }
            e.updated_at = now.max(old.updated_at + 1);
            e.carry_password_history(&old, now);
            self.save(e);
        }
    }

    /// Does the steps of a call; the last one.
    pub fn run(&mut self, mut call: Call) -> Step {
        let mut answer = Answer::Done;
        loop {
            answer = match call.next(answer, self.now) {
                Step::Read => self.vault(),
                Step::Ask(ask) => {
                    let logins: Vec<Value> = ask.logins.iter().map(login).collect();
                    let mut suggested = ask.suggested.clone();
                    suggested.sort();
                    self.asked.push(json!({"reason": ask.reason, "logins": logins, "suggested": suggested}));
                    Answer::Choice(self.choice.clone().map(|(ids, minutes)| Choice { ids, minutes }))
                }
                #[cfg(not(feature = "base"))]
                Step::Confirm(n) => {
                    self.asked.push(json!({"login": n.username, "from": n.old_site, "to": n.new_site}));
                    Answer::Confirmed(self.yes)
                }
                Step::NewPassword(kind) => {
                    self.passwords += 1;
                    let n = if kind.characters { kind.length.unwrap_or(20).clamp(12, 64) as usize } else { 24 };
                    let mut p = format!("NEWPASS{}x", self.passwords);
                    while p.len() < n {
                        p.push('z');
                    }
                    Answer::Password(Zeroizing::new(p))
                }
                Step::Propose(e) => {
                    self.propose((*e).clone());
                    self.vault()
                }
                Step::Save(e) => {
                    self.save((*e).clone());
                    Answer::Done
                }
                Step::Resolve { record, keep_for } => {
                    self.resolve(&record, keep_for.as_deref());
                    Answer::Done
                }
                last => return last,
            };
        }
    }

    pub fn frame(&mut self, body: &[u8]) -> Vec<u8> {
        match self.run(self.tools.frame(body)) {
            Step::Reply(r) => r.to_vec(),
            _ => panic!("a frame ends in a reply"),
        }
    }

    /// One op; its answer.
    pub fn op(&mut self, op: &Value) -> Value {
        let mut answer = Value::Null;
        match text(op, "op") {
            "new" => *self = World::new(op["now"].as_u64().unwrap()),
            "unlock" => {
                let name = text(op, "vault").to_owned();
                if let Some(list) = op["entries"].as_array() {
                    // As in the engine, no two vaults have a record of one name.
                    let s = Session { last: if name == "B" { 1000 } else { 0 }, name: name.clone(), entries: list.iter().map(entry).collect(), ..Session::default() };
                    self.vaults.insert(name.clone(), s);
                }
                self.sessions += 1;
                let s = self.vaults.get_mut(&name).unwrap();
                s.number = self.sessions;
                // A save keeps its record over a lock, as in the engine: the tools know a rotation's by it.
                self.open = Some(name);
            }
            "lock" => {
                self.open = None;
                self.tools.locked();
            }
            "clock" => self.now += op["add"].as_u64().unwrap(),
            "frame" => answer = String::from_utf8(self.frame(&unhex(text(op, "body")))).unwrap().into(),
            "fill" => {
                let Step::Fill(f) = self.run(self.tools.fill(text(op, "host").into())) else { panic!() };
                if let Some(f) = f {
                    answer = json!({"rotation": f.rotation, "form": if f.change { "change" } else { "login" }, "username": f.username,
                        "current": *f.current, "new": *f.new});
                    if let Some(c) = &f.code {
                        answer["code"] = json!(**c);
                    }
                }
            }
            "filled" => {
                let r = &op["report"];
                let after = r["after"].as_array().map(|a| AfterSubmit { left_form: a[0] == true, error_shown: a[1] == true, asks_code: a[2] == true });
                let report = Report {
                    username: r["username"] == true,
                    current: r["current"] == true,
                    new: r["new"].as_u64().unwrap_or(0) as u32,
                    code: r["code"] == true,
                    reason: r["reason"].as_str().map(str::to_owned),
                    after,
                };
                self.tools.filled(text(op, "rotation"), report, self.now);
            }
            "end" => {
                self.run(self.tools.end());
            }
            "choice" => {
                self.choice = op["ids"].is_array().then(|| (texts(&op["ids"]), op["minutes"].as_i64().unwrap().max(0) as u32));
            }
            "yes" => self.yes = op["yes"].as_bool(),
            "save" => self.save(entry(&op["entry"])),
            "propose" => self.propose(entry(&op["entry"])),
            "typed" => {
                let now = self.now / 1000;
                if let Some(e) = self.session().and_then(|s| s.entries.iter_mut().find(|e| e.id == op["id"] && !e.password.is_empty())) {
                    let old = e.clone();
                    e.password = text(op, "password").into();
                    e.updated_at = now.max(old.updated_at + 1);
                    e.carry_password_history(&old, now);
                }
            }
            "put" => {
                let now = self.now / 1000;
                if let Some(e) = self.session().and_then(|s| s.entries.iter_mut().find(|e| e.id == op["id"] && !e.host.is_empty())) {
                    let to = |k: &str, was: &str| op[k].as_str().unwrap_or(was).to_owned();
                    (e.host, e.username) = (to("host", &e.host), to("username", &e.username));
                    e.updated_at = now.max(e.updated_at + 1);
                }
                if let Some(s) = self.session() {
                    s.settle();
                }
            }
            "alts" => {
                if let Some(e) = self.session().and_then(|s| s.entries.iter_mut().find(|e| e.id == op["id"])) {
                    e.alt_hosts = clean_alt_hosts(&e.host, &texts(&op["alts"]));
                }
            }
            "resolve" => self.resolve(text(op, "record"), op["keep"].as_str()),
            other => panic!("op {other}"),
        }
        let g = self.tools.access().map(|a| json!([a.until, a.ids]));
        let asked = std::mem::take(&mut self.asked);
        let (v, p) = match self.session() {
            None => (Value::Null, Value::Null),
            Some(s) => {
                let pending = s.waiting.iter().zip(&s.records).map(|(p, n)| {
                    json!({"record": format!("record-{n}"), "host": p.host, "username": p.username, "password": p.password,
                        "saved": p.updated_at, "agent": p.agent_change, "keeps": p.keeps_password, "matches": matches(s, p)})
                });
                (s.entries.iter().map(shown).collect(), pending.collect())
            }
        };
        json!({"a": answer, "v": v, "p": p, "g": g, "asked": asked})
    }
}

pub fn login(l: &vulti_core::agent_tools::Login) -> Value {
    let mut o = json!({"login_id": l.id, "site": l.site, "username": l.username, "password_age_days": l.age_days, "weak": l.weak,
        "reused": l.reused, "old": l.old, "label": l.label, "notes": l.notes});
    if let Some(u) = &l.start_url {
        o["start_url"] = json!(u);
    }
    if let Some(s) = &l.second_factor {
        o["second_factor"] = json!(s.method);
        o["second_factor_detail"] = json!(s.detail);
    }
    o
}
