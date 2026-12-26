//! What an AI agent on this computer may do with the vault (SPEC.md 6.22):
//! the tools it calls through `vulti-mcp` or `vulti-relay mcp`, the access
//! the user gave it, and the rotations it runs, one implementation for the
//! Mac, Windows and Linux.
//!
//! The agent never gets a password. It sees the logins it may change (site,
//! username, notes, what is wrong with them) and asks for a fill; the
//! passwords go from here to the app and its browser extension, which puts
//! them into a page of the login's site. The agent reads web pages, so what
//! it asks for may be what a page told it to ask: every tool is written for a
//! caller that means harm.
//!
//! The app holds the vault, the screen and the random passwords; the core
//! holds the rules. A call of a tool is a [`Call`]: the app does the [`Step`]
//! it is given, answers it, and gets the next, until the reply. So nothing
//! here waits, and no lock is held while the user reads a question.
//!
//! An edit saves the whole login as it was read. The app takes one call at a
//! time, but for its questions; should two overlap all the same, the edit made
//! from what is no longer so is refused, and never undoes the other. The app
//! refuses one made from before an edit of the user's, or a sync.
//!
//! For each login: **start** makes a new password and keeps it as a pending
//! save from then on, so a password the site took is never lost; **arm** lets
//! the next form on the login's site be filled, once, within two minutes;
//! **commit** makes the pending save the login's password; **abort** drops
//! it, unless the site may have it.

mod json;
mod mcp;

use crate::item::{Item, NOTE, SECRET, SECRET_TYPES};
use crate::rng::OsRng;
use crate::sites::{self, is_space, normalize_host, site_of_login, trim};
use crate::totp::Totp;
use crate::vault::{
    clean_alt_hosts, clean_label, with_note_line, Entry, SecondFactor, LABELS, PASSWORD_HISTORY,
    SECOND_FACTOR_METHODS,
};
use crate::{health, login_page};
use json::{object, Json};
use mcp::{number, text};
use rand_core::Rng;
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::future::Future;
use std::pin::Pin;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::task::{Context, Poll, Waker};
use zeroize::{Zeroize, Zeroizing};

type Secret = Zeroizing<String>;

/// The next form is filled within this long of being asked for.
pub const ARM_MS: u64 = 120_000;
/// After this many questions about one login's sites with no yes, it is not
/// asked about again in that access.
pub const MOST_ASKED: u32 = 3;
/// An agent changes one login's password this many times in one access: each
/// change moves the earlier ones on in its history, which is not endless.
pub const MOST_CHANGES: u32 = 3;
/// An agent gives one login another username this many times in one access.
pub const MOST_NAMES: u32 = 3;
/// An open rotation whose new password no form got is dropped after this long.
pub const ABANDON_MS: u64 = 15 * 60_000;
/// The longest access the user can give: a week.
pub const MAX_MINUTES: u32 = 10_080;
/// The longest line an agent may add to a login's notes, and the longest
/// secret or note it may add (UTF-16 units, as the apps count).
pub const NOTE_LINE_MAX: usize = 500;
pub const NOTE_MAX: usize = 20_000;

const SECURE_NOTE: &str = "Secure note";
const LOCKED: &str = "Vulti is locked. The user needs to unlock it (with a second device) first.";
const MEANWHILE: &str =
    "The vault was changed meanwhile, so this change was not made. Call this again.";
const NAME_TAKEN: &str = "Another login you have access to has this username on this site already. With both the same, Vulti can take one for a copy of the other and delete it, so nothing is changed. Tell the user which two.";
const CODE_WAITS: &str = "An edit that waits in Review holds a 2FA setup key for this login, and the site may have it. With another site or username Vulti would not know which login it is for, and of two such keys it would drop one. Keep it with vulti_settle_pending if it is the only one and the login has no code; if not, only the user can settle it, in Vulti. Tell them which login, and call this again after that.";
const NOT_DONE: &str = "Vulti does not make this change to the login, and nothing is changed. It does not say more: it can be one of several reasons, such as how often you have tried. Tell the user what you wanted to change, and go on without it.";
const NEW_WAITS: &str = "An agent's new password for this login waits in Review, and the site may have taken it. With another site or username Vulti would not know which login it is for, and would drop it. If the site showed that it took it, keep it with vulti_settle_pending; if not, only the user can settle it, in Vulti. Tell them which login, and call this again after that.";
const HISTORY_FULL: &str = "This login has had so many passwords since the user gave you access that one more would push one of them out of its history, and it may be the one the site has. (After a lock Vulti cannot tell them from earlier ones, and refuses too.) A new password that waits stays in Review, where the user can settle it. Tell them which login. If it needs another change, ask for access again.";
const HISTORY_YOURS: &str = "You have changed this login's password so often since the user last did that one more would push theirs out of its history, and it may be the one the site has. A new password that waits stays in Review, where the user can settle it. Tell them which login: only they can change it now. Once they have, ask for access again.";
const NO_ACCESS: &str = "No access yet: call vulti_request_access first.";
const NOT_ALLOWED: &str = "That login is not one the user allowed.";
const NO_LOGIN: &str = "No such login.";
const NO_INDEX: &str = "This login has no password at that index in its history.";
const ROTATION_OPEN: &str = "A rotation of this login is open: commit or abort it first.";

// ------------------------------------------------------ between app and core

/// What the app does next for a [`Call`]. (No `Debug`: some hold secrets.)
pub enum Step {
    /// Read the vault: [`Answer::Vault`], or [`Answer::Locked`].
    Read,
    /// Ask the user which logins the agent may change: [`Answer::Choice`].
    Ask(Ask),
    /// Ask the user whether a login may be filled on a site it did not have
    /// when they gave the access: [`Answer::Confirmed`]. A question for the
    /// user alone, in the app's own window.
    Confirm(NewSite),
    /// Make a new password: [`Answer::Password`].
    NewPassword(PasswordKind),
    /// Seal this as a proposal, a pending save: [`Answer::Vault`] as it is after.
    Propose(Zeroizing<Entry>),
    /// Save this entry: [`Answer::Done`]. Compared with what the vault has at
    /// the save, under its own lock: when a login is not as this call read it
    /// (the user edited it, or a sync did), [`Answer::Vault`] and nothing
    /// saved.
    Save(Zeroizing<Entry>),
    /// Settle a pending save, as this login's password or (`None`) thrown
    /// away: [`Answer::Done`].
    Resolve {
        record: String,
        keep_for: Option<String>,
    },
    /// The end of a tool call: the frame for the agent, empty for none.
    Reply(Zeroizing<Vec<u8>>),
    /// The end of a page's question: what goes into its form.
    Fill(Option<Fill>),
    /// The end of anything else.
    Done,
}

/// What came of a [`Step`].
pub enum Answer {
    Vault(Vault),
    Locked,
    Choice(Option<Choice>),
    /// Yes, no, or no answer.
    Confirmed(Option<bool>),
    Password(Secret),
    Done,
    /// It could not be done.
    Failed,
}

/// The unlocked vault, read for one step and wiped after it.
pub struct Vault {
    /// Which unlock this is: another number each time it is unlocked.
    session: u64,
    /// Which vault this is: what the app tells one from another by.
    id: Vec<u8>,
    /// The agent's kind of logins first, `logins` of them.
    entries: Vec<Entry>,
    logins: usize,
    pending: Vec<Pending>,
}

/// A save that waits in Review, as far as the tools need it.
pub struct Pending {
    pub record: String,
    pub host: String,
    pub username: String,
    pub password: Secret,
    /// An edit of a login, not a password alone.
    pub edit: bool,
    /// An edit that leaves the password as it is.
    pub keeps_password: bool,
    /// It sets the login's one-time code.
    pub totp: bool,
    pub saved_at: u64,
    /// The logins it is for.
    pub matches: Vec<String>,
    pub retire: bool,
    pub agent_change: bool,
}

/// A login as the agent sees it: no password.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Login {
    pub id: String,
    pub site: String,
    pub username: String,
    /// Days since the login last changed.
    pub age_days: u32,
    pub weak: bool,
    pub reused: bool,
    pub old: bool,
    pub start_url: Option<String>,
    /// Its 2FA when that is not a code Vulti holds.
    pub second_factor: Option<SecondFactor>,
    pub label: String,
    pub notes: String,
}

/// What the app shows the user when the agent asks for access.
pub struct Ask {
    pub reason: String,
    pub logins: Vec<Login>,
    /// Picked to start with: weak, reused or old.
    pub suggested: Vec<String>,
}

/// The user's answer: these logins, for this long.
pub struct Choice {
    pub ids: Vec<String>,
    pub minutes: u32,
}

/// The question before the first fill on a new site. It has the names the
/// user knew when they gave the access: the agent can change a login's.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct NewSite {
    pub username: String,
    pub old_site: String,
    pub new_site: String,
}

/// The password the agent asked for. The app makes it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PasswordKind {
    /// Random characters, or else words in the app's own style.
    pub characters: bool,
    /// How many: the app has its own least, most and usual.
    pub length: Option<u32>,
    pub symbols: bool,
}

/// What goes into a form on the login's site. (No `Debug`: passwords.)
pub struct Fill {
    pub rotation: String,
    /// A change-password form, or else a sign-in.
    pub change: bool,
    pub username: String,
    pub current: Secret,
    pub new: Secret,
    /// The login's one-time code now, for a sign-in.
    pub code: Option<Secret>,
}

/// What the extension says it filled: which fields, nothing typed.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Report {
    pub username: bool,
    pub current: bool,
    /// New-password fields filled.
    pub new: u32,
    pub code: bool,
    /// Why nothing was filled, one of [`REASONS`].
    pub reason: Option<String>,
    /// What the page did once the form was sent.
    pub after: Option<AfterSubmit>,
}

/// The page after the form was sent: its structure, no text.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct AfterSubmit {
    pub left_form: bool,
    pub error_shown: bool,
    pub asks_code: bool,
}

pub const REASONS: [&str; 5] = [
    "no_fields",
    "sign_up_form",
    "page_moved",
    "other_site_frame",
    "box_refused",
];

/// The access there is, for the app to show.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Access {
    pub until: u64,
    pub ids: Vec<String>,
}

impl Vault {
    pub fn new(session: u64, id: Vec<u8>, mut entries: Vec<Entry>, pending: Vec<Pending>) -> Self {
        entries.sort_by_key(|e| !is_login(e));
        let logins = entries.partition_point(is_login);
        Self {
            session,
            id,
            entries,
            logins,
            pending,
        }
    }

    /// An entry that is not deleted.
    fn entry(&self, id: &str) -> Option<&Entry> {
        self.entries.iter().find(|e| e.id == id && !e.deleted)
    }

    fn pending(&self, record: &str) -> Option<&Pending> {
        self.pending.iter().find(|p| p.record == record)
    }

    /// The logins an agent can be allowed, by site, username and id.
    fn logins(&self, now: u64, known: &Names) -> Vec<Login> {
        logins(&self.entries[..self.logins], now, known)
    }
}

impl Drop for Vault {
    fn drop(&mut self) {
        self.entries.iter_mut().for_each(Zeroize::zeroize);
    }
}

/// A login with a site and a password: not a file, an item, a code alone or a passkey.
fn is_login(e: &Entry) -> bool {
    e.is_live()
        && e.file.is_none()
        && e.item.is_none()
        && e.passkey.is_none()
        && !e.host.is_empty()
        && !e.password.is_empty()
}

/// The site and username the user had for a login, by its id.
type Names = HashMap<String, (String, String)>;

/// A password with a word of the login's own site or username in it is weaker,
/// and the agent can change both: scored with those it chose, `weak` would
/// tell it what is in the password. So one the user allowed is scored with
/// the names they had for it.
fn logins(entries: &[Entry], now: u64, known: &Names) -> Vec<Login> {
    let mut scored = Zeroizing::new(entries.to_vec());
    for e in scored.iter_mut() {
        if let Some((site, username)) = known.get(&e.id) {
            e.host.clone_from(site);
            e.username.clone_from(username);
        }
    }
    let report = health::analyze(&scored, now, &HashMap::new());
    let flagged: HashMap<&str, &health::LoginHealth> =
        report.logins.iter().map(|h| (h.id.as_str(), h)).collect();
    let mut out: Vec<Login> = entries
        .iter()
        .map(|e| {
            let h = flagged.get(e.id.as_str());
            Login {
                id: e.id.clone(),
                site: e.host.clone(),
                username: e.username.clone(),
                age_days: (now.saturating_sub(e.updated_at) / 86_400) as u32,
                weak: h.is_some_and(|h| h.weak.is_some()),
                reused: h.is_some_and(|h| h.reused > 1),
                old: h.is_some_and(|h| h.old),
                start_url: start_page(e),
                second_factor: e.second_factor.clone(),
                label: e.label.clone(),
                notes: e.notes.clone(),
            }
        })
        .collect();
    out.sort_by(|a, b| (&a.site, &a.username, &a.id).cmp(&(&b.site, &b.username, &b.id)));
    out
}

/// The logins of `entries` as an agent sees them.
pub fn agent_logins(entries: Vec<Entry>, now: u64) -> Vec<Login> {
    Vault::new(0, Vec::new(), entries, Vec::new()).logins(now, &Names::new())
}

/// Where an agent is told to start: the login page as it is shown when that
/// is on the login's own site, else the site's root; never the stored text.
fn start_page(e: &Entry) -> Option<String> {
    let site = site_of_login(&sites::clean(&e.host));
    let page = e.login_url.as_deref();
    page.and_then(|p| login_page::normalize_login_url(p, &sites::clean(&e.host)))
        .filter(|p| site.is_some() && normalize_host(&sites::clean(p)).ok() == site)
        .or_else(|| health::change_password_url(&e.host))
}

