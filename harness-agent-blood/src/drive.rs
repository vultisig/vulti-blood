//! One session after another, both sides step by step.

use crate::core::Core;
use crate::oracle::{Oracle, Said, Went};
use crate::wire::{read, text, Fields};
use crate::{gen::Gen, Host};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::{Arc, Mutex};
use vulti_core::agent_tools::{AfterSubmit, AgentTools, Kept, Report};
use vulti_core::vault::Entry;

pub enum Op {
    Message(Vec<u8>),
    Page(String),
    End,
    Answer(usize, Said),
    GiveUp(usize),
    Filled(String, Report),
    Lock,
    Unlock(usize),
    Clock(u64),
    Put(Entry),
    Propose(Entry, bool),
    Alts(String, Vec<String>),
    Settle(String, Option<String>),
    /// The app starts anew, with the access it kept.
    Restart,
}

impl Op {
    /// For a report: no password.
    pub fn told(&self) -> String {
        match self {
            Op::Message(b) if b.len() > 600 => format!("message of {} bytes: {}…", b.len(), String::from_utf8_lossy(&b[..200])),
            Op::Message(b) => format!("message {}", String::from_utf8_lossy(b)),
            Op::Page(h) => format!("page {h}"),
            Op::End => "end".into(),
            Op::Answer(n, Said::Password(p)) => format!("answer {n}: a password of {}", p.len()),
            Op::Answer(n, s) => format!("answer {n}: {s:?}"),
            Op::GiveUp(n) => format!("give up {n}"),
            Op::Filled(r, w) => format!("filled {r}: {w:?}"),
            Op::Lock => "lock".into(),
            Op::Unlock(n) => format!("unlock {n}"),
            Op::Clock(n) => format!("clock +{n}"),
            Op::Put(e) => format!("the user saves {} on {}", e.id, e.host),
            Op::Propose(e, _) => format!("a save for {} on {}", e.username, e.host),
            Op::Alts(id, a) => format!("alternate sites of {id}: {a:?}"),
            Op::Settle(r, k) => format!("the user settles {r}: {k:?}"),
            Op::Restart => "restart".into(),
        }
    }
}

#[derive(Default)]
pub struct Tally {
    pub sessions: u64,
    pub steps: u64,
    /// Messages, those of them that call a tool, and all calls answered later.
    pub messages: u64,
    pub tools: BTreeMap<String, (u64, u64)>,
    pub pages: u64,
    pub fills: u64,
    pub questions: BTreeMap<String, u64>,
    /// Steps taken while a call waited.
    pub between: u64,
    pub core_calls: u64,
    pub secrets_looked_for: u64,
    /// What the tools refused with, ids and numbers left out.
    pub said: BTreeSet<String>,
    pub mismatches: Vec<String>,
}

impl Tally {
    pub fn add(&mut self, o: Tally) {
        self.sessions += o.sessions;
        self.steps += o.steps;
        self.messages += o.messages;
        self.pages += o.pages;
        self.fills += o.fills;
        self.between += o.between;
        self.core_calls += o.core_calls;
        self.secrets_looked_for += o.secrets_looked_for;
        for (k, (a, b)) in o.tools {
            let t = self.tools.entry(k).or_default();
            *t = (t.0 + a, t.1 + b);
        }
        for (k, n) in o.questions {
            *self.questions.entry(k).or_default() += n;
        }
        self.said.extend(o.said);
        self.mismatches.extend(o.mismatches);
    }
}

pub struct Expected {
    went: Went,
    state: Vec<u8>,
    changed: bool,
    tool: String,
}

pub struct Drive {
    pub gen: Gen,
    left: u64,
    oracle: Oracle,
    core: Core,
    expected: Option<Expected>,
    /// To send before the next step.
    then: Vec<Vec<u8>>,
    log: Vec<String>,
    tally: Tally,
    out: Arc<Mutex<Tally>>,
}

