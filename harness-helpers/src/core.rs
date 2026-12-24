//! What vulti-agent stands on, faked: the vault, the quick store, automatic
//! sync with an owner who answers (or not), and the clock. Both agents, the
//! Kotlin and the Blood, call it by the same messages, so what they ask of it
//! can be compared too. Every login and secret in it is made up.
//!
//! A call and its answer are lists of fields, each its length (u32, big-endian)
//! and its bytes. A call: its name, then its arguments. An answer: "ok" or
//! "no" (then what went wrong; "refused" for a ProtocolException), how many
//! fields of events follow, those, then the results. Events: "updated" ms;
//! "removed"; "grants" n and the n sealed grants to keep.
use std::collections::BTreeMap;
use vb_kit::Rng;
use vulti_core::{quick, vault};

pub const VERSION: &str = "9.8.7";
const HOUR: i64 = 3_600_000;

#[derive(Clone, Default)]
pub struct Login {
    pub id: String,
    pub host: String,
    pub username: String,
    pub password: String,
    pub notes: String,
    pub deleted: bool,
    pub retired: bool,
    pub file: bool,
    pub owner_code: bool,
}

#[derive(Clone, Default)]
pub struct Ask {
    pub id: String,
    pub host: String,
    pub username: String,
    pub owner_code: bool,
    pub why: Option<Vec<String>>,
    pub kind: String,
    pub title: String,
    pub key_type: String,
    pub password: String,
    pub notes: String,
    pub passphrase: String,
    pub public: String,
}

#[derive(Clone)]
struct Found {
    host: String,
    username: String,
    password: String,
    notes: String,
    shared: bool,
    file: bool,
}

#[derive(Clone)]
struct Grant {
    id: String,
    purpose: String,
    until: i64,
    logins: Vec<Ask>,
    sealed: Vec<u8>,
}

#[derive(Clone)]
struct LoginAsk {
    id: String,
    logins: Vec<String>,
    purpose: String,
    reason: String,
    state: &'static str,
    until: i64,
    allowed: Vec<String>,
    /// When the owner answers, and how.
    answer: Option<(i64, Reply)>,
    ends: i64,
}

#[derive(Clone)]
struct CodeAsk {
    id: String,
    host: String,
    username: String,
    state: &'static str,
    code: String,
    until: i64,
    next: String,
    period: i64,
    answer: Option<(i64, Reply)>,
    ends: i64,
}

#[derive(Clone, Debug)]
pub enum Reply {
    Allow { seconds: i64, all_but: usize },
    Decline,
    Code { left: i64, next: bool, period: i64 },
}

pub struct World {
    r: Rng,
    pub now: i64,
    /// The clock runs by itself, not only when an agent sleeps.
    pub real: Option<std::time::Instant>,
    pub member: bool,
    from: String,
    pub logins: Vec<Login>,
    pub ask: Vec<Ask>,
    sealed: Vec<u8>,
    /// The quick store's own changes over the package, by (host, username).
    own: BTreeMap<(String, String), Found>,
    pub inbox: Vec<String>,
    /// Every item there was.
    pub made: Vec<String>,
    grants: Vec<Grant>,
    changes: BTreeMap<String, (String, String, String)>,
    login_asks: Vec<LoginAsk>,
    code_asks: Vec<CodeAsk>,
    /// How the owner answers the asks to come; when empty, not at all.
    pub answers: Vec<(i64, Reply)>,
    /// The next call with this name fails so.
    pub fail: Option<(&'static str, &'static str, String)>,
    /// The next save makes this many inbox items in place of one.
    pub items: Option<usize>,
    events: Vec<Vec<u8>>,
    pub trace: Vec<String>,
    pub calls: u64,
    /// Bytes for new passwords, apart: the Kotlin takes them elsewhere.
    random: Rng,
    /// A run of lines (`harness.next`, `harness.reply`): what comes next.
    pub script: Option<Box<dyn FnMut(&mut World) -> Option<Vec<u8>> + Send>>,
    pub reply: Option<Vec<u8>>,
}

