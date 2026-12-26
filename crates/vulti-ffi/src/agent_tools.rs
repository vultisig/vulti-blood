//! The local agent's tools (`vulti_core::agent_tools`; docs/SPEC.md 6.22). The
//! access, the rotations and their passwords stay in here. A call is taken a
//! step at a time: the app does what `AgentCall.next` asks (read the vault, ask
//! the user, make a password, save) and gives what came of it, until the step
//! is the call's end.

use crate::password_import::Wiped;
use crate::{Entry, Item, Passkey, PendingSave, SecondFactor, Totp, UniFfiTag};
use std::sync::{Arc, Mutex, PoisonError};
use uniffi::{Lower, LowerReturn, RustBuffer, RustCallError};
use vulti_core::agent_tools as tools;
use zeroize::{Zeroize, Zeroizing};

/// A login as the agent sees it: no password.
#[derive(uniffi::Record)]
pub struct AgentToolLogin {
    pub id: String,
    pub site: String,
    pub username: String,
    /// Days since the login last changed.
    pub age_days: u32,
    pub weak: bool,
    pub reused: bool,
    pub old: bool,
    pub start_url: Option<String>,
    pub second_factor: Option<SecondFactor>,
    pub label: String,
    pub notes: String,
}

/// What the app does next.
#[derive(uniffi::Enum)]
pub enum AgentStep {
    /// Read the vault: `Vault`, or `Locked`.
    Read,
    /// Ask the user which logins the agent may change, these to start with:
    /// `Choice`.
    Ask {
        reason: String,
        logins: Vec<AgentToolLogin>,
        suggested: Vec<String>,
    },
    /// Ask the user, in the app's own window, whether a login may be filled
    /// on a site it did not have when they gave the access: `Confirmed`. The
    /// names are those the user knew then.
    Confirm {
        username: String,
        old_site: String,
        new_site: String,
    },
    /// Make a password: random characters, or words in the app's own style.
    /// The app has its own least, most and usual length: `Password`.
    NewPassword {
        characters: bool,
        length: Option<u32>,
        symbols: bool,
    },
    /// Seal this as a proposal: `Vault`, as it is after.
    Propose { entry: Entry },
    /// Save this entry: `Done`.
    Save { entry: Entry },
    /// Settle a pending save, as this login's password or (none) thrown away:
    /// `Done`.
    Resolve {
        record: String,
        keep_for: Option<String>,
    },
    /// The end of a frame: the reply, empty for none.
    Reply { frame: Vec<u8> },
    /// The end of a page's question: nothing goes into its form.
    NoFill,
    /// The end of a page's question: what goes into its form.
    Fill {
        rotation: String,
        /// A change-password form, or else a sign-in.
        change: bool,
        username: String,
        current: String,
        new: String,
        code: Option<String>,
    },
    /// The end of anything else.
    Done,
}

/// What came of a step.
#[derive(uniffi::Enum)]
pub enum AgentAnswer {
    /// `session` is another number for each unlock; `vault` what the app tells
    /// one vault from another by.
    Vault {
        session: u64,
        vault: Vec<u8>,
        entries: Vec<Entry>,
        pending: Vec<PendingSave>,
    },
    Locked,
    /// These logins, for this long; none picked is a no.
    Choice {
        ids: Vec<String>,
        minutes: u32,
    },
    /// Yes, no, or (none) no answer.
    Confirmed {
        yes: Option<bool>,
    },
    Password {
        password: String,
    },
    Done,
    /// It could not be done.
    Failed,
}

/// What the extension says it filled: which fields, nothing typed.
#[derive(uniffi::Record)]
pub struct AgentToolReport {
    pub username: bool,
    pub current: bool,
    /// New-password fields filled.
    pub new: u32,
    pub code: bool,
    /// Why nothing was filled; a word Vulti does not know is dropped.
    pub reason: Option<String>,
    /// What the page did once the form was sent: it left, it showed an error,
    /// it asks for a code.
    pub after: Option<AgentToolAfter>,
}

#[derive(uniffi::Record)]
pub struct AgentToolAfter {
    pub left_form: bool,
    pub error_shown: bool,
    pub asks_code: bool,
}

