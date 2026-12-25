//! The core's own tools at work on the vault of their side. What a call waits
//! for comes out in the same bytes as the Blood agent's.

use crate::book::{Book, Fault};
use crate::core::proposal;
use crate::wire::Fields;
use std::collections::{HashMap, VecDeque};
use vulti_core::agent_tools::{AgentTools, Answer, Call, Choice, Fill, Kept, Step, Vault};
use zeroize::Zeroizing;

/// What a call came to.
#[derive(Clone, PartialEq)]
pub enum Went {
    Reply(Vec<u8>),
    Page(Vec<u8>),
    Waits(Vec<u8>),
    Done,
}

/// What a call that waits is told.
#[derive(Clone, Debug)]
pub enum Said {
    Choice(Vec<String>, u32),
    Yes(bool),
    Password(String),
    /// The proposal is kept, or it is lost on the way.
    Proposed(bool),
    No,
    Locked,
}

pub struct Oracle {
    pub tools: AgentTools,
    pub book: Book,
    pub calls: Vec<Option<Call>>,
    /// The entry of the proposal a call has out.
    pub proposals: HashMap<usize, vulti_core::vault::Entry>,
    pub drawn: HashMap<usize, VecDeque<String>>,
    pub now: u64,
}

fn did(r: Result<(), Fault>) -> Answer {
    match r {
        Ok(()) => Answer::Done,
        Err(Fault::Failed) => Answer::Failed,
        Err(Fault::Locked) => Answer::Locked,
    }
}

fn page(f: Option<Fill>) -> Vec<u8> {
    let Some(f) = f else { return Vec::new() };
    let out = Fields::of(&f.rotation).add(if f.change { "change" } else { "login" }).add(&f.username).add(&*f.current).add(&*f.new);
    match &f.code {
        Some(c) => out.add(&**c).0,
        None => out.0,
    }
}

impl Oracle {
    pub fn new(book: Book, now: u64) -> Self {
        Self { tools: AgentTools::new("0"), book, calls: Vec::new(), proposals: HashMap::new(), drawn: HashMap::new(), now }
    }

    fn read(&self) -> Answer {
        match self.book.vault() {
            None => Answer::Locked,
            Some(v) => Answer::Vault(Vault::new(v.session, v.name.clone().into_bytes(), v.entries.clone(), self.book.pending())),
        }
    }

    fn drew(&mut self, id: &str) {
        self.drawn.entry(id.len() / 2).or_default().push_back(id.to_owned());
    }

    pub fn begin(&mut self, call: Call) -> Went {
        self.go(call, Answer::Done)
    }

    fn go(&mut self, mut call: Call, mut answer: Answer) -> Went {
        loop {
            let question = match call.next(answer, self.now) {
                Step::Read => {
                    answer = self.read();
                    continue;
                }
                Step::Save(e) => {
                    let there = self.book.vault().is_some_and(|v| v.entries.iter().any(|x| x.id == e.id));
                    if !there {
                        self.drew(&e.id);
                    }
                    answer = did(self.book.save((*e).clone()));
                    continue;
                }
                Step::Resolve { record, keep_for } => {
                    answer = did(self.book.resolve(&record, keep_for.as_deref(), self.now));
                    continue;
                }
                Step::Ask(a) => {
                    let mut f = Fields::of("ask").add(&a.reason);
                    for l in &a.logins {
                        let on = [(l.weak, 'w'), (l.reused, 'r'), (l.old, 'o'), (l.second_factor.is_some(), '2')];
                        let flags: String = on.iter().filter(|(on, _)| *on).map(|(_, c)| c).collect();
                        assert_eq!(a.suggested.contains(&l.id), l.weak || l.reused || l.old);
                        let (m, d) = l.second_factor.as_ref().map_or(("", ""), |s| (&s.method, &s.detail));
                        f = f.add(&l.id).add(&l.site).add(&l.username).num(l.age_days).add(flags).add(l.start_url.as_deref().unwrap_or(""));
                        f = f.add(m).add(d).add(&l.label).add(&l.notes);
                    }
                    f
                }
                Step::Confirm(n) => Fields::of("confirm").add(n.username).add(n.old_site).add(n.new_site),
                Step::NewPassword(k) => {
                    let one = |b: bool| if b { "1" } else { "0" };
                    Fields::of("password").add(one(k.characters)).add(k.length.map_or(String::new(), |n| n.to_string())).add(one(k.symbols))
                }
                Step::Propose(e) => {
                    self.drew(&e.id);
                    let same = proposal(&e.id, &e.host, &e.username, &e.password, e.quick, e.updated_at);
                    assert!(same == *e, "a proposal has these fields alone");
                    self.proposals.insert(self.calls.len(), (*e).clone());
                    Fields::of("propose").add(&e.id).add(&e.host).add(&e.username).add(&e.password).add(if e.quick { "1" } else { "0" }).num(e.updated_at)
                }
                Step::Reply(r) => {
                    let r = r.to_vec();
                    // Drawn, and told: in the plain JSON, not the text of it.
                    let key = b"\"rotation_id\":\"";
                    if let Some(i) = r.windows(key.len()).position(|w| w == key) {
                        let id = String::from_utf8_lossy(&r[i + key.len()..i + key.len() + 16]).into_owned();
                        self.drew(&id);
                    }
                    return Went::Reply(r);
                }
                Step::Fill(f) => return Went::Page(page(f)),
                Step::Done => return Went::Done,
            };
            self.calls.push(Some(call));
            return Went::Waits(question.0);
        }
    }

    /// The answer to call `n`, in bytes for the other side as well.
    pub fn answer(&mut self, n: usize, said: &Said) -> Went {
        let Some(call) = self.calls[n].take() else { return Went::Done };
        let proposal = self.proposals.remove(&n);
        let answer = match said {
            Said::Choice(ids, minutes) => Answer::Choice(Some(Choice { ids: ids.clone(), minutes: *minutes })),
            Said::Yes(b) => Answer::Confirmed(Some(*b)),
            Said::Password(p) => Answer::Password(Zeroizing::new(p.clone())),
            Said::Proposed(kept) => {
                if let Some(e) = proposal.filter(|_| *kept) {
                    self.book.propose(e, false);
                }
                self.read()
            }
            Said::No => Answer::Failed,
            Said::Locked => Answer::Locked,
        };
        self.go(call, answer)
    }

    /// The access, as the Blood agent's `state` writes it.
    pub fn state(&self) -> Vec<u8> {
        self.tools.kept().map_or(Vec::new(), |k| state(&k))
    }
}

pub fn state(k: &Kept) -> Vec<u8> {
    let mut f = Fields::default().num(k.until).add(&k.vault).list(&k.made).num(k.logins.len());
    for l in &k.logins {
        f = f.add(&l.id).add(&l.site).add(&l.username).list(&l.sites).list(&l.confirmed).list(&l.refused);
    }
    f.0
}