pub type Answer = Result<Vec<Vec<u8>>, (&'static str, String)>;

pub fn put(out: &mut Vec<u8>, f: &[u8]) {
    out.extend((f.len() as u32).to_be_bytes());
    out.extend(f);
}

pub fn fields(mut b: &[u8]) -> Vec<Vec<u8>> {
    let mut v = vec![];
    while !b.is_empty() {
        let n = u32::from_be_bytes(b[..4].try_into().unwrap()) as usize;
        v.push(b[4..4 + n].to_vec());
        b = &b[4 + n..];
    }
    v
}

const SITES: [&str; 12] = [
    "github.com", "gitlab.com", "github.io", "bank.co.uk", "example.org", "shop.example.net", "mail.example.org",
    "localhost", "10.0.0.7", "xn--mnchen-3ya.de", "a.b.c.example.com", "news.site",
];
const USERS: [&str; 8] = ["ann@example.org", "bob", "Zoë", "team lead", "bot-7", "李雷", "o'neil \"q\"", "ann"];
const NOTES: [&str; 6] = ["", "recovery: ask Ann", "line one\nline two", "ends with a break\n", "tab\there \u{1F511}", "2FA by text to 555"];

pub fn host_of(site: &str) -> Option<String> {
    // siteToHost (engine Quick.kt), over the core's normalize_host.
    let mut s = site.trim();
    if let Some(i) = s.find("://") {
        s = &s[i + 3..];
    }
    s = s.split(['/', '?', '#']).next().unwrap();
    s = s.rsplit('@').next().unwrap();
    let mut t = if s.starts_with('[') {
        format!("{}]", s.split(']').next().unwrap())
    } else if s.matches(':').count() == 1 {
        s.split(':').next().unwrap().into()
    } else {
        s.to_string()
    };
    t = t.to_lowercase().trim_end_matches('.').to_string();
    (!t.is_empty() && quick::normalize_host(&t).is_ok()).then_some(t)
}

impl World {
    pub fn new(seed: u64, size: u64) -> World {
        let mut w = World {
            r: Rng::new(seed ^ 0x5EED), now: 1_766_000_000_000 + (seed % 1000) as i64, real: None, member: true, from: "Ann's phone".into(),
            logins: vec![], ask: vec![], sealed: vec![], own: BTreeMap::new(), inbox: vec![], made: vec![], grants: vec![], changes: BTreeMap::new(),
            login_asks: vec![], code_asks: vec![], answers: vec![], fail: None, items: None, events: vec![], trace: vec![], calls: 0,
            random: Rng::new(seed ^ 0xAB), script: None, reply: None,
        };
        if w.r.chance(1, 8) {
            w.from = ["", "  ", "Zoë \"Z\""][w.r.below(3) as usize].into();
        }
        for _ in 0..w.r.below(size + 1) {
            let l = w.login();
            w.logins.push(l);
        }
        for _ in 0..w.r.below(size + 1) {
            let a = w.ask_first();
            w.ask.push(a);
        }
        if size > 100 {
            // Long names, so that a page of them is past its limit.
            w.ask.iter_mut().for_each(|a| a.username.push_str(&"\u{1F511}long".repeat(30)));
        }
        w.package();
        w
    }

    fn id(&mut self) -> String {
        format!("{:016x}", self.r.next_u64())
    }

    /// A made-up secret: `pw` or `pp` marks it, so that a reply can be searched for them.
    pub fn secret(&mut self, mark: &str) -> String {
        let odd = ["", "\"", "\\", "é", "\u{1F600}", " ", "\u{7}", "\u{7f}"][self.r.below(8) as usize];
        format!("{mark}~{:012x}{odd}~", self.r.next_u64() >> 16)
    }

    fn login(&mut self) -> Login {
        let id = self.id();
        let password = self.secret("pw");
        let r = &mut self.r;
        Login {
            id, host: r.pick(&SITES).to_string(), username: r.pick(&USERS).to_string(), password, notes: r.pick(&NOTES).to_string(),
            deleted: r.chance(1, 15), retired: r.chance(1, 15), file: r.chance(1, 15), owner_code: r.chance(1, 3),
        }
    }

    fn ask_first(&mut self) -> Ask {
        let id = self.id();
        let password = self.secret("pw");
        let passphrase = if self.r.chance(1, 2) { self.secret("pp") } else { String::new() };
        let r = &mut self.r;
        let why = r.chance(2, 3).then(|| {
            ["breached", "reused", "weak", "old", "short"].iter().filter(|_| r.chance(1, 3)).map(|s| s.to_string()).collect()
        });
        if r.chance(1, 5) {
            return Ask {
                id, kind: "secret".into(), title: r.pick(&["", "Deploy key", "API \"prod\""]).to_string(),
                key_type: r.pick(&["", "ssh", "api"]).to_string(), password, passphrase,
                public: r.pick(&["", "ssh-ed25519 AAAA"]).to_string(), ..Ask::default()
            };
        }
        Ask {
            id, host: r.pick(&SITES).to_string(), username: r.pick(&USERS).to_string(), owner_code: r.chance(1, 3), why,
            password, notes: r.pick(&NOTES).to_string(), ..Ask::default()
        }
    }

    /// A new package came.
    fn package(&mut self) {
        self.sealed = (0..40).map(|_| self.r.below(256) as u8).collect();
    }

    /// Something happens between two calls of the agent's.
    pub fn happens(&mut self) {
        match self.r.below(16) {
            0 => self.now += self.r.below(5000) as i64,
            // Just before an open ask runs out.
            1 => self.now += *self.r.pick(&[90_000, 110_000, 560_000, 590_000]) + self.r.below(9000) as i64,
            2 => self.now += self.r.below(3 * HOUR as u64) as i64,
            3 => self.now += self.r.below(20 * 24 * HOUR as u64) as i64,
            4 | 5 => {
                // The owner's device took some saves in.
                let k = self.r.below(self.inbox.len() as u64 + 1) as usize;
                self.inbox.drain(..k);
                let ms = self.now;
                self.event(&["updated", &ms.to_string()]);
            }
            6 => {
                // It kept the changes made here, and says so in its package.
                let own = std::mem::take(&mut self.own);
                for ((host, _), f) in own {
                    let new = self.r.chance(1, 4);
                    match self.logins.iter_mut().find(|l| l.host == host && !new) {
                        Some(l) => (l.username, l.password, l.notes) = (f.username, f.password, f.notes),
                        None => {
                            let id = self.id();
                            self.logins.push(Login { id, host, username: f.username, password: f.password, notes: f.notes, ..Login::default() });
                        }
                    }
                }
                self.package();
            }
            7 => {
                let l = self.login();
                self.logins.push(l);
                let a = self.ask_first();
                self.ask.push(a);
                self.package();
            }
            8 if !self.ask.is_empty() => {
                // Always available now.
                let k = self.r.below(self.ask.len() as u64) as usize;
                let a = self.ask.remove(k);
                if a.kind != "secret" {
                    self.logins.push(Login { id: a.id, host: a.host, username: a.username, password: a.password, notes: a.notes, ..Login::default() });
                }
                self.package();
            }
            9 if !self.logins.is_empty() => {
                let k = self.r.below(self.logins.len() as u64) as usize;
                self.logins.remove(k);
                self.package();
            }
            10 if self.r.chance(1, 6) => {
                self.member = false;
                self.grants.clear();
                self.changes.clear();
                self.keep();
                self.event(&["removed"]);
            }
            11 if self.r.chance(1, 3) => self.member = true,
            12 => {
                let name = *self.r.pick(&["save", "waiting", "find", "opened", "ask_logins", "inbox", "sites"]);
                let refused = self.r.chance(1, 2);
                self.fail = Some((name, if refused { "refused" } else { "no" }, "the disk is \"full\"".into()));
            }
            13 => self.items = Some(self.r.below(3) as usize),
            _ => {}
        }
        for _ in 0..self.r.below(5).saturating_sub(3) {
            let after = *self.r.pick(&[0, 200, 1000, 44_000, 46_000, 90_000]);
            let a = match self.r.below(5) {
                0 => Reply::Decline,
                1 | 2 => Reply::Allow { seconds: *self.r.pick(&[30, 3600, 86_400, 31_536_000]), all_but: self.r.below(3) as usize },
                _ => Reply::Code { left: self.r.below(31) as i64, next: self.r.chance(1, 2), period: *self.r.pick(&[30, 60]) },
            };
            self.answers.push((after, a));
        }
    }

    fn event(&mut self, f: &[&str]) {
        self.events.extend(f.iter().map(|s| s.as_bytes().to_vec()));
    }

    /// The grants to keep on disk changed.
    fn keep(&mut self) {
        let n = self.grants.len().to_string();
        self.event(&["grants", &n]);
        let sealed: Vec<_> = self.grants.iter().map(|g| g.sealed.clone()).collect();
        self.events.extend(sealed);
    }

    /// The secrets a reply may hold now: those of logins always shared, of
    /// grants running, and of the agent's own changes.
    pub fn may_show(&self) -> Vec<String> {
        let own = self.own.values().map(|f| f.password.clone());
        let always = self.logins.iter().map(|l| l.password.clone());
        let granted = self.grants.iter().filter(|g| g.until * 1000 > self.now).flat_map(|g| &g.logins);
        let granted = granted.flat_map(|a| [a.password.clone(), a.passphrase.clone()]);
        let changed = self.changes.values().map(|c| c.1.clone());
        own.chain(always).chain(granted).chain(changed).collect()
    }

    /// The logins a grant holds now.
    pub fn granted_logins(&self) -> Vec<Ask> {
        self.grants.iter().flat_map(|g| g.logins.clone()).collect()
    }

    /// Time went on: grants end, the owner answers, asks run out.
    fn settle(&mut self) {
        let now = self.now;
        let n = self.grants.len();
        self.grants.retain(|g| g.until * 1000 > now);
        let mut keep = n != self.grants.len();
        for i in 0..self.login_asks.len() {
            let mut a = self.login_asks[i].clone();
            if a.state != "asking" {
                continue;
            }
            match a.answer.clone() {
                Some((at, Reply::Allow { seconds, all_but })) if at <= now => {
                    a.state = "allowed";
                    a.until = at / 1000 + seconds;
                    let n = a.logins.len();
                    a.allowed = a.logins[..n - all_but.min(n - 1)].to_vec();
                    let logins: Vec<Ask> = self.ask.iter().filter(|x| a.allowed.contains(&x.id)).cloned().collect();
                    if a.until * 1000 > now {
                        let sealed = (0..self.r.range(1, 90)).map(|_| self.r.below(256) as u8).collect();
                        self.grants.push(Grant { id: a.id.clone(), purpose: a.purpose.clone(), until: a.until, logins, sealed });
                        keep = true;
                    }
                }
                Some((at, Reply::Decline)) if at <= now => a.state = "declined",
                _ if a.ends <= now => a.state = "no_answer",
                _ => {}
            }
            self.login_asks[i] = a;
        }
        for a in &mut self.code_asks {
            if a.state != "asking" {
                continue;
            }
            match a.answer.clone() {
                Some((at, Reply::Code { left, next, period })) if at <= now => {
                    a.state = "given";
                    a.code = format!("{:06}", self.r.below(1_000_000));
                    a.until = at / 1000 + left;
                    a.next = if next { format!("{:06}", self.r.below(1_000_000)) } else { String::new() };
                    a.period = period;
                }
                Some((at, Reply::Decline)) if at <= now => a.state = "declined",
                _ if a.ends <= now => a.state = "ended",
                _ => {}
            }
        }
        let held: Vec<&String> = self.grants.iter().flat_map(|g| g.logins.iter().map(|l| &l.id)).collect();
        self.changes.retain(|id, _| held.contains(&id));
        if keep {
            self.keep();
        }
    }

    fn granted(&self, id: &str) -> Option<&Ask> {
        self.grants.iter().flat_map(|g| &g.logins).find(|l| l.id == id)
    }

    fn quick(&self) -> Vec<Found> {
        let mut v: Vec<Found> = vec![];
        for l in self.logins.iter().filter(|l| !l.deleted && !l.host.is_empty()) {
            if self.own.contains_key(&(l.host.clone(), l.username.clone())) {
                continue;
            }
            v.push(Found { host: l.host.clone(), username: l.username.clone(), password: l.password.clone(), notes: l.notes.clone(), shared: l.id.as_bytes()[0] != b'7', file: l.file });
        }
        v.extend(self.own.values().cloned());
        v
    }

    /// One call, framed, and its framed answer.
    pub fn frame(&mut self, call: &[u8]) -> Vec<u8> {
        let f = fields(call);
        let args: Vec<&[u8]> = f[1..].iter().map(|b| &b[..]).collect();
        let name = std::str::from_utf8(&f[0]).unwrap().to_string();
        if let Some(t) = &mut self.real {
            let gone = t.elapsed().as_millis() as i64;
            *t += std::time::Duration::from_millis(gone as u64);
            self.now += gone;
        }
        let before = self.calls;
        let a = self.call(&name, &args);
        let mut out = vec![];
        // They come with a call that both agents make.
        let events = if self.calls > before { std::mem::take(&mut self.events) } else { vec![] };
        put(&mut out, if a.is_ok() { b"ok" } else { b"no" });
        put(&mut out, events.len().to_string().as_bytes());
        events.iter().for_each(|e| put(&mut out, e));
        match a {
            Ok(v) => v.iter().for_each(|x| put(&mut out, x)),
            Err((kind, why)) => {
                put(&mut out, kind.as_bytes());
                put(&mut out, why.as_bytes());
            }
        }
        out
    }

    fn call(&mut self, name: &str, a: &[&[u8]]) -> Answer {
        let s = |i: usize| String::from_utf8(a[i].to_vec()).unwrap();
        let ok = |v: Vec<String>| Ok(v.into_iter().map(String::into_bytes).collect());
        // The clock, the driver and pure functions are no part of what is compared.
        match name {
            "now" => return ok(vec![self.now.to_string()]),
            "sleep" => {
                if self.real.is_none() {
                    self.now += s(0).parse::<i64>().unwrap();
                }
                return ok(vec![]);
            }
            "harness.next" => {
                let mut script = self.script.take().expect("a run");
                let line = script(self);
                self.script = Some(script);
                return Ok(line.into_iter().collect());
            }
            "harness.reply" => {
                self.reply = a.first().map(|b| b.to_vec());
                return ok(vec![]);
            }
            "random" => return Ok(vec![(0..s(0).parse::<usize>().unwrap()).map(|_| self.random.next_u64() as u8).collect()]),
            "sha256" => return Ok(vec![<sha2::Sha256 as sha2::Digest>::digest(a[0]).to_vec()]),
            "host" => return ok(host_of(&s(0)).into_iter().collect()),
            "clean_label" => return ok(vault::clean_label(&s(0)).into_iter().collect()),
            "label_name" => {
                let l = s(0);
                let name = vault::LABELS.iter().position(|x| *x == l).map(|i| vault::LABEL_NAMES[i].to_string());
                return ok(vec![if l.is_empty() { "No label".into() } else { name.unwrap_or(l) }]);
            }
            "labels" => return ok(vault::LABELS.iter().map(|x| x.to_string()).collect()),
            "methods" => return ok(vault::SECOND_FACTOR_METHODS.iter().map(|x| x.to_string()).collect()),
            "note_line" => return ok(vec![vault::with_note_line(&s(0), &s(1))]),
            "words" => return ok(vec![format!("{} words, symbols {}", s(0), s(1))]),
            _ => {}
        }
        self.calls += 1;
        self.trace.push(format!("{name} {:016x}", {
            let mut all = vec![];
            a.iter().for_each(|x| put(&mut all, x));
            crate::hash(0, &all)
        }));
        if self.fail.as_ref().is_some_and(|f| f.0 == name) {
            let f = self.fail.take().unwrap();
            return Err((f.1, f.2));
        }
        self.settle();
        let host = |h: &str| host_of(h).unwrap_or(h.to_lowercase());
        match name {
            "ensure_slots" | "authorize" | "approved" | "waiting" | "settled" | "start" | "stop" => ok(vec![]),
            "member" => ok(vec![(self.member as u8).to_string()]),
            "from" => ok(self.member.then(|| self.from.clone()).into_iter().collect()),
            "unsynced" => ok(vec![self.inbox.len().to_string()]),
            "inbox" => ok(self.inbox.clone()),
            "remove_inbox" => {
                self.inbox.retain(|i| i.as_bytes() != a[0]);
                ok(vec![])
            }
            "sites" => {
                let v: std::collections::BTreeSet<String> = self.logins.iter().filter(|l| !l.deleted && !l.file).map(|l| quick::normalize_host(&l.host).unwrap_or(l.host.to_lowercase())).collect();
                ok(v.into_iter().collect())
            }
            "find" => {
                let q = s(0).trim().to_lowercase();
                let bare = !q.is_empty() && !q.contains(['.', ':', '/', '@', '?', '#']);
                let want = if bare { Some(q.clone()) } else { host_of(&q) };
                let mut out = vec![];
                for f in self.quick() {
                    let hit = want.as_ref().is_some_and(|w| if bare { f.host.split('.').any(|p| p == w) } else { f.host == *w || f.host.ends_with(&format!(".{w}")) });
                    if hit {
                        out.extend([f.host, f.username, f.password, f.notes, (f.shared as u8).to_string(), (f.file as u8).to_string()]);
                    }
                }
                ok(out)
            }
            "save" => {
                // site username password notes edit_of method detail keeps retire label changes note_line quick
                for _ in 0..self.items.take().unwrap_or(1) {
                    let id = self.id();
                    self.made.push(id.clone());
                    self.inbox.push(id);
                }
                let (h, edit_of) = (host(&s(0)), s(4));
                if s(12) == "1" && s(8) == "0" {
                    if !edit_of.is_empty() {
                        self.own.remove(&(h.clone(), edit_of));
                    }
                    self.own.insert((h.clone(), s(1)), Found { host: h, username: s(1), password: s(2), notes: s(3), shared: true, file: false });
                }
                ok(vec![])
            }
            "restore" => {
                let h = s(0);
                self.own.remove(&(h.clone(), s(1)));
                self.own.insert((h.clone(), s(2)), Found { host: h, username: s(2), password: s(3), notes: s(4), shared: true, file: false });
                ok(vec![])
            }
            "package" => Ok(self.member.then(|| self.sealed.clone()).into_iter().collect()),
            "opened" => {
                let b = |x: bool| (x as u8).to_string();
                let mut v = vec![self.logins.len().to_string()];
                for l in &self.logins {
                    v.extend([l.id.clone(), l.host.clone(), l.username.clone(), l.password.clone(), l.notes.clone(), b(l.deleted), b(l.retired), b(l.file), b(l.owner_code)]);
                }
                for x in &self.ask {
                    v.extend([x.id.clone(), x.host.clone(), x.username.clone(), b(x.owner_code), x.why.clone().unwrap_or_default().join(","), x.kind.clone(), x.title.clone(), x.key_type.clone()]);
                }
                ok(v)
            }
            "keep_grants_for" => {
                let n: usize = self.grants.iter().map(|g| g.logins.len()).sum();
                for g in &mut self.grants {
                    g.logins.retain(|l| a.contains(&l.id.as_bytes()));
                }
                self.grants.retain(|g| !g.logins.is_empty());
                if n != self.grants.iter().map(|g| g.logins.len()).sum::<usize>() {
                    self.keep();
                }
                ok(vec![])
            }
            "restored" => {
                // What the agent had on its disk, and which of it still holds.
                self.grants.retain(|g| a.contains(&&g.sealed[..]));
                if self.grants.len() != a.len() {
                    self.keep();
                }
                ok(vec![])
            }
            "granted" => ok(self.granted(&s(0)).map(|l| vec![l.kind.clone(), l.password.clone(), l.notes.clone(), l.passphrase.clone(), l.public.clone()]).unwrap_or_default()),
            "granted_until" => ok(self.grants.iter().filter(|g| g.logins.iter().any(|l| l.id.as_bytes() == a[0])).map(|g| g.until).max().map(|u| u.to_string()).into_iter().collect()),
            "used" => ok(vec![]),
            "change" => ok(self.changes.get(&s(0)).map(|c| vec![c.0.clone(), c.1.clone(), c.2.clone()]).unwrap_or_default()),
            "note_change" => {
                if self.granted(&s(0)).is_some() {
                    self.changes.insert(s(0), (s(1), s(2), s(3)));
                }
                ok(vec![])
            }
            "ask_logins" => {
                // purpose reason agent id...
                if !self.member {
                    return ok(vec![]);
                }
                let ids: Vec<String> = (3..a.len()).map(s).collect();
                let reason: String = s(1).split_whitespace().collect::<Vec<_>>().join(" ").chars().take(200).collect();
                if let Some(x) = self.login_asks.iter().find(|x| x.state == "asking" && x.logins == ids && x.purpose == s(0) && x.reason == reason) {
                    return ok(vec![x.id.clone()]);
                }
                if self.login_asks.len() % 4 == 3 {
                    self.login_asks.pop();
                    return Err(("refused", "10 asks in an hour: wait, or ask the owner in your chat".into()));
                }
                self.login_asks.iter_mut().filter(|x| x.state == "asking").for_each(|x| x.state = "ended");
                let answer = self.answer(|r| !matches!(r, Reply::Code { .. }));
                let id = self.id();
                self.login_asks.push(LoginAsk { id: id.clone(), logins: ids, purpose: s(0), reason, state: "asking", until: 0, allowed: vec![], answer, ends: self.now + 600_000 });
                ok(vec![id])
            }
            "login_ask" | "pending_login_ask" => {
                let one = self.login_asks.iter().find(|x| if a.is_empty() { x.state == "asking" } else { x.id.as_bytes() == a[0] });
                ok(one.map(|x| {
                    let mut v = vec![x.id.clone(), x.purpose.clone(), x.state.into(), x.until.to_string(), x.logins.len().to_string()];
                    v.extend(x.logins.iter().cloned());
                    v.extend(x.allowed.iter().cloned());
                    v
                }).unwrap_or_default())
            }
            "ask_code" => {
                if !self.member {
                    return ok(vec![]);
                }
                if let Some(x) = self.code_asks.iter().find(|x| x.state == "asking" && x.host == s(0) && x.username == s(1)) {
                    return ok(vec![x.id.clone()]);
                }
                let answer = self.answer(|r| !matches!(r, Reply::Allow { .. }));
                let id = self.id();
                self.code_asks.push(CodeAsk { id: id.clone(), host: s(0), username: s(1), state: "asking", code: String::new(), until: 0, next: String::new(), period: 30, answer, ends: self.now + 120_000 });
                ok(vec![id])
            }
            "code_ask" | "pending_code_ask" => {
                let one = self.code_asks.iter().find(|x| if a.is_empty() { x.state == "asking" } else { x.id.as_bytes() == a[0] });
                ok(one.map(|x| vec![x.id.clone(), x.host.clone(), x.username.clone(), x.state.into(), x.code.clone(), x.until.to_string(), x.next.clone(), x.period.to_string()]).unwrap_or_default())
            }
            "grants" => {
                let mut v = vec![];
                for g in &self.grants {
                    v.extend([g.id.clone(), g.purpose.clone(), g.until.to_string(), g.logins.len().to_string()]);
                    v.extend(g.logins.iter().map(|l| l.id.clone()));
                }
                ok(v)
            }
            _ => panic!("no such call: {name}"),
        }
    }

    fn answer(&mut self, fits: impl Fn(&Reply) -> bool) -> Option<(i64, Reply)> {
        let k = self.answers.iter().position(|a| fits(&a.1))?;
        let (after, r) = self.answers.remove(k);
        Some((self.now + after, r))
    }
}