/// The access there is.
#[derive(uniffi::Record)]
pub struct AgentToolAccess {
    /// Unix milliseconds.
    pub until: u64,
    pub ids: Vec<String>,
}

/// The access, to keep over a restart where only the app can read. No password.
#[derive(uniffi::Record)]
pub struct AgentToolKept {
    pub until: u64,
    pub vault: Vec<u8>,
    pub made: Vec<String>,
    pub logins: Vec<AgentToolKeptLogin>,
}

/// A login of it, as it was when the user allowed it.
#[derive(uniffi::Record)]
pub struct AgentToolKeptLogin {
    pub id: String,
    pub site: String,
    pub username: String,
    pub sites: Vec<String>,
    pub confirmed: Vec<String>,
    pub refused: Vec<String>,
}

/// The tools, and all they remember.
#[derive(uniffi::Object)]
pub struct AgentTools(tools::AgentTools);

#[uniffi::export]
impl AgentTools {
    /// `version`: the app's, for `initialize`.
    #[uniffi::constructor]
    pub fn new(version: String) -> Arc<Self> {
        Arc::new(Self(tools::AgentTools::new(&version)))
    }

    /// One frame from the agent.
    pub fn frame(&self, body: Wiped<Vec<u8>>) -> Arc<AgentCall> {
        AgentCall::of(self.0.frame(&Zeroizing::new(body.0)))
    }

    /// A page on `host` has a password form.
    pub fn fill(&self, host: String) -> Arc<AgentCall> {
        AgentCall::of(self.0.fill(host))
    }

    /// The user ends the access.
    pub fn end(&self) -> Arc<AgentCall> {
        AgentCall::of(self.0.end())
    }

    /// The extension says what it filled. `now`: Unix milliseconds.
    pub fn filled(&self, rotation: String, report: AgentToolReport, now: u64) {
        let known = |r: &String| tools::REASONS.contains(&r.as_str());
        let report = tools::Report {
            username: report.username,
            current: report.current,
            new: report.new,
            code: report.code,
            reason: report.reason.filter(known),
            after: report.after.map(|a| tools::AfterSubmit {
                left_form: a.left_form,
                error_shown: a.error_shown,
                asks_code: a.asks_code,
            }),
        };
        self.0.filled(&rotation, report, now);
    }

    /// The vault locked: the rotations' passwords are wiped.
    pub fn locked(&self) {
        self.0.locked();
    }

    pub fn access(&self) -> Option<AgentToolAccess> {
        self.0.access().map(|a| AgentToolAccess {
            until: a.until,
            ids: a.ids,
        })
    }

    /// Whether the access or a rotation changed since this was last asked.
    pub fn take_changed(&self) -> bool {
        self.0.take_changed()
    }

    // An access ends with the app, and nothing of it is kept: the two below do
    // nothing, and go when the bindings are next made.
    pub fn kept(&self) -> Option<AgentToolKept> {
        None
    }

    /// Takes on an access kept before a restart; `false` when it is over, or
    /// from a version that did not keep the logins' sites.
    pub fn restore(&self, kept: AgentToolKept, now: u64) -> bool {
        let _ = (kept, now);
        false
    }
}

/// One call under way. Dropped before its end, it stops where it is.
#[derive(uniffi::Object)]
pub struct AgentCall(Mutex<tools::Call>);

impl AgentCall {
    fn of(call: tools::Call) -> Arc<Self> {
        Arc::new(Self(Mutex::new(call)))
    }
}

#[uniffi::export]
impl AgentCall {
    /// The first step is asked for with `Done`. `now`: Unix milliseconds.
    pub fn next(&self, answer: Wiped<AgentAnswer>, now: u64) -> Wiped<AgentStep> {
        let mut call = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        Wiped(call.next(answer.0.into(), now).into())
    }
}