impl Login {
    fn problems(&self) -> u8 {
        self.weak as u8 + self.reused as u8 + self.old as u8
    }

    /// Worst first: most problems, then weak before reused before old, then
    /// the one longest unchanged.
    fn worst_first(a: &Login, b: &Login) -> std::cmp::Ordering {
        let key = |l: &Login| (l.problems(), l.weak, l.reused, l.old, l.age_days);
        let names = (&a.site, &a.username, &a.id).cmp(&(&b.site, &b.username, &b.id));
        key(b).cmp(&key(a)).then(names)
    }

    fn json(&self) -> Json {
        let mut o = object! {
            "login_id": Json::text(&*self.id),
            "site": Json::text(&*self.site),
            "username": Json::text(&*self.username),
            "password_age_days": Json::whole(self.age_days as usize),
            "weak": Json::Bool(self.weak),
            "reused": Json::Bool(self.reused),
            "old": Json::Bool(self.old),
        };
        if let Some(url) = &self.start_url {
            o.put("start_url", Json::text(&**url));
        }
        put_second_factor(&mut o, self.second_factor.as_ref());
        o.put("label", Json::text(&*self.label));
        o.put("notes", Json::text(&*self.notes));
        o
    }
}

fn put_second_factor(o: &mut Json, f: Option<&SecondFactor>) {
    if let Some(f) = f {
        o.put("second_factor", Json::text(&*f.method));
        o.put("second_factor_detail", Json::text(&*f.detail));
    }
}

// --------------------------------------------------------- what is remembered

#[derive(Clone, Copy, PartialEq, Eq)]
enum State {
    Started,
    Armed,
    Filled,
    Committed,
    Aborted,
    /// A sign-in check that filled its password.
    Done,
}

impl State {
    fn word(self) -> &'static str {
        match self {
            State::Started => "started",
            State::Armed => "armed",
            State::Filled => "filled",
            State::Committed => "committed",
            State::Aborted => "aborted",
            State::Done => "done",
        }
    }
}

/// One login's change of password, or a sign-in check (`check`): one fill
/// with a password Vulti holds, nothing new and nothing to commit.
#[derive(Clone)]
struct Rotation {
    id: String,
    login: String,
    host: String,
    username: String,
    current: Secret,
    new: Secret,
    /// The pending save that holds the new password.
    record: String,
    state: State,
    /// The form it was last armed for: a change of password, or a sign-in.
    change: bool,
    armed_until: Option<u64>,
    report: Option<Report>,
    /// Hosts of pages that asked for a fill while this was armed, on sites
    /// that are not the login's.
    asked_from: Vec<String>,
    /// Sites of the login's that asked and that the user has yet to allow.
    needs: Vec<String>,
    started_at: u64,
    /// The new password went into a form: the site may have it.
    change_filled: bool,
    /// Fills given to the browser that it has not said anything of yet.
    unreported: u32,
    /// Aborted, with the new password kept in Review: the site may have it.
    kept_for_review: bool,
    check: bool,
}

impl Rotation {
    fn open(&self) -> bool {
        matches!(self.state, State::Started | State::Armed | State::Filled)
    }

    /// Holds the login: nothing else changes it meanwhile.
    fn holds(&self, login: &str) -> bool {
        self.open() && !self.check && self.login == login
    }

    /// Whether the site may have the new password.
    fn site_may_have_it(&self) -> bool {
        self.change_filled || self.unreported > 0
    }

    /// Whether `report` is of a fill this gave. What the page did after the
    /// form was sent comes once more, after the report of its fill.
    fn gave(&self, report: &Report) -> bool {
        let told = report.after.is_some() && self.report.is_some();
        self.check || self.unreported > 0 || told
    }

    fn armed(&self, now: u64) -> bool {
        self.state == State::Armed && self.armed_until.is_some_and(|t| t > now)
    }

    fn end(&mut self, state: State) {
        self.state = state;
        self.armed_until = None;
        // A check that is over fills nothing more: a new one is begun.
        if self.check {
            self.forget();
        }
    }

    /// No form gets its passwords any more, and nothing is settled with them.
    fn forget(&mut self) {
        self.current.zeroize();
        self.new.zeroize();
    }

    fn json(&self) -> Json {
        let mut o = object! {
            "rotation_id": Json::text(&*self.id),
            "login_id": Json::text(&*self.login),
            "site": Json::text(&*self.host),
            "username": Json::text(&*self.username),
            "state": Json::text(self.state.word()),
            "form": Json::text(if self.change { "change" } else { "login" }),
        };
        if let Some(r) = &self.report {
            o.put("filled", r.json());
        }
        if self.check {
            o.put("kind", Json::text("sign-in check"));
        } else if self.state == State::Aborted {
            let became = if self.kept_for_review {
                "kept in Review for the user"
            } else {
                "dropped"
            };
            o.put("new_password", Json::text(became));
        }
        if !self.asked_from.is_empty() {
            o.put("other_sites_asked", texts(&self.asked_from));
        }
        if !self.needs.is_empty() {
            o.put("needs_confirmation", texts(&self.needs));
        }
        if self.kept_for_review {
            o.put("kept_for_review", Json::text("The site's change form had this new password, so the site may have it: Vulti keeps it in Review for the user to settle (Discard, or The site took it). Tell the user which login."));
        }
        if let Some(url) = health::change_password_url(&self.host) {
            o.put("start_url", Json::text(url));
        }
        o
    }
}

fn texts(list: &[String]) -> Json {
    Json::List(list.iter().map(|s| Json::text(&**s)).collect())
}

impl Report {
    fn json(&self) -> Json {
        let mut o = object! {
            "username": Json::Bool(self.username),
            "current_password": Json::Bool(self.current),
            "new_password_fields": Json::whole(self.new as usize),
            "code": Json::Bool(self.code),
        };
        if let Some(why) = &self.reason {
            o.put("reason", Json::text(&**why));
        }
        if let Some(a) = self.after {
            o.put(
                "after_submit",
                object! {
                    "left_form": Json::Bool(a.left_form),
                    "error_shown": Json::Bool(a.error_shown),
                    "asks_code": Json::Bool(a.asks_code),
                },
            );
        }
        o
    }
}

/// A login as it was when the user allowed the agent to use it, and what they
/// said of its sites since. Its password is filled on the sites it had then,
/// and on a new one once the user has said yes to it: the agent, or a page it
/// read, can move a login to any address (`vulti_set_site`).
#[derive(Clone, Default)]
struct Allowed {
    site: String,
    username: String,
    /// Where it is filled with no question.
    sites: BTreeSet<String>,
    /// Those and its alternate sites: a save made on one is its own.
    known: BTreeSet<String>,
    confirmed: BTreeSet<String>,
    refused: BTreeSet<String>,
    /// The sites it is on as the tools know it, and those the user has taken it
    /// off since: a tool asks before it goes back there.
    at: BTreeSet<String>,
    left: BTreeSet<String>,
    /// Questions about its sites that the user closed or said no to.
    asked: u32,
    /// Changes of its password by an agent.
    changed: u32,
    /// Usernames an agent tried to give it.
    names: u32,
}

impl Allowed {
    fn of(e: &Entry) -> Self {
        Self {
            site: e.host.clone(),
            username: e.username.clone(),
            // Not its alternate sites: any program could add one in a released
            // version, and the vault does not say who did.
            sites: site_of_login(&e.host).into_iter().collect(),
            known: sites_of(e).collect(),
            at: sites_of(e).collect(),
            ..Self::default()
        }
    }

    fn may_fill_on(&self, site: &str) -> bool {
        !self.left.contains(site) && (self.sites.contains(site) || self.confirmed.contains(site))
    }

    /// `e` as it is now: what no tool changed in where it is, the user did.
    fn look(&mut self, e: &Entry) {
        let now: BTreeSet<String> = sites_of(e).collect();
        self.left.retain(|s| !now.contains(s));
        for gone in self.at.difference(&now) {
            // A yes is for as long as the login is there.
            self.confirmed.remove(gone);
            self.left.insert(gone.clone());
        }
        self.at = now;
    }

    /// The user said yes to `site`.
    fn confirm(&mut self, site: &str) {
        self.confirmed.insert(site.to_owned());
        self.left.remove(site);
    }

    /// Why `site` is asked about.
    fn why(&self, site: &str) -> String {
        if self.left.contains(site) {
            return format!("the user has taken this login off {site} since they gave you access");
        }
        if self.at.contains(site) {
            return format!("{site} is only an alternate site of this login, and the user has not allowed it in this access");
        }
        format!(
            "this login was on {} when the user gave you access",
            self.site
        )
    }

    /// Whether `e` is where the user had it.
    fn had(&self, e: &Entry) -> bool {
        e.host == self.site || site_of_login(&e.host).is_some_and(|s| self.sites.contains(&s))
    }
}

/// The sites a login is filled on: its own, and its alternate sites.
fn sites_of(e: &Entry) -> impl Iterator<Item = String> + '_ {
    let alternate = e.alt_hosts.iter().filter_map(|a| normalize_host(a).ok());
    site_of_login(&e.host).into_iter().chain(alternate)
}

/// The passwords in `e`'s history.
fn past(e: &Entry) -> Vec<Secret> {
    let past = e.password_history.iter();
    past.map(|p| Zeroizing::new(p.password.clone())).collect()
}

/// When each password of `e`'s history was replaced: what tells after a lock,
/// with no password kept, whether it is the same list as before.
fn dates(e: &Entry) -> Vec<u64> {
    e.password_history.iter().map(|p| p.replaced_at).collect()
}

/// Whether `e` was given another password since its history had the dates
/// `was`, and nothing else happened to it: those are there under new ones. Not
/// when they are in another way, as after a merge, which can come of an
/// agent's password too.
fn set_since(was: &[u64], e: &Entry) -> bool {
    let now = dates(e);
    // With two of one second there is no telling which are new.
    let distinct = now.iter().collect::<BTreeSet<_>>().len() == now.len();
    distinct
        && (1..now.len()).any(|new| {
            now.len() == PASSWORD_HISTORY.min(was.len() + new) && was.starts_with(&now[new..])
        })
}

/// The password that leaves `e`'s history when it is given `new` (`None`: one
/// it never had). Said by the passwords themselves: a merge dates and sorts
/// the history anew.
fn pushed_out<'a>(e: &'a Entry, new: Option<&str>) -> Option<&'a str> {
    let past = e.password_history.iter().map(|p| &*p.password);
    let mut kept: Vec<&str> = Vec::new();
    for p in std::iter::once(&*e.password).chain(past) {
        if !p.is_empty() && Some(p) != new && !kept.contains(&p) {
            kept.push(p);
        }
    }
    kept.get(PASSWORD_HISTORY).copied()
}

/// What the user allowed: these logins, until then, in this vault.
struct Grant {
    /// Another number for each access given.
    number: u64,
    logins: BTreeMap<String, Allowed>,
    until: u64,
    vault: Vec<u8>,
    /// The unlock it works in. A lock pauses it, and the next unlock of the
    /// same vault takes it on. It ends with the app: what the tools remember
    /// of it is not kept.
    session: u64,
}

/// Passwords agents gave a login since the user last did, over several accesses.
#[derive(Default)]
struct Changed {
    count: u32,
    /// The last of them: with another one there, the user has set theirs. Gone
    /// after a lock or the end of the access, as a rotation's passwords are;
    /// then it is the one the login has at the next look.
    last: Option<Secret>,
    /// The dates of its history when `last` was last seen there.
    dates: Option<Vec<u64>>,
}

#[derive(Default)]
struct Held {
    grant: Option<Grant>,
    /// In the order they were started.
    rotations: Vec<Rotation>,
    /// Entries this access's agent made: it may retire them again.
    made: BTreeSet<String>,
    /// Logins an agent moved to another site, as the user had them: a later
    /// access does not take the new site for one of theirs.
    moved: BTreeMap<String, Allowed>,
    /// Usernames an agent gave, by login, for as long as it has them: the
    /// user's own, and the agent's. A later access goes by the user's.
    named: BTreeMap<String, (String, String)>,
    /// Pending saves that hold a rotation's new password, and the login each
    /// was made for. They outlive the rotation (a lock, the end of the
    /// access), so that no other login can be made to look like theirs.
    made_for: BTreeMap<String, String>,
    /// The passwords in each allowed login's history when the user gave the
    /// access, or the first of those since they set its password: an agent's
    /// change pushes out no other. Not there after a lock.
    past: BTreeMap<String, Vec<Secret>>,
    changed_by: BTreeMap<String, Changed>,
    /// How many accesses were given.
    grants: u64,
    /// How often the vault locked.
    locks: u64,
    /// The user is being asked something.
    asking: bool,
    /// Changes of logins begun and ended, and those the app is at.
    changes: u64,
    changing: u32,
    /// Something the app shows or keeps is not as it last read it.
    changed: bool,
}

impl Held {
    fn rotation(&mut self, id: &str) -> Result<&mut Rotation, Stop> {
        let mut all = self.rotations.iter_mut();
        all.find(|r| r.id == id)
            .ok_or(Stop::say("No such rotation."))
    }

    fn allowed(&self, login: &str) -> Option<&Allowed> {
        self.grant.as_ref()?.logins.get(login)
    }

    fn allowed_mut(&mut self, login: &str) -> Option<&mut Allowed> {
        self.grant.as_mut()?.logins.get_mut(login)
    }