/// Runs `sessions` from `seed` on this thread.
pub fn drive(gen: Gen, sessions: u64) -> Result<Tally, String> {
    let out = Arc::new(Mutex::new(Tally::default()));
    let d = Drive {
        gen,
        left: sessions,
        oracle: Oracle::new(Default::default(), 0),
        core: Core::default(),
        expected: None,
        then: Vec::new(),
        log: Vec::new(),
        tally: Tally::default(),
        out: out.clone(),
    };
    let ran = crate::run(Box::new(d));
    let tally = std::mem::take(&mut *out.lock().unwrap());
    ran.map(|()| tally)
}

/// How many of `all` are in `b`, as they are or as JSON has them.
fn leaks(b: &[u8], all: &BTreeSet<String>) -> usize {
    let s = String::from_utf8_lossy(b);
    let quoted = |p: &str| serde_json::to_string(p).unwrap().trim_matches('"').to_owned();
    all.iter().filter(|p| s.contains(p.as_str()) || s.contains(&quoted(p)) || s.contains(&quoted(&quoted(p)))).count()
}

impl Host for Drive {
    fn call(&mut self, name: &str, args: &[&[u8]]) -> Vec<u8> {
        if name == "desk.next" { self.next(args) } else { self.core.call(name, args) }
    }
}

impl Drive {
    fn wrong(&mut self, what: &str, a: &[u8], b: &[u8]) {
        let show = |b: &[u8]| {
            let s = String::from_utf8_lossy(b).into_owned();
            self.gen.secrets.iter().filter(|p| !p.is_empty()).fold(s, |s, p| s.replace(p.as_str(), "«password»")).chars().take(3000).collect::<String>()
        };
        let mut all = format!("{what}\n  session {}\n", self.gen.name);
        for l in &self.log {
            all += &format!("    {l}\n");
        }
        all += &format!("  core:  {}\n  Blood: {}", show(a), show(b));
        self.tally.mismatches.push(all);
        self.expected = None;
        self.gen.over = true;
    }

    /// Looks at what came of the last step.
    fn compare(&mut self, e: Expected, did: &[&[u8]]) {
        let went = match text(did[0]) {
            "reply" => Went::Reply(did[1].to_vec()),
            "page" => Went::Page(did[1].to_vec()),
            "waits" => Went::Waits(did[2].to_vec()),
            _ => Went::Done,
        };
        let (state, changed) = (did[did.len() - 2], did[did.len() - 1] == b"1");
        let bytes = |w: &Went| match w {
            Went::Reply(b) | Went::Page(b) | Went::Waits(b) => b.clone(),
            Went::Done => b"done".to_vec(),
        };
        // To the agent or the user, or kept on disk: never a password.
        self.tally.secrets_looked_for += self.gen.secrets.len() as u64;
        let told = match &went {
            Went::Reply(b) => leaks(b, &self.gen.secrets),
            Went::Waits(b) if b[4..].starts_with(b"ask") || b[4..].starts_with(b"confirm") => leaks(b, &self.gen.secrets),
            _ => 0,
        };
        if told + leaks(state, &self.gen.secrets) > 0 {
            return self.wrong("A PASSWORD IS IN IT", &bytes(&e.went), &bytes(&went));
        }
        if went != e.went {
            return self.wrong("another answer", &bytes(&e.went), &bytes(&went));
        }
        if state != e.state {
            return self.wrong("another access", &e.state, state);
        }
        if changed != e.changed {
            return self.wrong("another change", &[e.changed as u8 + b'0'], &[changed as u8 + b'0']);
        }
        if self.core.book != self.oracle.book {
            let ids = |b: &crate::book::Book| b.vault().map_or(String::new(), |v| v.entries.iter().map(|e| format!("{} {} {} r{} u{}; ", e.id, e.host, e.label, e.retired_at, e.updated_at)).collect::<String>() + &format!("{} wait", v.waiting.len()));
            let (a, b) = (ids(&self.oracle.book), ids(&self.core.book));
            return self.wrong("another vault", a.as_bytes(), b.as_bytes());
        }
        self.count(&e, &went);
        self.gen.saw(&e.tool, &went, self.oracle.calls.len());
    }