impl From<AgentAnswer> for tools::Answer {
    fn from(a: AgentAnswer) -> Self {
        match a {
            AgentAnswer::Vault {
                session,
                vault,
                entries,
                pending,
            } => {
                let entries = entries.into_iter().map(Into::into).collect();
                let pending = pending.into_iter().map(waiting).collect();
                Self::Vault(tools::Vault::new(session, vault, entries, pending))
            }
            AgentAnswer::Locked => Self::Locked,
            AgentAnswer::Choice { ids, minutes } => {
                let some = !ids.is_empty();
                Self::Choice(some.then_some(tools::Choice { ids, minutes }))
            }
            AgentAnswer::Confirmed { yes } => Self::Confirmed(yes),
            AgentAnswer::Password { password } => Self::Password(Zeroizing::new(password)),
            AgentAnswer::Done => Self::Done,
            AgentAnswer::Failed => Self::Failed,
        }
    }
}

fn waiting(mut p: PendingSave) -> tools::Pending {
    p.notes.zeroize();
    p.note_line.zeroize();
    tools::Pending {
        record: p.record,
        host: p.host,
        username: p.username,
        password: Zeroizing::new(p.password),
        edit: p.edit_of.is_some(),
        keeps_password: p.keeps_password,
        totp: p.changes.iter().any(|c| c == "totp"),
        saved_at: p.saved_at,
        matches: p.matches,
        retire: p.retire,
        agent_change: p.agent_change,
    }
}

/// The app's entry, its texts moved out of the core's.
fn entry(mut e: Zeroizing<vulti_core::vault::Entry>) -> Entry {
    std::mem::take(&mut *e).into()
}

impl From<tools::Step> for AgentStep {
    fn from(s: tools::Step) -> Self {
        match s {
            tools::Step::Read => Self::Read,
            tools::Step::Ask(a) => Self::Ask {
                reason: a.reason,
                logins: a.logins.into_iter().map(Into::into).collect(),
                suggested: a.suggested,
            },
            tools::Step::Confirm(n) => Self::Confirm {
                username: n.username,
                old_site: n.old_site,
                new_site: n.new_site,
            },
            tools::Step::NewPassword(k) => Self::NewPassword {
                characters: k.characters,
                length: k.length,
                symbols: k.symbols,
            },
            tools::Step::Propose(e) => Self::Propose { entry: entry(e) },
            tools::Step::Save(e) => Self::Save { entry: entry(e) },
            tools::Step::Resolve { record, keep_for } => Self::Resolve { record, keep_for },
            tools::Step::Reply(mut r) => Self::Reply {
                frame: std::mem::take(&mut *r),
            },
            tools::Step::Fill(None) => Self::NoFill,
            tools::Step::Fill(Some(mut f)) => Self::Fill {
                rotation: f.rotation,
                change: f.change,
                username: f.username,
                current: std::mem::take(&mut *f.current),
                new: std::mem::take(&mut *f.new),
                code: f.code.as_mut().map(|c| std::mem::take(&mut **c)),
            },
            tools::Step::Done => Self::Done,
        }
    }
}

impl From<tools::Login> for AgentToolLogin {
    fn from(l: tools::Login) -> Self {
        Self {
            id: l.id,
            site: l.site,
            username: l.username,
            age_days: l.age_days,
            weak: l.weak,
            reused: l.reused,
            old: l.old,
            start_url: l.start_url,
            second_factor: l.second_factor.map(Into::into),
            label: l.label,
            notes: l.notes,
        }
    }
}

// ------------------------------------------------- secrets across the binding

/// A step written for the app's side with nothing of its secrets left behind.
/// (`Wiped`'s own way out is for new logins: a saved one has a history, items
/// and keys besides.)
#[derive(Default)]
struct Out(Vec<u8>);

impl Out {
    /// Room for `more`: a buffer that grows by itself leaves its old one behind.
    fn room(&mut self, more: usize) {
        if self.0.capacity() - self.0.len() < more {
            let mut bigger = Vec::with_capacity((self.0.len() + more) * 2 + 256);
            bigger.extend_from_slice(&self.0);
            self.0.zeroize();
            self.0 = bigger;
        }
    }

    fn bytes(&mut self, b: &[u8]) {
        self.room(b.len());
        self.0.extend_from_slice(b);
    }

    /// Anything that is no secret.
    fn put<T: Lower<UniFfiTag>>(&mut self, value: T) {
        let mut one = Vec::new();
        T::write(value, &mut one);
        self.bytes(&one);
    }