    /// The logins of `v` as the user had them, before an agent changed any.
    fn names(&self, v: &Vault) -> Names {
        let named = self.named.iter().filter_map(|(id, (users, _))| {
            let e = v.entry(id).filter(|e| self.users_name(e).is_some())?;
            Some((id.clone(), (e.host.clone(), users.clone())))
        });
        let allowed = self.grant.iter().flat_map(|g| &g.logins);
        let all = self.moved.iter().chain(allowed);
        let all = all.map(|(id, a)| (id.clone(), (a.site.clone(), a.username.clone())));
        named.chain(all).collect()
    }

    /// The user's name for `e`, if the one it has is an agent's.
    fn users_name(&self, e: &Entry) -> Option<&String> {
        let (users, given) = self.named.get(&e.id)?;
        (*given == e.username).then_some(users)
    }

    /// An agent changed login `id`'s name from `was` to `given`.
    fn name(&mut self, id: &str, was: &str, given: &str) {
        let users = match self.named.remove(id) {
            Some((users, last)) if last == was => users,
            _ => was.to_owned(),
        };
        self.set_name(id, users, given);
    }

    /// Login `id` is `given` by an agent, and was the user's `users`.
    fn set_name(&mut self, id: &str, users: String, given: &str) {
        self.named.remove(id);
        if users != given {
            let names = (users, given.to_owned());
            self.named.insert(id.to_owned(), names);
        }
    }

    /// The agent changes where the login is: how the user had it is kept.
    fn remember(&mut self, login: &str) {
        if let Some(a) = self.allowed(login).cloned() {
            self.moved.entry(login.to_owned()).or_insert(a);
        }
    }

    /// The vault as it is, read with no change since or under way.
    fn look(&mut self, v: &Vault) {
        for (id, a) in self.grant.iter_mut().flat_map(|g| &mut g.logins) {
            if let Some(e) = v.entry(id) {
                a.look(e);
                // Back where the user had it: what they do from there is theirs.
                if self.moved.get(id).is_some_and(|m| m.site == e.host) {
                    self.moved.remove(id);
                }
            }
        }
    }

    /// How many passwords agents have given `e` since the user last did. `now`:
    /// `e` is as it is now, with no change under way.
    fn by_agents(&mut self, e: &Entry, now: bool) -> u32 {
        let Some(c) = self.changed_by.get_mut(&e.id) else {
            return 0;
        };
        if !now {
            return c.count;
        }
        let users = match &c.last {
            Some(last) => **last != e.password,
            None => c.dates.as_deref().is_some_and(|was| set_since(was, e)),
        };
        if users {
            self.changed_by.remove(&e.id);
            return 0;
        }
        c.last = Some(Zeroizing::new(e.password.clone()));
        c.dates = Some(dates(e));
        c.count
    }

    /// A new access to these logins, as the user saw them (`seen`) and as they
    /// are now.
    fn keep_past(&mut self, seen: &[&Entry], after: &Vault, now: bool) {
        let mut past_of = BTreeMap::new();
        for e in seen {
            let first = self.past.remove(&e.id);
            let agents = self.by_agents(after.entry(&e.id).unwrap_or(e), now) > 0;
            let first = first.filter(|_| agents).unwrap_or_else(|| past(e));
            past_of.insert(e.id.clone(), first);
        }
        self.past = past_of;
        for (id, c) in &mut self.changed_by {
            if !self.past.contains_key(id) {
                c.last = None;
            }
        }
    }

    /// No password is kept that no page is to get.
    fn forget_passwords(&mut self) {
        self.past.clear();
        for c in self.changed_by.values_mut() {
            c.last = None;
        }
    }

    /// `e` as the user allows it now, `after` it as it is once they have
    /// answered: an agent can move it while they read.
    fn allow(&mut self, e: &Entry, after: Option<&Entry>) -> Allowed {
        let now = Allowed {
            username: self.users_name(e).unwrap_or(&e.username).clone(),
            ..Allowed::of(e)
        };
        if now.username == e.username {
            self.named.remove(&e.id);
        }
        let elsewhere = |m: &&Allowed| !m.had(e) || after.is_some_and(|e| !m.had(e));
        let Some(before) = self.moved.get(&e.id).filter(elsewhere) else {
            self.moved.remove(&e.id);
            return now;
        };
        Allowed {
            site: before.site.clone(),
            username: before.username.clone(),
            sites: before.sites.clone(),
            known: before
                .known
                .union(&now.known.difference(&now.sites).cloned().collect())
                .cloned()
                .collect(),
            at: now.at,
            ..Allowed::default()
        }
    }

    fn holds(&self, login: &str) -> bool {
        self.rotations.iter().any(|r| r.holds(login))
    }

    /// Ends the sign-in checks of `login`. Of those that are over, the last
    /// one alone is kept, for its status.
    fn end_checks(&mut self, login: &str) {
        let its = |r: &Rotation| r.check && r.login == login;
        let Some(last) = self.rotations.iter().rposition(its) else {
            return;
        };
        if self.rotations[last].open() {
            self.rotations[last].end(State::Aborted);
        }
        let mut at = 0;
        self.rotations.retain(|r| {
            at += 1;
            !its(r) || at - 1 == last
        });
    }

    /// The sign-in checks whose time ran out let go of their password.
    fn tidy_checks(&mut self, now: u64) {
        for r in &mut self.rotations {
            if r.check && r.armed_until.is_none_or(|t| t <= now) {
                r.forget();
            }
        }
    }

    /// Ends the open rotations begun before `before` whose new password no
    /// form got, and gives their pending saves, to be thrown away.
    fn drop_unfilled(&mut self, before: u64) -> Vec<String> {
        let open = self.rotations.iter_mut().filter(|r| r.open());
        let gone = open.filter(|r| !r.site_may_have_it() && r.started_at < before);
        gone.map(|r| {
            r.end(State::Aborted);
            r.forget();
            r.record.clone()
        })
        .collect()
    }
}

/// Everything the tools remember: the access, and the rotations with their
/// passwords. Shared by the calls under way.
#[derive(Clone, Default)]
pub struct AgentTools {
    held: Arc<Mutex<Held>>,
    /// The app's version, which `initialize` gives.
    version: Arc<str>,
}

impl AgentTools {
    pub fn new(version: &str) -> Self {
        Self {
            held: Arc::default(),
            version: version.into(),
        }
    }

    fn held(&self) -> MutexGuard<'_, Held> {
        self.held.lock().unwrap_or_else(PoisonError::into_inner)
    }

    /// One frame from the agent: a JSON-RPC message.
    pub fn frame(&self, body: &[u8]) -> Call {
        let asked = mcp::read(body);
        self.call(|run| async move { Step::Reply(mcp::answer(&run, asked).await) })
    }

    /// A page on `host`, in the browser, has a password form.
    pub fn fill(&self, host: String) -> Call {
        self.call(|run| async move { Step::Fill(run.fill(&host).await) })
    }

    /// The user ends the access.
    pub fn end(&self) -> Call {
        self.call(|run| async move {
            run.end().await;
            Step::Done
        })
    }

    fn call<F: Future<Output = Step> + Send + 'static>(&self, f: impl FnOnce(Run) -> F) -> Call {
        let port = Arc::new(Mutex::new(Port::default()));
        let run = Run {
            tools: self.clone(),
            port: port.clone(),
            read_at: AtomicU64::new(0),
            unlocked: AtomicU64::new(0),
        };
        Call {
            work: Some(Box::pin(f(run))),
            port,
        }
    }

    /// The extension says what it filled for `rotation`: only from a helper
    /// that a browser started, as for [`fill`](Self::fill).
    pub fn filled(&self, rotation: &str, report: Report, now: u64) {
        let mut held = self.held();
        let Ok(r) = held.rotation(rotation) else {
            return;
        };
        // A sign-in check is done once a password went in; what the page did
        // after the form was sent comes later, and is kept.
        if r.state == State::Done && report.after.is_some() {
            r.report = Some(report);
            return;
        }
        if !r.open() || !r.gave(&report) {
            return;
        }
        // Whenever the report comes, and whatever form it was armed for (a
        // reset page has new-password boxes too): the site may have it.
        if report.after.is_none() {
            r.unreported = r.unreported.saturating_sub(1);
        }
        if report.new > 0 && !r.check {
            r.change_filled = true;
        }
        if r.state != State::Filled {
            return;
        }
        let current = report.current;
        let nothing = !current && report.new == 0;
        r.report = Some(report);
        if r.check && current {
            r.end(State::Done);
        } else if nothing && r.armed_until.is_some_and(|t| t > now) {
            // Armed for the rest of its time: the sign-in's next step.
            r.state = State::Armed;
        } else {
            r.armed_until = None;
        }
    }

    /// The vault locked: the passwords are wiped now. What has to be thrown
    /// away is, at the next unlock.
    pub fn locked(&self) {
        let mut held = self.held();
        for r in &mut held.rotations {
            r.current.zeroize();
            r.new.zeroize();
        }
        held.forget_passwords();
        held.locks += 1;
    }

    pub fn access(&self) -> Option<Access> {
        self.held().grant.as_ref().map(|g| Access {
            until: g.until,
            ids: g.logins.keys().cloned().collect(),
        })
    }

    /// Whether the access or the rotations changed since this was last asked.
    pub fn take_changed(&self) -> bool {
        std::mem::take(&mut self.held().changed)
    }
}

// --------------------------------------------------------------- a call's way

#[derive(Default)]
struct Port {
    now: u64,
    step: Option<Step>,
    answer: Option<Answer>,
}

/// A tool call, a page's question or an end of access, under way. Dropped
/// before its end, it stops where it is.
pub struct Call {
    work: Option<Pin<Box<dyn Future<Output = Step> + Send>>>,
    port: Arc<Mutex<Port>>,
}

impl Call {
    /// What to do next, `now` (Unix milliseconds), after `answer` to the last
    /// step ([`Answer::Done`] at first). After the last step: [`Step::Done`].
    pub fn next(&mut self, answer: Answer, now: u64) -> Step {
        let port = || self.port.lock().unwrap_or_else(PoisonError::into_inner);
        let Some(work) = &mut self.work else {
            return Step::Done;
        };
        {
            let mut port = port();
            port.now = now;
            port.answer = Some(answer);
        }
        match work.as_mut().poll(&mut Context::from_waker(Waker::noop())) {
            Poll::Ready(last) => {
                self.work = None;
                last
            }
            Poll::Pending => port().step.take().unwrap_or(Step::Done),
        }
    }
}

/// Why a tool stops: words for the agent.
enum Stop {
    Say(String),
    /// The app could not do a step.
    Failed,
    NoTool,
}

impl Stop {
    fn say(s: impl Into<String>) -> Self {
        Stop::Say(s.into())
    }
}

type Done<T> = Result<T, Stop>;

fn refuse<T>(why: impl Into<String>) -> Done<T> {
    Err(Stop::say(why))
}

/// While it lives, the user is being asked.
struct Asking(AgentTools);

impl Drop for Asking {
    fn drop(&mut self) {
        self.0.held().asking = false;
    }
}

/// While it lives, the app changes a login.
struct Changing(AgentTools);

impl Drop for Changing {
    fn drop(&mut self) {
        let mut held = self.0.held();
        held.changing -= 1;
        held.changes += 1;
    }
}

struct Run {
    tools: AgentTools,
    port: Arc<Mutex<Port>>,
    /// `Held::changes` when this call last read the vault.
    read_at: AtomicU64,
    /// How many locks there were at that.
    unlocked: AtomicU64,
}