    fn count(&mut self, e: &Expected, went: &Went) {
        match went {
            Went::Page(b) => {
                self.tally.pages += 1;
                self.tally.fills += !b.is_empty() as u64;
            }
            Went::Waits(b) => *self.tally.questions.entry(text(read(b)[0]).to_owned()).or_default() += 1,
            Went::Reply(b) if !e.tool.is_empty() => {
                let ok = !b.windows(14).any(|w| w == b"\"isError\":true") && !b.windows(8).any(|w| w == b"\"error\":");
                let t = self.tally.tools.entry(e.tool.clone()).or_default();
                *t = (t.0 + ok as u64, t.1 + !ok as u64);
                if !ok {
                    let v: serde_json::Value = serde_json::from_slice(b).expect("JSON");
                    let words = v["result"]["content"][0]["text"].as_str().or(v["error"]["message"].as_str()).unwrap_or("").to_owned();
                    // Without the names that differ from one to the next.
                    let plain: Vec<&str> = words.split(' ').filter(|w| !w.contains('.') || w.ends_with('.')).filter(|w| w.len() < 14 || w.is_ascii() && !w.bytes().any(|b| b.is_ascii_digit())).collect();
                    self.tally.said.insert(plain.join(" "));
                }
            }
            _ => {}
        }
    }

    fn next(&mut self, did: &[&[u8]]) -> Vec<u8> {
        if let Some(e) = self.expected.take() {
            self.compare(e, did);
        }
        if let Some(next) = self.then.pop() {
            // The access is back: so must its state be.
            self.expected = Some(Expected { went: Went::Done, state: self.oracle.state(), changed: self.oracle.tools.take_changed(), tool: String::new() });
            return next;
        }
        loop {
            if self.gen.over || self.tally.mismatches.len() > 20 {
                if self.left == 0 || self.tally.mismatches.len() > 20 {
                    self.tally.core_calls = self.core.calls;
                    *self.out.lock().unwrap() = std::mem::take(&mut self.tally);
                    return Fields::of("stop").0;
                }
                self.left -= 1;
                self.tally.sessions += 1;
                self.log.clear();
                let (book, now) = self.gen.begin();
                self.core.book = book.clone();
                self.oracle = Oracle::new(book, now);
                return Fields::of("new").add("0").0;
            }
            let op = self.gen.next(&self.oracle);
            self.log.push(op.told());
            if let Some(f) = self.step(op) {
                return f;
            }
        }
    }