    fn len(&mut self, n: usize) {
        self.put(n as i32);
    }

    fn secret(&mut self, mut s: Vec<u8>) {
        self.len(s.len());
        self.bytes(&s);
        s.zeroize();
    }

    fn text(&mut self, s: String) {
        self.secret(s.into_bytes());
    }

    fn maybe<T>(&mut self, value: Option<T>, write: impl FnOnce(&mut Self, T)) {
        self.put(value.is_some());
        if let Some(v) = value {
            write(self, v);
        }
    }

    fn code(&mut self, t: Totp) {
        for s in [t.secret, t.issuer, t.account] {
            self.text(s);
        }
        self.put(t.digits);
        self.put(t.period);
        self.put(t.algorithm);
        self.put(t.piece);
        self.put(t.alone);
        self.put(t.fixed);
    }

    fn passkey(&mut self, k: Passkey) {
        self.text(k.rp_id);
        self.secret(k.credential_id);
        self.secret(k.user_handle);
        self.text(k.user_name);
        self.text(k.user_display_name);
        self.secret(k.private_key);
        self.put(k.created_at);
    }

    fn item(&mut self, i: Item) {
        self.text(i.kind);
        self.text(i.title);
        self.len(i.fields.len());
        for (name, value) in i.fields {
            self.text(name);
            self.text(value);
        }
        self.text(i.folder);
    }

    /// Every field, in the order UniFFI writes them: theirs.
    fn entry(&mut self, e: Entry) {
        let Entry {
            id,
            host,
            username,
            password,
            notes,
            quick,
            created_at,
            updated_at,
            deleted,
            file,
            totp,
            passkey,
            edit_of,
            password_history,
            item,
            login_url,
            owner_code,
            retired_at,
            second_factor,
            keeps_password,
            changes,
            note_line,
            label,
            alt_hosts,
            agent_change,
        } = e;
        for s in [id, host, username, password, notes] {
            self.text(s);
        }
        self.put(quick);
        self.put(created_at);
        self.put(updated_at);
        self.put(deleted);
        // No tool saves a file, whose record has its key: none is offered one.
        self.put(file);
        self.maybe(totp, Self::code);
        self.maybe(passkey, Self::passkey);
        self.maybe(edit_of, Self::text);
        self.len(password_history.len());
        for p in password_history {
            self.text(p.password);
            self.put(p.replaced_at);
        }
        self.maybe(item, Self::item);
        self.maybe(login_url, Self::text);
        self.put(owner_code);
        self.put(retired_at);
        self.maybe(second_factor, |out, f| {
            out.text(f.method);
            out.text(f.detail);
        });
        self.put(keeps_password);
        self.put(changes);
        self.text(note_line);
        self.text(label);
        self.put(alt_hosts);
        self.put(agent_change);
    }

    /// A step's number is its place in the list, from 1.
    fn step(&mut self, s: AgentStep) {
        match s {
            AgentStep::Propose { entry } => {
                self.put(5_i32);
                self.entry(entry);
            }
            AgentStep::Save { entry } => {
                self.put(6_i32);
                self.entry(entry);
            }
            AgentStep::Reply { frame } => {
                self.put(8_i32);
                self.secret(frame);
            }
            AgentStep::Fill {
                rotation,
                change,
                username,
                current,
                new,
                code,
            } => {
                self.put(10_i32);
                self.text(rotation);
                self.put(change);
                for s in [username, current, new] {
                    self.text(s);
                }
                self.maybe(code, Self::text);
            }
            // Names and notes: no password.
            other => self.put(other),
        }
    }
}

// SAFETY: it writes the bytes AgentStep itself does (a test compares them).
unsafe impl LowerReturn<UniFfiTag> for Wiped<AgentStep> {
    type ReturnType = RustBuffer;