impl Run {
    fn held(&self) -> MutexGuard<'_, Held> {
        self.tools.held()
    }

    fn port(&self) -> MutexGuard<'_, Port> {
        self.port.lock().unwrap_or_else(PoisonError::into_inner)
    }

    fn now(&self) -> u64 {
        self.port().now
    }

    fn seconds(&self) -> u64 {
        self.now() / 1000
    }

    async fn app(&self, step: Step) -> Answer {
        let mut step = Some(step);
        std::future::poll_fn(|_| {
            let mut port = self.port();
            match step.take() {
                Some(s) => {
                    port.step = Some(s);
                    Poll::Pending
                }
                None => port.answer.take().map_or(Poll::Pending, Poll::Ready),
            }
        })
        .await
    }

    async fn read(&self) -> Option<Vault> {
        {
            let held = self.held();
            self.read_at.store(held.changes, Relaxed);
            self.unlocked.store(held.locks, Relaxed);
        }
        match self.app(Step::Read).await {
            Answer::Vault(v) => Some(v),
            _ => None,
        }
    }

    /// Whether there was no lock since this call last read the vault: a lock
    /// has wiped the passwords, and none it read is remembered after it.
    fn still_unlocked(&self, held: &Held) -> Done<()> {
        if held.locks != self.unlocked.load(Relaxed) {
            return refuse(LOCKED);
        }
        Ok(())
    }

    async fn done(&self, step: Step) -> Done<()> {
        match self.app(step).await {
            Answer::Done => Ok(()),
            Answer::Locked => refuse(LOCKED),
            // Not as it was read: nothing was saved.
            Answer::Vault(_) => refuse(MEANWHILE),
            _ => Err(Stop::Failed),
        }
    }

    /// A step that changes a login. Not while another is at one; nor, for one
    /// made `from_read`, once a login has changed since this call read it.
    /// `password_of`: the login whose password it changes, which counts.
    async fn change(
        &self,
        step: Step,
        from_read: bool,
        password_of: Option<(&str, &Secret)>,
    ) -> Done<()> {
        let (changing, was) = {
            let mut held = self.held();
            if password_of.is_some() {
                self.still_unlocked(&held)?;
            }
            let read_at = self.read_at.load(Relaxed);
            if held.changing > 0 || from_read && held.changes != read_at {
                return refuse(MEANWHILE);
            }
            held.changing += 1;
            held.changes += 1;
            let was = password_of.and_then(|(id, new)| {
                if let Some(a) = held.allowed_mut(id) {
                    a.changed += 1;
                }
                let c = held.changed_by.entry(id.to_owned()).or_default();
                c.count += 1;
                c.dates = None;
                c.last.replace(new.clone())
            });
            // Its own change is no reason to refuse its next.
            self.read_at.store(read_at + 2, Relaxed);
            (Changing(self.tools.clone()), was)
        };
        let done = self.done(step).await;
        if let (Err(_), Some((id, _))) = (&done, password_of) {
            let mut held = self.held();
            if let Some(a) = held.allowed_mut(id) {
                a.changed = a.changed.saturating_sub(1);
            }
            if let Some(c) = held.changed_by.get_mut(id) {
                c.count = c.count.saturating_sub(1);
                // Not back after a lock.
                c.last = c.last.take().and(was);
            }
            held.changed_by.retain(|_, c| c.count > 0);
        }
        drop(changing);
        if let (Ok(()), Some((id, _))) = (&done, password_of) {
            // How its history looks with that one in it.
            if let Some(v) = self.read().await {
                let mut held = self.held();
                let now = held.changing == 0 && held.changes == self.read_at.load(Relaxed);
                if self.still_unlocked(&held).is_ok() {
                    v.entry(id).map(|e| held.by_agents(e, now));
                }
            }
        }
        done
    }

    /// Whether an agent may change `e`'s password once more in this access.
    /// Its history is all there is of the password the site has, if it took
    /// none of the new ones; and it may have taken any of them.
    /// `new`: the password, when it is made already.
    fn may_change(&self, e: &Entry, new: Option<&str>) -> Done<()> {
        let mut held = self.held();
        self.still_unlocked(&held)?;
        let Some(a) = held.allowed(&e.id) else {
            return refuse(NOT_ALLOWED);
        };
        if a.changed >= MOST_CHANGES {
            return refuse(changed_enough());
        }
        let now = held.changing == 0 && held.changes == self.read_at.load(Relaxed);
        if held.by_agents(e, now) as usize >= PASSWORD_HISTORY {
            return refuse(HISTORY_YOURS);
        }
        let past = held.past.get(&e.id);
        let free = |p: &str| past.is_some_and(|past| past.iter().any(|q| **q == p));
        if pushed_out(e, new).is_some_and(|p| !free(p)) {
            return refuse(HISTORY_FULL);
        }
        Ok(())
    }

    /// Saves `e` as changed now.
    async fn save(&self, e: &mut Entry) -> Done<()> {
        e.updated_at = self.seconds().max(e.updated_at + 1);
        let step = Step::Save(Zeroizing::new(e.clone()));
        self.change(step, true, None).await
    }

    async fn throw_away(&self, v: &mut Vault, records: Vec<String>) {
        for record in records {
            if v.pending(&record).is_none() {
                continue;
            }
            v.pending.retain(|p| p.record != record);
            let away = Step::Resolve {
                record: record.clone(),
                keep_for: None,
            };
            // One that cannot be now stays in Review, for the user.
            if self.done(away).await.is_ok() {
                self.held().made_for.remove(&record);
            }
        }
    }

    // ---------------------------------------------------------------- access

    /// The vault, while the access holds.
    async fn granted(&self) -> Done<Vault> {
        let Some(until) = self.held().grant.as_ref().map(|g| g.until) else {
            return refuse(NO_ACCESS);
        };
        if self.now() >= until {
            self.end().await;
            return refuse("Access ended: its time ran out. Ask again.");
        }
        let Some(mut v) = self.read().await else {
            return refuse(LOCKED);
        };
        let abandoned = self.now().saturating_sub(ABANDON_MS);
        let away = {
            let mut held = self.held();
            held.tidy_checks(self.now());
            let held = &mut *held;
            if held.changing == 0 && held.changes == self.read_at.load(Relaxed) {
                held.look(&v);
            }
            let Some(g) = &held.grant else {
                return refuse(NO_ACCESS);
            };
            if g.session == v.session {
                Some(held.drop_unfilled(abandoned))
            } else if g.vault == v.id {
                // Unlocked again: the rotations from before the lock end. What
                // a form got stays a pending save for the user.
                if let Some(g) = &mut held.grant {
                    g.session = v.session;
                }
                let away = held.drop_unfilled(u64::MAX);
                held.rotations.clear();
                Some(away)
            } else {
                None
            }
        };
        let Some(away) = away else {
            self.end().await;
            return refuse("Access ended: another vault is open. Ask again.");
        };
        self.throw_away(&mut v, away).await;
        Ok(v)
    }

    /// Ends the access. A new password no form got is thrown away: the site
    /// has the old one. One that a form got stays a pending save.
    async fn end(&self) {
        {
            let held = self.held();
            if held.grant.is_none() && held.rotations.is_empty() {
                return;
            }
        }
        let vault = self.read().await;
        let away = {
            let mut held = self.held();
            let away = held.drop_unfilled(u64::MAX);
            held.grant = None;
            held.rotations.clear();
            held.made.clear();
            held.forget_passwords();
            held.changed = true;
            away
        };
        if let Some(mut v) = vault {
            self.throw_away(&mut v, away).await;
        }
    }

    /// One question on the screen at a time.
    fn asking(&self) -> Option<Asking> {
        let mut held = self.held();
        let free = !std::mem::replace(&mut held.asking, true);
        free.then(|| Asking(self.tools.clone()))
    }

    /// Asks the user which logins the agent may change.
    async fn request_access(&self, reason: &str) -> Done<Json> {
        const NO: &str = "The user did not allow it.";
        let Some(v) = self.read().await else {
            return refuse(LOCKED);
        };
        let known = {
            let mut held = self.held();
            if held.changing == 0 && held.changes == self.read_at.load(Relaxed) {
                held.look(&v);
            }
            held.names(&v)
        };
        let all = v.logins(self.seconds(), &known);
        if all.is_empty() {
            return refuse("This vault has no logins with a password.");
        }
        let suggested = all.iter().filter(|l| l.problems() > 0);
        let ask = Ask {
            reason: cut(reason, 500).to_owned(),
            suggested: suggested.map(|l| l.id.clone()).collect(),
            logins: all.clone(),
        };
        let choice = {
            let Some(_asking) = self.asking() else {
                return refuse(NO);
            };
            match self.app(Step::Ask(ask)).await {
                Answer::Choice(Some(c)) if !c.ids.is_empty() => c,
                _ => return refuse(NO),
            }
        };
        // It may have locked while the user read.
        let after = self.read().await;
        let Some(mut after) = after.filter(|a| a.session == v.session) else {
            return refuse(LOCKED);
        };
        let picked: BTreeSet<String> = choice.ids.into_iter().collect();
        let allowed: Vec<Login> = all.into_iter().filter(|l| picked.contains(&l.id)).collect();
        let minutes = choice.minutes.clamp(1, MAX_MINUTES);
        let until = self.now() + u64::from(minutes) * 60_000;
        let away = {
            let mut held = self.held();
            self.still_unlocked(&held)?;
            let held = &mut *held;
            held.grants += 1;
            // As the user saw them: before the question, not after it.
            let logins: Vec<_> = allowed.iter().filter_map(|l| v.entry(&l.id)).collect();
            let now = held.changing == 0 && held.changes == self.read_at.load(Relaxed);
            held.keep_past(&logins, &after, now);
            let logins: BTreeMap<_, _> = logins
                .into_iter()
                .map(|e| (e.id.clone(), held.allow(e, after.entry(&e.id))))
                .collect();
            let before = held.grant.as_ref().map(|g| g.session);
            let same_unlock = before == Some(v.session);
            // The rotations of the logins picked again go on. The others end,
            // and so do those from before a lock: their passwords are wiped.
            let goes_on = |r: &Rotation| same_unlock && logins.contains_key(&r.login);
            let (on, over): (Vec<_>, Vec<_>) = held.rotations.drain(..).partition(goes_on);
            held.rotations = on;
            held.grant = Some(Grant {
                number: held.grants,
                logins,
                until,
                vault: v.id.clone(),
                session: v.session,
            });
            held.made.clear();
            held.changed = true;
            let unfilled = over.iter().filter(|r| r.open() && !r.site_may_have_it());
            unfilled.map(|r| r.record.clone()).collect()
        };
        self.throw_away(&mut after, away).await;
        let mut out = listing(allowed, &object! {})?;
        out.put("until", Json::text(utc(until / 1000)));
        Ok(out)
    }

    fn allows(&self, id: &str) -> bool {
        self.held().allowed(id).is_some()
    }

    /// The sites of `e` whose pages asked while it was armed, and got nothing
    /// because the user has yet to allow them.
    fn new_sites_asked(&self, e: &Entry) -> Vec<String> {
        let held = self.held();
        let its = held.rotations.iter().filter(|r| r.login == e.id);
        let asked: BTreeSet<&String> = its.flat_map(|r| &r.needs).collect();
        sites_of(e).filter(|s| asked.contains(s)).collect()
    }

    /// The user was asked about `login` in access `number` and did not say yes.
    /// Closing a question is an answer in the end: an agent that asks until it
    /// gets the one it wants, for the same site or another, is not let to.
    fn count_question(&self, login: &str, number: Option<u64>) {
        let mut held = self.held();
        if held.grant.as_ref().map(|g| g.number) == number {
            if let Some(a) = held.allowed_mut(login) {
                a.asked += 1;
            }
        }
    }

    /// Asks the user whether `login` may be on `site`: the access it was asked
    /// in, and their answer. `None`: they allowed it already. An error when
    /// they said no, or were asked often enough.
    async fn ask_about(
        &self,
        login: &str,
        site: &str,
        host: &str,
    ) -> Done<Option<(Option<u64>, Option<bool>)>> {
        let (number, question) = {
            let held = self.held();
            let Some(a) = held.allowed(login) else {
                return refuse(NOT_ALLOWED);
            };
            if a.may_fill_on(site) {
                return Ok(None);
            }
            if a.refused.contains(site) {
                return refuse(not_allowed_on(a, site));
            }
            if a.asked >= MOST_ASKED {
                return refuse(asked_enough(a, site));
            }
            let question = NewSite {
                username: a.username.clone(),
                old_site: if a.left.contains(site) { host } else { &a.site }.to_owned(),
                new_site: site.to_owned(),
            };
            (held.grant.as_ref().map(|g| g.number), question)
        };
        // Another question is on the screen: this one is not put, nor counted.
        let Some(_asking) = self.asking() else {
            return Ok(Some((number, None)));
        };
        let answer = match self.app(Step::Confirm(question)).await {
            Answer::Confirmed(answer) => answer,
            _ => None,
        };
        if answer != Some(true) {
            self.count_question(login, number);
        }
        Ok(Some((number, answer)))
    }

    /// Before a tool moves login `e` to `site`, which it is not on: asks the
    /// user, unless it is one of its own. The user's Get and AutoFill go
    /// where the login goes. The login as it is after the answer.
    async fn confirm_move(
        &self,
        v: Vault,
        e: Zeroizing<Entry>,
        site: &str,
    ) -> Done<(Vault, Zeroizing<Entry>)> {
        let Some((number, answer)) = self.ask_about(&e.id, site, &e.host).await? else {
            return Ok((v, e));
        };
        // The question can have taken minutes.
        let (v, now) = self.editable(&e.id).await?;
        let mut held = self.held();
        let same = held.grant.as_ref().map(|g| g.number) == number && now.host == e.host;
        let Some(a) = held.allowed_mut(&e.id).filter(|_| same) else {
            return refuse("The access or the login changed while the user was asked. Ask again.");
        };
        let why = match answer {
            Some(true) => {
                a.confirm(site);
                None
            }
            Some(false) => {
                a.refused.insert(site.to_owned());
                Some(not_allowed_on(a, site))
            }
            None if a.asked >= MOST_ASKED => Some(asked_enough(a, site)),
            None => Some(format!("Nothing is moved yet: {}. Only the user can allow it on {site}, in the Vulti app, and they have not. Ask them, then call this again.", a.why(site))),
        };
        held.changed = true;
        drop(held);
        why.map_or(Ok((v, now)), refuse)
    }

    /// Whether the password of `login` may go to `host`'s site: asks the user
    /// about it if it is new, and about those of its alternate sites that
    /// `asked`. The question can take minutes: `true` if there was one, and
    /// everything read before it is to be read again.
    async fn confirm(&self, login: &str, host: &str, asked: Vec<String>) -> Done<bool> {
        let mut answered = false;
        let own = site_of_login(host);
        let own_first = own.iter().map(|s| (s.clone(), true));
        let alternate = asked.into_iter().map(|s| (s, false));
        for (site, own) in own_first.chain(alternate) {
            let (number, answer) = match self.ask_about(login, &site, host).await {
                Ok(None) => continue,
                Ok(Some(asked)) => asked,
                Err(why) if own => return Err(why),
                Err(_) => continue,
            };
            answered = true;
            // The access may have ended meanwhile, and the login moved.
            let v = self.granted().await?;
            let mut held = self.held();
            let there = v
                .entry(login)
                .is_some_and(|e| sites_of(e).any(|s| s == site));
            let same = held.grant.as_ref().map(|g| g.number) == number && there;
            let Some(a) = held.allowed_mut(login).filter(|_| same) else {
                return refuse(
                    "The access or the login changed while the user was asked. Ask again.",
                );
            };
            match answer {
                Some(true) => {
                    a.confirm(&site);
                    if own {
                        held.moved.remove(login);
                    }
                    held.changed = true;
                }
                Some(false) => {
                    a.refused.insert(site.clone());
                    let why = not_allowed_on(a, &site);
                    held.changed = true;
                    if own {
                        return refuse(why);
                    }
                }
                _ if own && a.asked >= MOST_ASKED => return refuse(asked_enough(a, &site)),
                _ if own => return refuse(format!("Nothing is filled yet: this login was on {} when the user gave you access, and is on {site} now. Only the user can allow its password on a new site, in the Vulti app, and they have not. Ask them, then call this again.", a.site)),
                _ => {}
            }
        }
        Ok(answered)
    }

    /// A login the user allowed.
    async fn allowed(&self, id: &str) -> Done<(Vault, Zeroizing<Entry>)> {
        let v = self.granted().await?;
        if !self.allows(id) {
            return refuse(NOT_ALLOWED);
        }
        let Some(e) = v.entry(id) else {
            return refuse(NO_LOGIN);
        };
        let e = Zeroizing::new(e.clone());
        Ok((v, e))
    }

    /// One to change, with no rotation open: that would put the site and the
    /// username back as they were.
    async fn editable(&self, id: &str) -> Done<(Vault, Zeroizing<Entry>)> {
        let (v, e) = self.allowed(id).await?;
        if e.item.is_some() || e.file.is_some() {
            return refuse(NO_LOGIN);
        }
        self.not_rotating(id)?;
        Ok((v, e))
    }

    /// Whether an agent may choose this username for `e`. Which others its site
    /// has is not for it to find out by trying one after the other.
    fn may_name(&self, v: &Vault, e: &Entry, username: &str) -> Done<()> {
        self.none_waits(v, e, &e.host, username, None)?;
        if username == e.username {
            return Ok(());
        }
        if let Some(a) = self.held().allowed_mut(&e.id) {
            if a.names >= MOST_NAMES {
                return refuse(NOT_DONE);
            }
            a.names += 1;
        }
        self.not_taken(v, e, &e.host, username)
    }

    /// Whether `e` may get this site and username: its new password that an
    /// agent made is found by those it has, and dropped when no login has them.
    /// So is an edit with a 2FA setup key: of two with no login one key is
    /// left. `but`: not the edit that is being kept.
    fn none_waits(
        &self,
        v: &Vault,
        e: &Entry,
        host: &str,
        username: &str,
        but: Option<&str>,
    ) -> Done<()> {
        if host == e.host && username == e.username {
            return Ok(());
        }
        let held = self.held();
        let its = |p: &&Pending| {
            p.agent_change
                && (p.matches.contains(&e.id) || held.made_for.get(&p.record) == Some(&e.id))
        };
        if v.pending.iter().any(|p| its(&p)) {
            return refuse(NEW_WAITS);
        }
        let code = |p: &Pending| p.totp && Some(&*p.record) != but && p.matches.contains(&e.id);
        if v.pending.iter().any(code) {
            return refuse(CODE_WAITS);
        }
        Ok(())
    }

    /// Whether no other login has this site and username: of two with the same
    /// ones the engine can take one for a copy of the other, and delete it. One
    /// that is not in the access is not told of.
    fn not_taken(&self, v: &Vault, e: &Entry, host: &str, username: &str) -> Done<()> {
        let Some(site) = site_of_login(host) else {
            return Ok(());
        };
        let has =
            |x: &Entry| x.username == username && site_of_login(&x.host).as_ref() == Some(&site);
        let others = v.entries.iter().filter(|x| {
            x.id != e.id
                && !x.deleted
                && x.item.is_none()
                && x.file.is_none()
                && x.passkey.is_none()
        });
        let mut same = others.filter(|x| has(x)).peekable();
        if has(e) || same.peek().is_none() {
            return Ok(());
        }
        let held = self.held();
        let known = same.all(|x| held.allowed(&x.id).is_some());
        refuse(if known { NAME_TAKEN } else { NOT_DONE })
    }

    fn not_rotating(&self, id: &str) -> Done<()> {
        if self.held().holds(id) {
            return refuse(ROTATION_OPEN);
        }
        Ok(())
    }

    async fn list_logins(&self, args: &Json) -> Done<Json> {
        let v = self.granted().await?;
        let known = self.held().names(&v);
        let mut logins = v.logins(self.seconds(), &known);
        logins.retain(|l| self.allows(&l.id));
        listing(logins, args)
    }

    // ---------------------------------------------------- what a login says

    /// A site that moved: the address as the Edit form takes it, its host the
    /// new site and a page with a path the login page.
    async fn set_site(&self, id: &str, url: &str) -> Done<Json> {
        let (mut v, mut e) = self.editable(id).await?;
        let host = sites::typed_host(url)
            .map(|h| sites::without_www(&h).to_owned())
            .filter(|h| h.contains('.') || h == "localhost");
        let Some(host) = host else {
            return refuse("url is not a site: give an address like https://login.example.com/ or example.com.");
        };
        let to = site_of_login(&host);
        let site = to.clone().unwrap_or_else(|| host.clone());
        if host != e.host && (to.is_none() || site_of_login(&e.host) != to) {
            self.none_waits(&v, &e, &host, &e.username, None)?;
            (v, e) = self.confirm_move(v, e, &site).await?;
        }
        self.none_waits(&v, &e, &host, &e.username, None)?;
        if let Err(why) = self.not_taken(&v, &e, &host, &e.username) {
            // Asked about again, and counted as a question with no yes: this
            // tells that the user has a login there.
            if let Some(a) = self.held().allowed_mut(id) {
                if a.confirmed.remove(&site) {
                    a.asked += 1;
                }
            }
            return Err(why);
        }
        let page = login_page::normalize_login_url(url, &host);
        let old = start_page(&e).unwrap_or_else(|| format!("https://{}/", e.host));
        let new = page.clone().unwrap_or_else(|| format!("https://{host}/"));
        if host != e.host || page != e.login_url {
            // An address with no site of its own (one with a port) is left too.
            let left = site_of_login(&e.host);
            if left != to {
                let mut held = self.held();
                held.remember(id);
                // A yes is for as long as the login is there.
                if let (Some(a), Some(left)) = (held.allowed_mut(id), &left) {
                    a.confirmed.remove(left);
                }
                held.changed = true;
            }
            e.alt_hosts = clean_alt_hosts(&host, &e.alt_hosts);
            e.host = host;
            e.login_url = page;
            self.save(&mut e).await?;
            // Where the user allowed it to be: theirs, at the next access too.
            let mut held = self.held();
            if let Some(a) = held.allowed_mut(id) {
                a.at = sites_of(&e).collect();
            }
            let yes = |a: &Allowed| a.confirmed.contains(&site);
            // Nor, back where they had it, has an agent moved it.
            if held.allowed(id).is_some_and(yes)
                || held.moved.get(id).is_some_and(|m| m.site == e.host)
            {
                held.moved.remove(id);
            }
        }
        Ok(object! {
            "login_id": Json::text(id),
            "old": Json::text(old),
            "new": Json::text(new),
        })
    }

    async fn set_username(&self, id: &str, username: &str) -> Done<Json> {
        let (v, mut e) = self.editable(id).await?;
        let username = trim(username);
        if length(username) > 500 || username.contains('\n') {
            return refuse("A username is one line, 500 characters at most.");
        }
        self.may_name(&v, &e, username)?;
        let old = std::mem::replace(&mut e.username, username.to_owned());
        if old != e.username {
            self.save(&mut e).await?;
            self.held().name(id, &old, username);
        }
        Ok(object! {
            "login_id": Json::text(id),
            "old": Json::text(old),
            "new": Json::text(username),
        })
    }

    /// The 2FA a site uses when it is not a code Vulti holds; no method clears it.
    async fn set_second_factor(&self, id: &str, method: &str, detail: &str) -> Done<Json> {
        let (_, mut e) = self.allowed(id).await?;
        if !method.is_empty() && !SECOND_FACTOR_METHODS.contains(&method) {
            let known = SECOND_FACTOR_METHODS.join(", ");
            return refuse(format!("second_factor is one of {known}"));
        }
        e.second_factor = (!method.is_empty()).then(|| SecondFactor {
            method: method.to_owned(),
            detail: trim(detail).to_owned(),
        });
        self.save(&mut e).await?;
        let mut out = object! { "login_id": Json::text(id) };
        put_second_factor(&mut out, e.second_factor.as_ref());
        Ok(out)
    }

    async fn set_label(&self, id: &str, label: &str) -> Done<Json> {
        let (_, mut e) = self.allowed(id).await?;
        let Some(label) = clean_label(label) else {
            let known = LABELS.join(", ");
            return refuse(format!("label is one of {known}, one of the user's own (24 characters at most), or empty to clear it"));
        };
        if e.label != label {
            e.label.clone_from(&label);
            self.save(&mut e).await?;
        }
        Ok(object! { "login_id": Json::text(id), "label": Json::text(label) })
    }

    /// `add`: one line under the login's notes. `replace`: all of them, only
    /// with `was`, the notes the agent read, so none it has not read is lost.
    async fn note(
        &self,
        id: &str,
        add: Option<&str>,
        replace: Option<&str>,
        was: Option<&str>,
    ) -> Done<Json> {
        let (_, mut e) = self.allowed(id).await?;
        let notes = match (add, replace) {
            (Some(add), None) => {
                let words = add.split(is_space).filter(|w| !w.is_empty());
                let line = Zeroizing::new(words.collect::<Vec<_>>().join(" "));
                if line.is_empty() {
                    return refuse("Empty note.");
                }
                if length(&line) > NOTE_LINE_MAX {
                    return refuse(format!(
                        "A note line is {NOTE_LINE_MAX} characters at most."
                    ));
                }
                with_note_line(&e.notes, &line)
            }
            (None, Some(replace)) => {
                if was != Some(&*e.notes) {
                    return refuse("Read the notes with vulti_list_logins first and pass them, unchanged, as was: replace is only for notes you have read.");
                }
                replace.to_owned()
            }
            _ => return refuse("Give add (a line to append) or replace, not both."),
        };
        let notes = Zeroizing::new(notes);
        if *notes != e.notes {
            e.notes.zeroize();
            e.notes = notes.to_string();
            self.save(&mut e).await?;
        }
        Ok(object! { "login_id": Json::text(id), "notes": Json::Text(notes) })
    }

    /// Set aside on every device, not deleted: the user can restore it.
    async fn retire(&self, id: &str) -> Done<Json> {
        let (_, mut e) = self.allowed(id).await?;
        if e.retired_at == 0 {
            self.not_rotating(id)?;
            self.set_retired(&mut e).await?;
        }
        Ok(object! { "login_id": Json::text(id), "retired": Json::Bool(true) })
    }

    async fn set_retired(&self, e: &mut Entry) -> Done<()> {
        e.retired_at = self.seconds().max(e.updated_at + 1);
        self.save(e).await
    }

    /// One this access's agent made by mistake.
    async fn retire_made(&self, id: &str) -> Done<Json> {
        let v = self.granted().await?;
        if !self.held().made.contains(id) {
            return refuse("Only an entry you made in this access (vulti_move_secret, vulti_convert) can be retired this way.");
        }
        let Some(e) = v.entry(id) else {
            return refuse("No such entry.");
        };
        if e.retired_at == 0 {
            self.set_retired(&mut Zeroizing::new(e.clone())).await?;
        }
        Ok(object! { "entry_id": Json::text(id), "retired": Json::Bool(true) })
    }

    // -------------------------------------------------------------- secrets

    /// A new secret key or secure note holding `text`.
    async fn new_secret(&self, kind: &str, title: &str, text: Secret, notes: &str) -> Done<String> {
        let note = kind == SECURE_NOTE;
        let mut item = Item::default();
        item.kind = if note { NOTE } else { SECRET }.to_owned();
        item.title = trim(title).to_owned();
        let mut notes = notes.to_owned();
        if note {
            notes = text.to_string();
        } else {
            item.fields.insert("type".into(), kind.into());
            item.fields.insert("secret".into(), text.to_string());
        }
        let now = self.seconds();
        let e = Zeroizing::new(Entry {
            id: random_hex::<16>(),
            notes,
            created_at: now,
            updated_at: now,
            item: Some(item),
            ..Entry::default()
        });
        let id = e.id.clone();
        self.done(Step::Save(e)).await?;
        Ok(id)
    }

    /// Text of the agent's own, kept. It cannot read or change it afterwards.
    async fn add_secret(&self, kind: &str, title: &str, text: &str) -> Done<Json> {
        self.granted().await?;
        let title = trim(title);
        if title.is_empty() {
            return refuse("It needs a title.");
        }
        if length(title) > 200 {
            return refuse("A title is 200 characters at most.");
        }
        if trim(text).is_empty() {
            return refuse("Empty note.");
        }
        if length(text) > NOTE_MAX {
            return refuse(format!("It is {NOTE_MAX} characters at most."));
        }
        secret_type(kind)?;
        let text = Zeroizing::new(text.to_owned());
        let id = self.new_secret(kind, title, text, "").await?;
        Ok(
            object! { "entry_id": Json::text(id), "title": Json::text(title), "type": Json::text(kind) },
        )
    }

    /// What a login holds in its notes or its username, or a part of it, into
    /// an entry of its own. The agent passes no value: `part` is text it has
    /// already read.
    async fn move_secret(&self, id: &str, asked: &MoveSecret<'_>) -> Done<Json> {
        let MoveSecret {
            kind, from, retire, ..
        } = *asked;
        let code = kind == "Code";
        if !code && secret_type(kind).is_err() {
            return refuse(format!("type is one of: {}, Code.", secret_types()));
        }
        let (v, mut e) = self.allowed(id).await?;
        if e.item.is_some() || e.file.is_some() {
            return refuse("That is not a login.");
        }
        let notes = from == "notes";
        if !notes && from != "username" {
            return refuse("from is notes or username.");
        }
        self.not_rotating(id)?;
        let field = if notes { &e.notes } else { &e.username };
        let field = Zeroizing::new(field.clone());
        let moved = match asked.part.filter(|p| !p.is_empty()) {
            Some(part) if !field.contains(part) => {
                return refuse(format!("part is not in the login's {from}: pass text exactly as vulti_list_logins gave it."));
            }
            part => Zeroizing::new(part.unwrap_or(&field).to_owned()),
        };
        if trim(&moved).is_empty() {
            return refuse(format!("Nothing to move: the {from} is empty."));
        }
        let characters = Json::whole(length(&moved));
        if code {
            self.move_code(&mut e, &moved, asked).await?;
            return Ok(object! {
                "login_id": Json::text(id),
                "type": Json::text(kind),
                "moved_characters": characters,
                "notes_left": Json::Bool(!e.notes.is_empty()),
            });
        }
        // A password saved as the username: it leaves it, empty until the user
        // puts the real one in.
        let username = trim(&field.replace(&**moved, "")).to_owned();
        if !notes && !retire {
            self.may_name(&v, &e, &username)?;
        }
        // The username is not in the title when it was the secret.
        let named = [&*e.host, if notes { &e.username } else { "" }];
        let title = title(asked.title, joined(&named, " · "), "Moved from a login");
        let made = self.new_secret(kind, &title, moved.clone(), "").await?;
        self.held().made.insert(made.clone());
        let mut changed = false;
        let mut renamed = None;
        if notes {
            let left = without(&field, &moved);
            changed = left != e.notes;
            e.notes.zeroize();
            e.notes = left;
        } else if !retire {
            changed = username != e.username;
            // The user's own is not remembered: a secret was in it.
            let users = self.held().users_name(&e).cloned();
            renamed = changed.then(|| users.unwrap_or_default());
            e.username.zeroize();
            e.username = username;
        }
        let left = if retire && e.retired_at == 0 {
            self.set_retired(&mut e).await
        } else if changed {
            self.save(&mut e).await
        } else {
            Ok(())
        };
        left.map_err(|_| half_done(&made))?;
        if let Some(users) = renamed {
            self.held().set_name(&e.id, users, &e.username);
        }
        Ok(object! {
            "entry_id": Json::text(made),
            "title": Json::text(title),
            "type": Json::text(kind),
            "moved_characters": characters,
            "notes_left": Json::Bool(!e.notes.is_empty()),
            "retired": Json::Bool(e.retired_at != 0),
            "username_cleared": Json::Bool(!notes && !retire && e.username.is_empty()),
        })
    }

    /// A 2FA setup key in the notes becomes the login's own code, which Vulti
    /// then fills.
    async fn move_code(&self, e: &mut Entry, moved: &str, asked: &MoveSecret<'_>) -> Done<()> {
        if asked.from != "notes" {
            return refuse("A code is moved from the notes.");
        }
        if asked.retire {
            return refuse("A code stays with its login: retire is not taken with Code.");
        }
        if e.totp.is_some() {
            return refuse("The login has a code already: nothing was moved.");
        }
        let Some(code) = setup_key(moved, &e.host, &e.username) else {
            return refuse("That is not a 2FA setup key (base32, 16 characters or more, or an otpauth:// address): nothing was moved.");
        };
        e.totp = Some(code);
        let left = without(&e.notes, moved);
        e.notes.zeroize();
        e.notes = left;
        self.save(e).await
    }

    /// A login that is not a web account (a wallet's or a network's password)
    /// as a secret key or secure note: its password, username, site and notes
    /// go with it, and the login is retired.
    async fn convert(&self, id: &str, kind: &str, title_asked: Option<&str>) -> Done<Json> {
        secret_type(kind)?;
        let (_, mut e) = self.editable(id).await?;
        if e.password.is_empty() {
            return refuse("The login has no password to convert.");
        }
        let fallback = if e.label.is_empty() {
            joined(&[&e.host, &e.username], " · ")
        } else {
            e.label.clone()
        };
        let title = title(title_asked, fallback, "Converted login");
        let line = |name: &str, value: &str| {
            let there = !value.is_empty();
            Zeroizing::new(if there {
                format!("{name}: {value}")
            } else {
                String::new()
            })
        };
        let about = [line("Username", &e.username), line("Site", &e.host)];
        let about = Zeroizing::new(joined(&[&about[0], &about[1]], "\n"));
        let rest = Zeroizing::new(joined(&[&about, &e.notes], "\n\n"));
        let secret = if kind == SECURE_NOTE {
            Zeroizing::new(joined(&[&line("Password", &e.password), &rest], "\n\n"))
        } else {
            Zeroizing::new(e.password.clone())
        };
        let made = self.new_secret(kind, &title, secret, &rest).await?;
        self.held().made.insert(made.clone());
        let retired = self.set_retired(&mut e).await;
        retired.map_err(|_| half_done(&made))?;
        Ok(object! {
            "entry_id": Json::text(made),
            "title": Json::text(title),
            "type": Json::text(kind),
            "login_id": Json::text(id),
            "retired": Json::Bool(true),
        })
    }

    // ------------------------------------------------------------- rotation

    /// `index`: which password the site still has, 0 the login's, 1 the one
    /// before it (a new one was kept in Vulti but never reached the site), up
    /// to 4. The fills use that one as the current password.
    async fn start(&self, id: &str, kind: PasswordKind, index: i64) -> Done<Json> {
        let index = password_index(index)?;
        let (mut v, e) = self.allowed(id).await?;
        let access = self.held().grant.as_ref().map(|g| g.number);
        if e.host.is_empty() || e.password.is_empty() {
            return refuse(NO_LOGIN);
        }
        let current = nth_password(&e, index)?;
        self.may_change(&e, None)?;
        let earlier: Vec<String> = {
            let mut held = self.held();
            held.end_checks(id);
            let earlier = held.rotations.iter().filter(|r| r.holds(id));
            earlier.map(|r| r.id.clone()).collect()
        };
        for r in earlier {
            // The site may have the new password already.
            let filled = |r: &Rotation| r.state == State::Filled || r.site_may_have_it();
            {
                let mut held = self.held();
                let earlier = held.rotation(&r)?;
                if filled(earlier) {
                    return refuse(format!(
                        "Rotation {r} for this login has filled a form: commit or abort it first."
                    ));
                }
                earlier.end(State::Aborted);
            }
            self.settle(&mut v, &r, false).await?;
        }
        let Answer::Password(new) = self.app(Step::NewPassword(kind)).await else {
            return Err(Stop::Failed);
        };
        // A locked Add for the same site and username: kept, it changes only
        // the password. Marked on every device: the site has not taken it yet.
        let now = self.seconds();
        let proposal = Zeroizing::new(Entry {
            id: random_hex::<16>(),
            host: e.host.clone(),
            username: e.username.clone(),
            password: new.to_string(),
            quick: e.quick,
            created_at: now,
            updated_at: now,
            agent_change: true,
            ..Entry::default()
        });
        let mut after = match self.app(Step::Propose(proposal)).await {
            Answer::Vault(v) => v,
            Answer::Locked => return refuse(LOCKED),
            _ => return Err(Stop::Failed),
        };
        let mut saves = after.pending.iter();
        let mine = saves.find(|p| p.password == new && p.matches.iter().any(|m| m == id));
        let Some(record) = mine.map(|p| p.record.clone()) else {
            return refuse("Vulti could not hold the new password; nothing was changed.");
        };
        // Meanwhile the access may have ended, or another call begun one.
        let still = {
            let held = self.held();
            let same = held.grant.as_ref().map(|g| g.number) == access;
            let same = same && self.still_unlocked(&held).is_ok();
            same && after.session == v.session && held.allowed(id).is_some() && !held.holds(id)
        };
        if !still {
            self.throw_away(&mut after, vec![record]).await;
            return refuse(
                "The access or the login changed meanwhile; nothing was started. Ask again.",
            );
        }
        let r = Rotation {
            id: random_hex::<8>(),
            login: id.to_owned(),
            host: e.host.clone(),
            username: e.username.clone(),
            current,
            new,
            record,
            state: State::Started,
            change: true,
            armed_until: None,
            report: None,
            asked_from: Vec::new(),
            needs: Vec::new(),
            started_at: self.now(),
            change_filled: false,
            unreported: 0,
            kept_for_review: false,
            check: false,
        };
        let out = r.json();
        let mut held = self.held();
        held.made_for.insert(r.record.clone(), r.login.clone());
        held.rotations.push(r);
        held.changed = true;
        Ok(out)
    }

    /// The login and the password a sign-in check fills.
    async fn password_for(
        &self,
        id: &str,
        index: usize,
        pending: bool,
    ) -> Done<(Zeroizing<Entry>, Secret)> {
        let (v, e) = self.allowed(id).await?;
        if e.host.is_empty() || e.item.is_some() || e.file.is_some() {
            return refuse(NO_LOGIN);
        }
        if self.held().holds(id) {
            return refuse("A rotation of this login is open: use its own vulti_arm_fill.");
        }
        if pending {
            let saves = v.pending.iter().filter(|p| {
                self.login_of(&v, p).as_deref() == Some(id) && !p.retire && !p.password.is_empty()
            });
            // The newest; the first of two as new.
            let newest = saves.reduce(|a, b| if b.saved_at > a.saved_at { b } else { a });
            let Some(p) = newest else {
                return refuse("This login has no pending new password.");
            };
            let password = p.password.clone();
            return Ok((e, password));
        }
        let password = nth_password(&e, index)?;
        Ok((e, password))
    }

    /// One sign-in fill in the next two minutes with a password Vulti holds:
    /// the login's, an earlier one, or its newest pending save's. It tells
    /// which one the site takes.
    async fn check_signin(&self, id: &str, index: i64, pending: bool) -> Done<Json> {
        let index = password_index(index)?;
        let (mut e, mut password) = self.password_for(id, index, pending).await?;
        if self.confirm(id, &e.host, self.new_sites_asked(&e)).await? {
            (e, password) = self.password_for(id, index, pending).await?;
        }
        let now = self.now();
        let r = Rotation {
            id: random_hex::<8>(),
            login: id.to_owned(),
            host: e.host.clone(),
            username: e.username.clone(),
            current: password,
            new: Secret::default(),
            record: String::new(),
            state: State::Armed,
            change: false,
            armed_until: Some(now + ARM_MS),
            report: None,
            asked_from: Vec::new(),
            needs: Vec::new(),
            started_at: now,
            change_filled: false,
            unreported: 0,
            kept_for_review: false,
            check: true,
        };
        let out = r.json();
        let mut held = self.held();
        self.still_unlocked(&held)?;
        held.end_checks(id);
        held.rotations.push(r);
        Ok(out)
    }

    /// The next form on the login's site is filled, once, within two minutes.
    async fn arm(&self, id: &str, form: &str) -> Done<Json> {
        let change = form == "change";
        let ready = |r: &Rotation| {
            still_open(r)?;
            if r.check {
                return refuse("That is a sign-in check: call vulti_check_signin again.");
            }
            if !change && form != "login" {
                return refuse("form is \"login\" or \"change\".");
            }
            Ok(())
        };
        let v = self.granted().await?;
        let (login, host) = {
            let mut held = self.held();
            let r = held.rotation(id)?;
            ready(r)?;
            (r.login.clone(), r.host.clone())
        };
        let asked = v
            .entry(&login)
            .map_or(Vec::new(), |e| self.new_sites_asked(e));
        drop(v);
        self.confirm(&login, &host, asked).await?;
        let now = self.now();
        let mut held = self.held();
        let r = held.rotation(id)?;
        ready(r)?;
        r.change = change;
        r.state = State::Armed;
        r.armed_until = Some(now + ARM_MS);
        r.report = None;
        r.asked_from.clear();
        r.needs.clear();
        Ok(r.json())
    }

    /// A page on `host` has a password form: the rotation armed for its site,
    /// if any. The login's alternate sites count as its own: the user's list,
    /// read now, which no tool can add to. One the login did not have when the
    /// user gave the access is theirs to allow first ([`confirm`](Run::confirm)).
    async fn fill(&self, host: &str) -> Option<Fill> {
        let v = self.granted().await.ok()?;
        let site = normalize_host(host).ok()?;
        let now = self.now();
        let mut held = self.held();
        let held = &mut *held;
        let on_site = |r: &Rotation| {
            let alternate = |e: &Entry| {
                e.alt_hosts
                    .iter()
                    .any(|a| normalize_host(a).ok().as_ref() == Some(&site))
            };
            site_of_login(&r.host).as_ref() == Some(&site)
                || v.entry(&r.login).is_some_and(alternate)
        };
        let logins = held.grant.as_ref().map(|g| &g.logins)?;
        let may = |r: &Rotation| logins.get(&r.login).is_some_and(|a| a.may_fill_on(&site));
        let mut armed = held.rotations.iter_mut().filter(|r| r.armed(now));
        let Some(r) = armed.find(|r| on_site(r) && may(r)) else {
            // The status tells: the sign-in may be on a site that is not on
            // the login's list.
            for r in held.rotations.iter_mut().filter(|r| r.armed(now)) {
                if r.asked_from.len() < 3 && !r.asked_from.iter().any(|h| h == host) {
                    r.asked_from.push(host.to_owned());
                }
                let refused = logins
                    .get(&r.login)
                    .is_some_and(|a| a.refused.contains(&site));
                if on_site(r) && !refused && r.needs.len() < 3 && !r.needs.contains(&site) {
                    r.needs.push(site.clone());
                }
            }
            return None;
        };
        // The arm lasts until the extension says that a password went in: a
        // step with no password box yet does not spend it.
        r.state = State::Filled;
        // The page may have the new password from here on.
        if !r.check {
            r.unreported += 1;
        }
        let code = |t: &Totp| {
            t.code_at(now / 1000)
                .ok()
                .map(|(code, _)| Zeroizing::new(code))
        };
        let totp = v.entry(&r.login).and_then(|e| e.totp.as_ref());
        Some(Fill {
            rotation: r.id.clone(),
            change: r.change,
            username: r.username.clone(),
            current: r.current.clone(),
            new: r.new.clone(),
            code: totp.filter(|_| !r.change).and_then(code),
        })
    }

    async fn status(&self, id: &str) -> Done<Json> {
        self.granted().await?;
        let now = self.now();
        let mut held = self.held();
        let r = held.rotation(id)?;
        if r.state == State::Armed && !r.armed(now) {
            r.end(State::Started);
        }
        Ok(r.json())
    }

    async fn commit(&self, id: &str) -> Done<Json> {
        let mut v = self.granted().await?;
        {
            let mut held = self.held();
            let r = held.rotation(id)?;
            still_open(r)?;
            if r.check {
                return refuse("A sign-in check has nothing to commit.");
            }
            // Only once a form had it, unless the user has kept it already.
            if !r.change_filled && !v.has_password(&r.login, &r.new) {
                if r.unreported > 0 {
                    return refuse("Vulti has no word from the browser that a form took this new password. If the site confirmed the change, abort this rotation: the new password then stays in Review, and is kept with vulti_settle_pending or by the user. If not, arm a \"change\" fill and reload the change form.");
                }
                return refuse("The site's change form was never filled with this new password, so the site still has the old one. Arm a \"change\" fill and fill the change form first, or abort.");
            }
        }
        let new = self.held().rotation(id)?.new.clone();
        if let Some(e) = self.unsettled(&v, id) {
            self.may_change(e, Some(&new))?;
        }
        self.settle(&mut v, id, true).await?;
        Ok(self.held().rotation(id)?.json())
    }

    /// The login of rotation `id`, while its new password waits.
    fn unsettled<'a>(&self, v: &'a Vault, id: &str) -> Option<&'a Entry> {
        let mut held = self.held();
        let r = held.rotation(id).ok()?;
        v.pending(&r.record).and_then(|_| v.entry(&r.login))
    }

    async fn abort(&self, id: &str) -> Done<Json> {
        let mut v = self.granted().await?;
        {
            let mut held = self.held();
            let r = held.rotation(id)?;
            still_open(r)?;
            // The site may have it: not dropped.
            r.kept_for_review = !r.check && r.site_may_have_it() && v.pending(&r.record).is_some();
            // Ended before its save is thrown away: a page that asks
            // meanwhile gets nothing.
            r.end(State::Aborted);
            if r.check || r.kept_for_review {
                r.forget();
                return Ok(r.json());
            }
        }
        self.settle(&mut v, id, false).await?;
        Ok(self.held().rotation(id)?.json())
    }

    /// Settles a rotation's pending save. One settled already, by the user or
    /// on another device: a commit holds if the login has the new password,
    /// an abort if it does not. One to abort is ended already, and is as it
    /// was started when its save could not be thrown away.
    async fn settle(&self, v: &mut Vault, id: &str, commit: bool) -> Done<()> {
        let (record, login, new) = {
            let mut held = self.held();
            let r = held.rotation(id)?;
            (r.record.clone(), r.login.clone(), r.new.clone())
        };
        let end = |state| {
            if let Ok(r) = self.held().rotation(id) {
                r.end(state);
            }
        };
        if v.pending(&record).is_some() {
            v.pending.retain(|p| p.record != record);
            let step = Step::Resolve {
                record: record.clone(),
                keep_for: commit.then(|| login.clone()),
            };
            let password_of = commit.then_some((&*login, &new));
            if let Err(why) = self.change(step, commit, password_of).await {
                if !commit {
                    end(State::Started);
                }
                return Err(why);
            }
            self.held().made_for.remove(&record);
        } else if v.has_password(&login, &new) != commit {
            if commit {
                return refuse(
                    "The new password was already settled in Vulti, and not kept. Nothing changed.",
                );
            }
            // The user kept it in Review: ended, and said plainly.
            end(State::Aborted);
            if let Ok(r) = self.held().rotation(id) {
                r.forget();
            }
            return refuse("Not aborted cleanly: the user kept this new password in Vulti before you finished, so Vulti now holds it while the site may still have the old one. Tell the user which login, so they can sign in with the old password and set this one, or put the old one back in Vulti.");
        }
        end(if commit {
            State::Committed
        } else {
            State::Aborted
        });
        if let Ok(r) = self.held().rotation(id) {
            r.forget();
        }
        Ok(())
    }

    // --------------------------------------------------------- pending saves

    /// The login a pending save is for, if the user allowed it: an agent can
    /// make a login look like another one.
    fn login_of(&self, v: &Vault, p: &Pending) -> Option<String> {
        let held = self.held();
        // A rotation's is its login's, whatever either looks like now.
        if let Some(login) = held.made_for.get(&p.record) {
            return held.allowed(login).map(|_| login.clone());
        }
        // One that is for another login too is not the agent's to settle.
        let mut its = p.matches.iter().filter(|m| held.allowed(m).is_some());
        let login = its.next()?;
        if its.count() + 1 != p.matches.len() {
            return None;
        }
        // Nor is one made for the name or the site the login has only since
        // the user gave the access: a browser's, or an agent's that the app
        // no longer knows the login of (it was started again since, or
        // another device's agent made it).
        let (a, e) = (held.allowed(login)?, v.entry(login)?);
        let as_it_was =
            e.username == a.username && site_of_login(&e.host) == site_of_login(&a.site);
        let site = site_of_login(&p.host);
        let as_known = p.username == a.username && site.is_some_and(|site| a.known.contains(&site));
        (as_it_was || as_known).then(|| login.clone())
    }

    /// The pending saves for the logins the user allowed (no passwords).
    async fn list_pending(&self) -> Done<Json> {
        let v = self.granted().await?;
        let mut list = Vec::new();
        for p in &v.pending {
            let Some(login) = self.login_of(&v, p) else {
                continue;
            };
            let held = self.held();
            let rotation = held.rotations.iter().find(|r| r.record == p.record);
            let source = match rotation {
                Some(r) => format!("rotation {} ({})", r.id, r.state.word()),
                None if p.agent_change => "an agent's rotation (ended)".into(),
                None if p.retire => "a retire".into(),
                None if p.edit => "an edit".into(),
                None => "a sign-in or sign-up in the browser".into(),
            };
            let kind = match (p.retire, p.edit) {
                (true, _) => "retire",
                (_, true) => "edit",
                _ => "password",
            };
            list.push(object! {
                "pending_id": Json::text(&*p.record),
                "login_id": Json::text(login),
                "site": Json::text(&*p.host),
                "username": Json::text(&*p.username),
                "agent_change": Json::Bool(p.agent_change),
                "source": Json::text(source),
                "saved_at": Json::Whole(p.saved_at as i64),
                "kind": Json::text(kind),
            });
        }
        let count = Json::whole(list.len());
        Ok(object! { "pending": Json::List(list), "count": count })
    }

    /// Keeps or discards a pending save, as the user's Review buttons do. An
    /// agent's new password is kept only when the site showed that it took
    /// it; an open rotation's is settled by commit or abort.
    async fn settle_pending(&self, record: &str, keep: bool, site_took_it: bool) -> Done<Json> {
        let v = self.granted().await?;
        let Some(p) = v.pending(record) else {
            return refuse("No such pending save.");
        };
        let Some(login) = self.login_of(&v, p) else {
            return refuse("That pending save is not for a login the user allowed.");
        };
        {
            let held = self.held();
            let mut open = held.rotations.iter().filter(|r| r.open());
            if let Some(r) = open.find(|r| r.record == record) {
                return refuse(format!(
                    "That is rotation {}'s new password: commit or abort the rotation.",
                    r.id
                ));
            }
        }
        // Discarded, it would be nowhere: an agent does not do that to one a page
        // had. The browser's were typed into one, and an edit's goes from the
        // extension into the page's form; an agent's was in none only if its
        // rotation is known still and says so. Nor to an edit that leaves the
        // password as it is: a 2FA setup key saved while locked is one.
        if !keep && p.edit && p.keeps_password && !p.retire {
            return refuse("The user made this edit, and what it holds may be nowhere else, such as a 2FA setup key a site has by now: only the user may discard it, in Vulti's Review, where it stays. Tell the user which login.");
        }
        if !keep && !p.retire {
            let held = self.held();
            let rotation = held.rotations.iter().find(|r| r.record == record);
            if rotation.is_none_or(Rotation::site_may_have_it) {
                return refuse("A page may have had this password, and the site may have taken it: only the user may discard it, in Vulti's Review, where it stays. Tell the user which login.");
            }
        }
        if keep && p.agent_change && !site_took_it {
            return refuse("An agent's new password: keep it only once the site showed it took it (site_took_it: true); otherwise discard it.");
        }
        let e = v.entry(&login).filter(|_| keep && !p.retire);
        // A code has no history: the one written over would be nowhere.
        if p.totp && e.is_some_and(|e| e.totp.is_some() || v.other_code(p, &login)) {
            return refuse("This edit holds a 2FA setup key, and the login has one already or another waits. Only one of them works on the site, and Vulti does not know which: only the user may choose, in Vulti's Review, where it stays. Tell the user which login.");
        }
        if let Some(e) = e.filter(|_| p.edit) {
            self.none_waits(&v, e, &p.host, &p.username, Some(record))?;
            self.not_taken(&v, e, &p.host, &p.username)?;
        }
        let changes = e.filter(|e| !p.keeps_password && e.password != *p.password);
        if let Some(e) = changes {
            self.may_change(e, Some(&p.password))?;
        }
        if keep && p.edit {
            // It may name another site.
            self.held().remember(&login);
        }
        let step = Step::Resolve {
            record: record.to_owned(),
            keep_for: keep.then(|| login.clone()),
        };
        let password_of = changes.map(|e| (&*e.id, &p.password));
        self.change(step, password_of.is_some(), password_of)
            .await?;
        self.held().made_for.remove(record);
        Ok(object! {
            "pending_id": Json::text(record),
            "login_id": Json::text(login),
            "settled": Json::text(if keep { "kept" } else { "discarded" }),
        })
    }
}