    /// Does `op` on the core's side; what the Blood side is to do.
    fn step(&mut self, op: Op) -> Option<Vec<u8>> {
        self.tally.steps += 1;
        self.tally.between += self.oracle.calls.iter().any(Option::is_some) as u64;
        let fault = self.gen.fault();
        for b in [&mut self.oracle.book, &mut self.core.book] {
            (b.changes, b.fault) = (0, fault);
        }
        self.oracle.drawn.clear();
        let mut tool = String::new();
        let now = self.oracle.now;
        let (went, f) = match op {
            Op::Clock(ms) => {
                self.oracle.now += ms;
                return None;
            }
            Op::Unlock(i) => return self.both(|b| b.unlock(i)),
            Op::Put(e) => return self.both(|b| b.put(e.clone())),
            Op::Propose(e, retire) => return self.both(|b| b.propose(e.clone(), retire)),
            Op::Alts(id, alts) => {
                return self.both(|b| {
                    if let Some(e) = b.vault_mut().and_then(|v| v.entries.iter_mut().find(|e| e.id == id)) {
                        e.alt_hosts = vulti_core::vault::clean_alt_hosts(&e.host, &alts);
                    }
                })
            }
            Op::Settle(r, keep) => {
                return self.both(|b| {
                    b.settle(&r, keep.as_deref(), now);
                })
            }
            Op::Message(body) => {
                self.tally.messages += 1;
                tool = self.gen.tool.clone();
                (self.oracle.begin(self.oracle.tools.frame(&body)), Fields::of("message").add(body).num(now).0)
            }
            Op::Page(host) => (self.oracle.begin(self.oracle.tools.fill(host.clone())), Fields::of("page").add(host).num(now).0),
            Op::End => (self.oracle.begin(self.oracle.tools.end()), Fields::of("end").num(now).0),
            Op::Answer(n, said) => {
                tool = self.gen.tool_of(n);
                let went = self.oracle.answer(n, &said);
                let answer = match &said {
                    Said::Choice(ids, minutes) => ids.iter().fold(Fields::of("ok").num(minutes), Fields::add),
                    Said::Yes(b) => Fields::of("ok").add(if *b { "1" } else { "0" }),
                    Said::Password(p) => Fields::of("ok").add(p),
                    Said::Proposed(kept) => {
                        // The proposal the Blood agent made is the one asked about, compared before.
                        if let Some(e) = self.gen.proposals.remove(&n).filter(|_| *kept) {
                            self.core.book.propose(e, false);
                        }
                        self.core.vault()
                    }
                    Said::No => Fields::of("no").add("failed"),
                    Said::Locked => Fields::of("no").add("locked"),
                };
                (went, Fields::of("answer").num(n + 1).add(answer.0).num(now).0)
            }
            Op::GiveUp(n) => {
                self.oracle.calls[n] = None;
                self.oracle.proposals.remove(&n);
                (Went::Done, Fields::of("give_up").num(n + 1).num(now).0)
            }
            Op::Filled(rotation, r) => {
                let after = r.after.unwrap_or_default();
                let on = [
                    (r.username, 'u'), (r.current, 'c'), (r.code, 'o'), (r.reason.is_some(), 'r'), (r.after.is_some(), 'a'),
                    (after.left_form, 'l'), (after.error_shown, 'e'), (after.asks_code, 'k'),
                ];
                let flags: String = on.iter().filter(|(on, _)| *on).map(|(_, c)| c).collect();
                let f = Fields::of("filled").add(&rotation).add(flags).num(r.new).add(r.reason.as_deref().unwrap_or("")).num(now);
                self.oracle.tools.filled(&rotation, r, now);
                (Went::Done, f.0)
            }
            Op::Lock => {
                for b in [&mut self.oracle.book, &mut self.core.book] {
                    b.open = None;
                }
                self.oracle.tools.locked();
                (Went::Done, Fields::of("locked").num(now).0)
            }
            Op::Restart => {
                let kept = self.oracle.tools.kept();
                self.oracle = Oracle::new(std::mem::take(&mut self.oracle.book), now);
                self.restore(kept);
                self.gen.restarted();
                return Some(Fields::of("new").add("0").0);
            }
        };
        self.core.drawn = std::mem::take(&mut self.oracle.drawn);
        self.core.now = now;
        self.expected = Some(Expected { went, state: self.oracle.state(), changed: self.oracle.tools.take_changed(), tool });
        Some(f)
    }

    fn restore(&mut self, kept: Option<Kept>) {
        let Some(k) = kept else { return };
        let f = Fields::of("restore").num(self.oracle.now).add(crate::oracle::state(&k)).num(self.oracle.now);
        self.then.push(f.0);
        self.oracle.tools = AgentTools::new("0");
        self.oracle.tools.restore(k, self.oracle.now);
    }

    fn both(&mut self, f: impl Fn(&mut crate::book::Book)) -> Option<Vec<u8>> {
        f(&mut self.oracle.book);
        f(&mut self.core.book);
        None
    }
}

/// What the extension can say.
pub fn report(username: bool, current: bool, new: u32, code: bool, reason: Option<&str>, after: Option<[bool; 3]>) -> Report {
    let after = after.map(|a| AfterSubmit { left_form: a[0], error_shown: a[1], asks_code: a[2] });
    Report { username, current, new, code, reason: reason.map(str::to_owned), after }
}