    fn lower_return(value: Self) -> std::result::Result<RustBuffer, RustCallError> {
        let mut out = Out::default();
        out.step(value.0);
        Ok(RustBuffer::from_vec(out.0))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{FileRef, PastPassword, TotpAlgorithm};

    fn full(n: usize) -> Entry {
        let long = |s: &str| s.repeat(n);
        let mut e = Entry::from(vulti_core::vault::Entry::default());
        e.id = "id".into();
        e.host = "shop.example".into();
        e.username = long("me");
        e.password = long("pässword");
        e.notes = long("notes 🦊\n");
        e.quick = true;
        e.created_at = 1;
        e.updated_at = u64::MAX;
        e.file = Some(FileRef {
            label: "l".into(),
            name: "n".into(),
            mime: "m".into(),
            size: 3,
            blob: "b".into(),
            key: "k".into(),
            folder: "f".into(),
        });
        e.totp = Some(Totp {
            secret: "JBSW".into(),
            issuer: "i".into(),
            account: "a".into(),
            digits: 6,
            period: 30,
            algorithm: TotpAlgorithm::Sha256,
            piece: 1,
            alone: true,
            fixed: false,
        });
        e.passkey = Some(Passkey {
            rp_id: "rp".into(),
            credential_id: vec![1, 2],
            user_handle: vec![3],
            user_name: "u".into(),
            user_display_name: "d".into(),
            private_key: vec![4; 32],
            created_at: 9,
        });
        e.edit_of = Some("was".into());
        let past = |i: usize| PastPassword {
            password: long("old"),
            replaced_at: i as u64,
        };
        e.password_history = (0..n).map(past).collect();
        e.item = Some(Item {
            kind: "secret".into(),
            title: "t".into(),
            fields: [("secret".into(), long("s"))].into(),
            folder: "f".into(),
        });
        e.login_url = Some("https://shop.example/in".into());
        e.owner_code = true;
        e.retired_at = 7;
        e.second_factor = Some(SecondFactor {
            method: "sms".into(),
            detail: "+1".into(),
        });
        e.keeps_password = true;
        e.changes = vec!["password".into()];
        e.note_line = "line".into();
        e.label = "finance".into();
        e.alt_hosts = vec!["a.example".into(), "b.example".into()];
        e.agent_change = true;
        e
    }

    fn steps(n: usize) -> Vec<AgentStep> {
        let fill = |code: Option<String>| AgentStep::Fill {
            rotation: "r".into(),
            change: false,
            username: "me".into(),
            current: "c".repeat(n),
            new: String::new(),
            code,
        };
        vec![
            AgentStep::Read,
            AgentStep::Ask {
                reason: "x".into(),
                logins: Vec::new(),
                suggested: vec!["id".into()],
            },
            AgentStep::Confirm {
                username: "me".into(),
                old_site: "a".into(),
                new_site: "b".into(),
            },
            AgentStep::NewPassword {
                characters: true,
                length: Some(20),
                symbols: false,
            },
            AgentStep::Propose { entry: full(n) },
            AgentStep::Save { entry: full(n) },
            AgentStep::Save {
                entry: vulti_core::vault::Entry::default().into(),
            },
            AgentStep::Resolve {
                record: "r".into(),
                keep_for: None,
            },
            AgentStep::Reply {
                frame: vec![7; n * 100],
            },
            AgentStep::NoFill,
            fill(None),
            fill(Some("123456".into())),
            AgentStep::Done,
        ]
    }

    /// The wiping way out writes what UniFFI's own does.
    #[test]
    fn a_step_crosses_as_any_other_enum() {
        for n in [0, 1, 40, 700] {
            for (wiped, plain) in steps(n).into_iter().zip(steps(n)) {
                let Ok(out) = Wiped::<AgentStep>::lower_return(Wiped(wiped)) else {
                    panic!("no error is lowered");
                };
                let mut want = Vec::new();
                <AgentStep as Lower<UniFfiTag>>::write(plain, &mut want);
                assert!(out.destroy_into_vec() == want);
            }
        }
    }

    /// A call, from the frame to its reply, across the binding's own types.
    #[test]
    fn a_call_is_taken_step_by_step() {
        let agent = AgentTools::new("1".into());
        let call = agent.frame(Wiped(br#"{"id":1,"method":"tools/call","params":{"name":"vulti_request_access","arguments":{"reason":"x"}}}"#.to_vec()));
        let mut e = Entry::from(vulti_core::vault::Entry::default());
        (e.id, e.host) = ("id".into(), "shop.example".into());
        e.password = "password1".into();
        let vault = || AgentAnswer::Vault {
            session: 1,
            vault: vec![1],
            entries: vec![e.clone()],
            pending: Vec::new(),
        };
        let mut answer = AgentAnswer::Done;
        let frame = loop {
            answer = match call.next(Wiped(answer), 1_700_000_000_000).0 {
                AgentStep::Read => vault(),
                AgentStep::Ask {
                    logins, suggested, ..
                } => {
                    assert_eq!((logins.len(), suggested.len()), (1, 1));
                    AgentAnswer::Choice {
                        ids: suggested,
                        minutes: 60,
                    }
                }
                AgentStep::Reply { frame } => break String::from_utf8(frame).unwrap(),
                _ => panic!("no other step"),
            };
        };
        assert!(frame.contains("shop.example") && !frame.contains("password1"));
        assert!(agent.take_changed() && !agent.take_changed());
        assert_eq!(agent.access().unwrap().ids, ["id"]);
    }

    /// Three changes of a password are for one access, on one yes: the app
    /// started again gives no more, as the access is over then. (Before, the
    /// Mac app kept it, and the count began anew each time.)
    #[test]
    fn an_access_ends_with_the_app() {
        let now = 1_700_000_000_000;
        let mut login = vulti_core::vault::Entry {
            id: "id".into(),
            host: "shop.example".into(),
            username: "me".into(),
            password: "the user's".into(),
            ..Default::default()
        };
        let mut agent = AgentTools::new("1".into());
        let (mut asked, mut changes, mut unlock) = (0, 0, 1);
        let mut run = |agent: &AgentTools, unlock: u64, name: &str, args: &str| {
            let new = format!("typed-{changes}");
            let frame = format!(
                r#"{{"id":1,"method":"tools/call","params":{{"name":"{name}","arguments":{args}}}}}"#
            );
            let call = agent.frame(Wiped(frame.into_bytes()));
            let mut answer = AgentAnswer::Done;
            loop {
                answer = match call.next(Wiped(answer), now).0 {
                    AgentStep::Read => AgentAnswer::Vault {
                        session: unlock,
                        vault: vec![1],
                        entries: vec![login.clone().into()],
                        pending: vec![PendingSave {
                            record: "r".into(),
                            host: login.host.clone(),
                            username: login.username.clone(),
                            password: new.clone(),
                            notes: String::new(),
                            edit_of: None,
                            second_factor: None,
                            keeps_password: false,
                            saved_at: 1,
                            matches: vec!["id".into()],
                            retire: false,
                            changes: Vec::new(),
                            note_line: String::new(),
                            item: None,
                            agent_change: false,
                        }],
                    },
                    AgentStep::Ask { .. } => {
                        asked += 1;
                        AgentAnswer::Choice {
                            ids: vec!["id".into()],
                            minutes: 10_080,
                        }
                    }
                    AgentStep::Resolve { .. } => {
                        let was = login.clone();
                        login.password.clone_from(&new);
                        login.updated_at += 1;
                        login.carry_password_history(&was, 1_700_000_000 + changes);
                        changes += 1;
                        AgentAnswer::Done
                    }
                    AgentStep::Reply { frame } => break String::from_utf8(frame).unwrap(),
                    _ => panic!("no other step"),
                };
            }
        };
        run(&agent, unlock, "vulti_request_access", r#"{"reason":"x"}"#);
        let mut said = String::new();
        for _ in 0..4 {
            for _ in 0..3 {
                let keep = r#"{"pending_id":"r","action":"keep"}"#;
                said = run(&agent, unlock, "vulti_settle_pending", keep);
            }
            // As the Mac app does.
            let kept = agent.kept();
            agent = AgentTools::new("2".into());
            if let Some(kept) = kept {
                agent.restore(kept, now);
            }
            unlock += 1;
        }
        assert_eq!((asked, changes), (1, 3));
        assert!(said.contains("No access yet"), "{said}");
        assert!(agent.access().is_none());
    }
}