/// What `vulti_move_secret` is asked.
struct MoveSecret<'a> {
    kind: &'a str,
    from: &'a str,
    part: Option<&'a str>,
    title: Option<&'a str>,
    retire: bool,
}

impl Vault {
    /// Whether another save that waits for `login` than `p` sets its code.
    fn other_code(&self, p: &Pending, login: &str) -> bool {
        let mut others = self.pending.iter().filter(|q| q.record != p.record);
        others.any(|q| q.totp && q.matches.iter().any(|m| m == login))
    }

    fn has_password(&self, login: &str, password: &Secret) -> bool {
        self.entry(login).is_some_and(|e| e.password == **password)
    }
}

// ------------------------------------------------------------------- helpers

/// The new entry is there and the login is as it was: called again as if
/// nothing had been done, the tool would make a second one.
fn half_done(made: &str) -> Stop {
    Stop::say(format!("Half done: the new entry was saved (entry_id {made}), but then the login could not be changed (it was changed meanwhile, or Vulti locked) and still holds the same. Retire the new entry with vulti_retire (entry_id), then call this again."))
}

fn not_allowed_on(a: &Allowed, site: &str) -> String {
    format!("The user did not allow this login to be filled on {site}: {}. They are not asked again in this access. Tell them, and leave it.", a.why(site))
}

fn asked_enough(a: &Allowed, site: &str) -> String {
    format!("The user was asked {MOST_ASKED} times whether this login may be filled on a new site, and has not allowed it: {}. They are not asked about it again in this access, for {site} or another. Tell them, and leave it.", a.why(site))
}

fn changed_enough() -> String {
    format!("This login's password was changed {MOST_CHANGES} times in this access already, the most there can be: each change moves the earlier ones on in its history, which is not endless. A new password that waits stays in Review, where the user can settle it. Tell them which login. If it needs another change, ask for access again.")
}

fn still_open(r: &Rotation) -> Done<()> {
    if r.open() {
        return Ok(());
    }
    refuse(format!("That rotation is {}.", r.state.word()))
}

fn password_index(index: i64) -> Done<usize> {
    match index {
        0..=4 => Ok(index as usize),
        _ => refuse("password_index is 0 to 4."),
    }
}

fn nth_password(e: &Entry, index: usize) -> Done<Secret> {
    let earlier = e.password_history.iter().map(|p| &p.password);
    let mut all = std::iter::once(&e.password).chain(earlier);
    match all.nth(index).filter(|p| !p.is_empty()) {
        Some(p) => Ok(Zeroizing::new(p.clone())),
        None => refuse(NO_INDEX),
    }
}

fn secret_types() -> String {
    format!("{}, {SECURE_NOTE}", SECRET_TYPES.join(", "))
}

fn secret_type(kind: &str) -> Done<()> {
    if kind == SECURE_NOTE || SECRET_TYPES.contains(&kind) {
        return Ok(());
    }
    refuse(format!("type is one of: {}.", secret_types()))
}

/// The title asked for, at most 200 characters, else `fallback`, else `last`.
fn title(asked: Option<&str>, fallback: String, last: &str) -> String {
    let asked = cut(trim(asked.unwrap_or("")), 200);
    if !asked.is_empty() {
        asked.to_owned()
    } else if !fallback.is_empty() {
        fallback
    } else {
        last.to_owned()
    }
}

fn joined(parts: &[&str], with: &str) -> String {
    let there: Vec<&str> = parts.iter().copied().filter(|p| !p.is_empty()).collect();
    there.join(with)
}

/// `notes` without `moved`, and without the blank lines it leaves.
fn without(notes: &str, moved: &str) -> String {
    let mut left = Zeroizing::new(notes.replace(moved, ""));
    while left.contains("\n\n\n") {
        left = Zeroizing::new(left.replace("\n\n\n", "\n\n"));
    }
    trim(&left).to_owned()
}

/// An `otpauth://` address, or a base32 key of 16 characters or more. `None`
/// for anything else, so a password or a word never becomes a code.
fn setup_key(text: &str, issuer: &str, account: &str) -> Option<Totp> {
    let t = trim(text);
    let scheme = "otpauth://";
    if t.get(..scheme.len())
        .is_some_and(|s| s.eq_ignore_ascii_case(scheme))
    {
        return crate::totp::parse_otpauth(t).ok();
    }
    let key = t.chars().filter(|c| !matches!(c, ' ' | '-'));
    let key = Zeroizing::new(key.collect::<String>().to_ascii_uppercase());
    let key = key.trim_end_matches('=');
    let base32 = |b: u8| b.is_ascii_uppercase() || (b'2'..=b'7').contains(&b);
    if key.len() < 16 || !key.bytes().all(base32) {
        return None;
    }
    Totp::from_secret(key, issuer, account).ok()
}

/// Length as the apps count it.
fn length(s: &str) -> usize {
    s.encode_utf16().count()
}

/// The first `max` of [`length`], no character cut in two.
fn cut(s: &str, max: usize) -> &str {
    let mut room = max;
    let end = s.char_indices().find(|(_, c)| {
        let fits = c.len_utf16() <= room;
        room = room.saturating_sub(c.len_utf16());
        !fits
    });
    end.map_or(s, |(at, _)| &s[..at])
}

fn random_hex<const N: usize>() -> String {
    let mut bytes = [0; N];
    OsRng.fill_bytes(&mut bytes);
    hex::encode(bytes)
}

/// `2026-12-25T09:30:00Z`.
fn utc(seconds: u64) -> String {
    // Days since 1 March of year 0 (H. Hinnant's days-to-civil).
    let days = seconds / 86_400 + 719_468;
    let (era, day) = (days / 146_097, days % 146_097);
    let year = (day - day / 1_460 + day / 36_524 - day / 146_096) / 365;
    let day = day - (365 * year + year / 4 - year / 100);
    let month = (5 * day + 2) / 153;
    let day = day - (153 * month + 2) / 5 + 1;
    let month = if month < 10 { month + 3 } else { month - 9 };
    let year = era * 400 + year + u64::from(month <= 2);
    let s = seconds % 86_400;
    let (h, m, s) = (s / 3600, s / 60 % 60, s % 60);
    format!("{year:04}-{month:02}-{day:02}T{h:02}:{m:02}:{s:02}Z")
}

/// Counts of all `logins`, then one page of those `args` picks (site, label,
/// problem, offset, limit), worst first: a vault can hold hundreds, too many
/// for an agent at once.
fn listing(logins: Vec<Login>, args: &Json) -> Done<Json> {
    const PAGE: i64 = 50;
    const MAX_PAGE: i64 = 200;
    let count = |f: fn(&Login) -> bool| Json::whole(logins.iter().filter(|l| f(l)).count());
    let counts = object! {
        "allowed": Json::whole(logins.len()),
        "weak": count(|l| l.weak),
        "reused": count(|l| l.reused),
        "old": count(|l| l.old),
        "fine": count(|l| l.problems() == 0),
    };
    let mut picked = logins;
    let site = sites::lower(trim(text(args, "site")?.unwrap_or("")));
    picked.retain(|l| sites::lower(&l.site).contains(&site));
    match text(args, "label")?.unwrap_or("") {
        "" => {}
        "none" => picked.retain(|l| l.label.is_empty()),
        label => {
            let Some(label) = clean_label(label).filter(|l| !l.is_empty()) else {
                return refuse("label is none or a label of 24 characters at most");
            };
            let label = sites::lower(&label);
            picked.retain(|l| sites::lower(&l.label) == label);
        }
    }
    match text(args, "problem")?.unwrap_or("") {
        "" => {}
        "any" => picked.retain(|l| l.problems() > 0),
        "weak" => picked.retain(|l| l.weak),
        "reused" => picked.retain(|l| l.reused),
        "old" => picked.retain(|l| l.old),
        _ => return refuse("problem is any, weak, reused or old"),
    }
    picked.sort_by(Login::worst_first);
    let offset = number(args, "offset")?.unwrap_or(0);
    let offset = offset.clamp(0, i64::from(i32::MAX)) as usize;
    let limit = number(args, "limit")?.unwrap_or(PAGE);
    let limit = limit.clamp(1, MAX_PAGE) as usize;
    let shown: Vec<Json> = picked
        .iter()
        .skip(offset)
        .take(limit)
        .map(Login::json)
        .collect();
    let next = offset + shown.len();
    let mut out = object! {
        "counts": counts,
        "matching": Json::whole(picked.len()),
        "logins": Json::List(shown),
    };
    if next < picked.len() {
        out.put("next_offset", Json::whole(next));
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn vault() -> Answer {
        let e = Entry {
            id: "shop".into(),
            host: "shop.example".into(),
            username: "me".into(),
            password: "password1".into(),
            ..Entry::default()
        };
        Answer::Vault(Vault::new(1, vec![1], vec![e], Vec::new()))
    }

    fn tool(tools: &AgentTools, name: &str, now: u64) {
        let m = format!(
            r#"{{"id":1,"method":"tools/call","params":{{"name":"{name}","arguments":{{"reason":"x","login_id":"shop"}}}}}}"#
        );
        let mut call = tools.frame(m.as_bytes());
        let mut answer = Answer::Done;
        loop {
            answer = match call.next(answer, now) {
                Step::Read => vault(),
                Step::Ask(_) => Answer::Choice(Some(Choice {
                    ids: vec!["shop".into()],
                    minutes: MAX_MINUTES,
                })),
                Step::Reply(r) => {
                    let said = String::from_utf8_lossy(&r).into_owned();
                    return assert!(said.contains(r#""isError":false"#), "{said}");
                }
                _ => panic!("no other step"),
            };
        }
    }

    /// An access lasts a week: a check that is over holds no password, and
    /// there are not more of them for each one made.
    #[test]
    fn a_sign_in_check_that_is_over_holds_nothing() {
        let (tools, now) = (AgentTools::new("1"), 1_700_000_000_000);
        tool(&tools, "vulti_request_access", now);
        let held = |tools: &AgentTools| {
            let held = tools.held();
            let passwords = held.rotations.iter().filter(|r| !r.current.is_empty());
            (held.rotations.len(), passwords.count())
        };
        for _ in 0..20 {
            tool(&tools, "vulti_check_signin", now);
        }
        assert_eq!(held(&tools), (2, 1), "the one armed and the one before");
        tool(&tools, "vulti_list_logins", now + ARM_MS);
        assert_eq!(held(&tools), (2, 0), "its time ran out");
        tool(&tools, "vulti_check_signin", now + ARM_MS);
        let id = tools.held().rotations[1].id.clone();
        let mut page = tools.fill("shop.example".into());
        page.next(Answer::Done, now + ARM_MS);
        assert!(matches!(
            page.next(vault(), now + ARM_MS),
            Step::Fill(Some(_))
        ));
        let report = Report {
            current: true,
            ..Report::default()
        };
        tools.filled(&id, report, now + ARM_MS);
        assert_eq!(held(&tools), (2, 0), "a password went in");
    }

    /// A lock wipes the passwords of an open rotation at once.
    #[test]
    fn a_lock_wipes_the_rotations_passwords() {
        let (tools, now) = (AgentTools::new("1"), 1_700_000_000_000);
        tool(&tools, "vulti_request_access", now);
        tool(&tools, "vulti_check_signin", now);
        let open = |tools: &AgentTools| {
            let held = tools.held();
            let r = held.rotations.iter().find(|r| r.open()).expect("open");
            (r.current.is_empty(), r.new.is_empty())
        };
        tools.held().rotations[0].new = Zeroizing::new("new".into());
        assert_eq!(open(&tools), (false, false));
        tools.locked();
        assert_eq!(open(&tools), (true, true));
    }

    /// So does it what is kept of the logins' histories, and the end of the
    /// access too: a number is left.
    #[test]
    fn a_lock_and_the_end_wipe_the_passwords_of_the_history() {
        for end in [false, true] {
            let (tools, now) = (AgentTools::new("1"), 1_700_000_000_000);
            tool(&tools, "vulti_request_access", now);
            let changed = |last: &str| Changed {
                count: 2,
                last: Some(Zeroizing::new(last.into())),
                dates: None,
            };
            tools
                .held()
                .changed_by
                .insert("shop".into(), changed("new"));
            assert!(tools.held().past.contains_key("shop"));
            if end {
                let (mut call, mut answer) = (tools.end(), Answer::Done);
                while let Step::Read = call.next(answer, now) {
                    answer = vault();
                }
            } else {
                tools.locked();
            }
            let held = tools.held();
            assert!(held.past.is_empty());
            let c = &held.changed_by["shop"];
            assert_eq!((c.count, c.last.is_none()), (2, true));
        }
    }

    fn with_history() -> Answer {
        let Answer::Vault(mut v) = vault() else {
            unreachable!()
        };
        v.entries[0].password_history = vec![crate::vault::PastPassword {
            password: "earlier".into(),
            replaced_at: 1,
        }];
        Answer::Vault(v)
    }

    fn holds(tools: &AgentTools) -> bool {
        let held = tools.held();
        let full = |r: &Rotation| !r.new.is_empty() || !r.current.is_empty();
        !held.past.is_empty()
            || held.changed_by.values().any(|c| c.last.is_some())
            || held.rotations.iter().any(full)
    }

    /// The vault is read for a tool, it locks, and the tool goes on with what
    /// was read: none of it is remembered after the wipe.
    #[test]
    fn a_lock_under_a_call_leaves_no_password() {
        let now = 1_700_000_000_000;
        let asked = |tools: &AgentTools, name: &str| {
            let m = format!(
                r#"{{"id":1,"method":"tools/call","params":{{"name":"{name}","arguments":{{"reason":"x","login_id":"shop"}}}}}}"#
            );
            tools.frame(m.as_bytes())
        };
        let refused = |step: Step| {
            let Step::Reply(r) = step else {
                panic!("a reply");
            };
            assert!(String::from_utf8_lossy(&r).contains("Vulti is locked"));
        };
        let tools = AgentTools::new("1");
        let mut call = asked(&tools, "vulti_request_access");
        call.next(Answer::Done, now);
        call.next(with_history(), now);
        let ids = vec!["shop".into()];
        call.next(Answer::Choice(Some(Choice { ids, minutes: 30 })), now);
        tools.locked();
        refused(call.next(with_history(), now));
        assert!(!holds(&tools) && tools.access().is_none());

        for name in ["vulti_check_signin", "vulti_start_rotation"] {
            let tools = AgentTools::new("1");
            tool(&tools, "vulti_request_access", now);
            // An agent changed it before: the one it gave is remembered.
            let one = Changed {
                count: 1,
                last: None,
                dates: None,
            };
            tools.held().changed_by.insert("shop".into(), one);
            let mut call = asked(&tools, name);
            call.next(Answer::Done, now);
            tools.locked();
            refused(call.next(with_history(), now));
            assert!(!holds(&tools), "{name}");
        }

        // A start: the lock comes once the new password waits.
        let tools = AgentTools::new("1");
        tool(&tools, "vulti_request_access", now);
        let mut call = asked(&tools, "vulti_start_rotation");
        call.next(Answer::Done, now);
        call.next(vault(), now);
        let new = Answer::Password(Zeroizing::new("new".into()));
        let Step::Propose(e) = call.next(new, now) else {
            panic!("a proposal");
        };
        let Answer::Vault(mut v) = vault() else {
            unreachable!()
        };
        v.pending.push(Pending {
            record: "r".into(),
            host: e.host.clone(),
            username: e.username.clone(),
            password: Zeroizing::new(e.password.clone()),
            edit: false,
            keeps_password: false,
            totp: false,
            saved_at: 1,
            matches: vec!["shop".into()],
            retire: false,
            agent_change: true,
        });
        tools.locked();
        let step = call.next(Answer::Vault(v), now);
        assert!(matches!(step, Step::Resolve { keep_for: None, .. }));
        assert!(!holds(&tools), "thrown away, and not held");
    }
}
