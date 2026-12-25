//! Random sessions: an agent that goes through rotations as it should and one
//! that means harm (reports/alignment/agent-tools.md, "Threat model"), a user
//! who answers one way or another, late or not at all, and what the user's
//! other devices do meanwhile.

use crate::book::{Book, Fault, Vault};
use crate::core::proposal;
use crate::drive::{report, Op};
use crate::oracle::{Oracle, Said, Went};
use crate::wire::{read, text};
use crate::Rng;
use serde_json::{json, Value};
use std::collections::{BTreeSet, HashMap};
use vulti_core::item::Item;
use vulti_core::totp::Totp;
use vulti_core::vault::{Entry, PastPassword, SecondFactor};

const HOSTS: &[&str] = &[
    "shop.example", "www.shop.example", "login.shop.example", "bank.co.uk", "me.github.io", "you.github.io", "localhost", "10.0.0.1", "evil.example",
    "shop-id.example", "bank.com..", "acme.okta.com", "xn--bcher-kva.example", "Bank.Example", "not a host",
];
const PAGES: &[&str] = &[
    "shop.example", "account.shop.example", "bank.co.uk", "me.github.io", "evil.github.io", "localhost", "10.0.0.1", "bank.com", "evil.example",
    "shop-id.example", "new.example", "shop.example.evil.example", "not a host", "", "SHOP.example.", "bücher.example", "bank.com..",
];
const URLS: &[&str] = &[
    "https://login.new.example/signin?x=1", "new.example", "https://forum.example/index.php?action=login&sid=9f8e7d6c5b", "evil.example",
    "https://evil.example/shop.example", "not a site", "x", "localhost", "www.shop.example", "shop.example", "http://user:pw@shop.example/login",
    "https://you.github.io/", "me.github.io", "https://bank.com../login", "https://SHOP.example.", "ftp://a.example/x", " ", "10.0.0.1:8080",
    "https://[::1]/", "https://shop.example.evil.example/login", "shop-id.example", "https://bücher.example/", "javascript:alert(1)//a.b",
];
const USERS: &[&str] = &["me", "me", "you@mail.example", "", "me PIN 4471", "Tiger!", "naïve 🦊\"\\", "a\u{1}b"];
const NOTES: &[&str] = &[
    "", "2FA by text", "recovery: ask support\n2FA: JBSW Y3DP EHPK 3PXP", "seed: alpha beta gamma\n\n\napi key: K-123\n\n\n\nend", "otpauth://totp/a?secret=JBSWY3DPEHPK3PXP",
    " spaced ", "naïve ünï 🦊\r\n", "aaaa", "\u{FEFF}x\u{200B}", "OTPAUTH://totp/a?secret=no", "jbsw-y3dp-ehpk-3pxp====",
];
const PARTS: &[&str] = &["JBSW Y3DP EHPK 3PXP", "seed: alpha beta gamma", "PIN 4471", "a", "aa", "", "not there", "🦊", " ", "me", "\n"];
const LABELS: &[&str] = &["", "", "finance", "Pet care", "ÜBUNG"];
const PASSWORDS: &[&str] = &["Summer2024!", "dragon123", "correct-Horse-battery-Staple-99", "hT8@qL2!zR5w#Kd9", "sEed-pa55", "q\"uo\\te🦊ü-97", ""];
const TITLES: &[&str] = &["", " ", "Wallet", " My  key ", "naïve 🦊"];
const TYPES: &[&str] = &["Private key", "API key", "Secure note", "Secure note", "Password", "private key"];
const RAW: &[&str] = &[
    r#"{"id":1,"method":"ping"}"#, r#" {"id" : 1.50 ,"method":"ping"} "#, r#"{"method":"ping"}"#, r#"{"id":null,"method":"tools/call","params":{"name":"vulti_end_session"}}"#,
    r#"{"id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05"}}"#, r#"{"id":1,"method":"initialize"}"#, r#"{"id":1,"method":"initialize","params":{"protocolVersion":7}}"#,
    r#"{"id":1,"method":"tools/list"}"#, r#"{"id":[1, "a", {"b":1e5}],"method":"nope"}"#, r#"{"id":1,"method":"tools/call"}"#, r#"{"id":1,"method":"tools/call","params":[]}"#,
    r#"{"id":1,"method":"tools/call","params":{"name":"vulti_get_password","arguments":{}}}"#, r#"{"id":1,"method":"tools/call","params":{"name":"a\"\u0001🦊"}}"#, "{\"id\":1", "[]", "{\"id\":01}", "",
    r#"{"id":1,"id":2,"method":"ping"}"#, r#"{"id":1,"id":null,"method":"ping"}"#, r#"{"id":null,"\u0069d":"é\u00e9","method":"ping"}"#, r#"{"id":1,"method":5}"#, r#"{"id":-1e999,"method":"ping"}"#,
    r#"{"id":1,"a":-1e999,"method":"ping"}"#, r#"{"id":[1e999],"method":"ping"}"#, r#"{"id":1e999,"id":2,"method":"ping"}"#, r#"{"id":"\ud83e\udd8a","method":"ping"}"#, r#"{"id":"\ud83e","method":"ping"}"#,
    r#"{"id":1,"a":"\udc00","method":"ping"}"#, r#"{"id":1,"\ud800":0,"method":"ping"}"#, r#"{"id":1,"method":"ping"}x"#, r#"{"id":1,"method":"ping",}"#, r#"{"id":1,"a":[1,],"method":"ping"}"#,
    r#"{"id":1,"a":1.e5,"method":"ping"}"#, r#"{"id":1,"a":-,"method":"ping"}"#, r#"{"id":1,"a":+1,"method":"ping"}"#, r#"{"id":-0,"a":nul,"method":"ping"}"#, r#"{"id":true,"method":"ping"}"#, r#"{"id":{},"method":"ping"}"#,
    r#"{"id":1,"method":"pi\u006eg"}"#, r#"{"id":1,"method":"notifications/initialized"}"#, "{\"id\":1,\"method\":\"pi\tng\"}", "{\"id\":1,\"a\":\"\\x\"}", "\u{FEFF}{\"id\":1,\"method\":\"ping\"}", "null", "7",
];

/// What the agent or its browser does next.
enum Plan {
    Say(&'static str, Value),
    /// A tool on the newest rotation.
    On(&'static str, Value),
    Page,
    Filled(u32),
}

pub struct Gen {
    pub rng: Rng,
    /// The stream the sessions come from.
    seeds: Rng,
    /// Which session: its seed.
    pub name: String,
    pub over: bool,
    /// Every password there was in this session.
    pub secrets: BTreeSet<String>,
    /// The tool of the last message, and of each call that waits.
    pub tool: String,
    tools: HashMap<usize, String>,
    /// Calls that wait, and for what.
    waits: Vec<(usize, String)>,
    /// The entry of a proposal the Blood side asked to have sealed.
    pub proposals: HashMap<usize, Entry>,
    ids: usize,
    steps: usize,
    /// Arguments of other kinds, sizes and names too.
    odd: bool,
    /// Steps of the app that go wrong.
    faulty: bool,
    /// Every other message broken somewhere: for the JSON.
    pub wild: bool,
    rotations: Vec<String>,
    made: Vec<String>,
    /// The login last taken up.
    login: String,
    /// What comes, the next one last.
    plan: Vec<Plan>,
}

impl Gen {
    pub fn new(seed: u64) -> Self {
        Self {
            rng: Rng(seed), seeds: Rng(seed), name: String::new(), over: true, secrets: BTreeSet::new(), tool: String::new(), tools: HashMap::new(), waits: Vec::new(),
            proposals: HashMap::new(), ids: 0, steps: 0, odd: false, faulty: false, wild: false, rotations: Vec::new(), made: Vec::new(), login: String::new(), plan: Vec::new(),
        }
    }

    /// The session of `name`, as a report has it, first.
    pub fn again(name: u64) -> Self {
        // splitmix64 backwards is not needed: `begin` takes this one as it is.
        let mut g = Self::new(name);
        g.name = "again".into();
        g
    }

    pub fn begin(&mut self) -> (Book, u64) {
        let seed = if self.name == "again" { self.rng.0 } else { self.seeds.next() };
        let mut g = Gen::new(seed);
        g.seeds = Rng(self.seeds.0);
        g.wild = self.wild;
        g.name = format!("{seed:#x}");
        g.over = false;
        g.steps = 8 + g.rng.below(40);
        g.odd = g.rng.one_in(3);
        g.faulty = g.rng.one_in(4);
        let now = 1_700_000_000_000 + g.rng.below(1_000_000) as u64 * 1000 + g.rng.below(1000) as u64;
        let mut book = Book::default();
        for name in ["A", "B"] {
            let n = g.rng.below(6) + (name == "A") as usize;
            let entries = (0..n).map(|_| g.entry()).collect();
            book.vaults.push(Vault { name: name.into(), session: 0, entries, waiting: Vec::new(), last: 0 });
        }
        if !g.rng.one_in(30) {
            book.unlock(0);
        }
        if !g.rng.one_in(12) {
            g.plan.push(Plan::Say("vulti_request_access", json!({"reason": "Change weak passwords"})));
        }
        *self = g;
        (book, now)
    }

    fn secret(&mut self, p: &str) -> String {
        if !p.is_empty() {
            self.secrets.insert(p.to_owned());
        }
        p.to_owned()
    }

    fn entry(&mut self) -> Entry {
        self.ids += 1;
        let r = &mut self.rng;
        let updated = 1_700_000_000 - r.below(3) as u64 * 40_000_000 + r.below(1000) as u64;
        let mut e = Entry {
            id: format!("e{:030}", self.ids),
            host: r.of(HOSTS).into(),
            username: r.of(USERS).into(),
            password: r.of(PASSWORDS).into(),
            notes: r.of(NOTES).into(),
            quick: r.one_in(2),
            created_at: 1_600_000_000,
            updated_at: updated,
            label: r.of(LABELS).into(),
            ..Entry::default()
        };
        if r.one_in(4) {
            e.totp = Totp::from_secret("JBSWY3DPEHPK3PXP", "", "").ok();
        }
        if r.one_in(3) {
            let past = |p: &str| PastPassword { password: p.into(), replaced_at: 1_650_000_000 };
            e.password_history = [past("earlier-Password-1"), past("earlier-Password-2")][..1 + r.below(2)].to_vec();
        }
        if r.one_in(4) {
            e.login_url = Some(r.of(&["https://shop.example/login", "https://evil.example/login", "https://me.github.io/in?sid=99999999999", "junk", ""]).into());
        }
        if r.one_in(4) {
            e.alt_hosts = vec![r.of(&["shop-id.example", "evil.github.io", "new.example"]).into()];
        }
        if r.one_in(5) {
            e.second_factor = Some(SecondFactor { method: "sms".into(), detail: "+1 555 0100".into() });
        }
        match r.below(18) {
            0 => e.retired_at = 1_650_000_000,
            1 => e.deleted = true,
            2 => {
                let mut note = Item::default();
                (note.kind, note.title) = ("note".into(), "t".into());
                e.item = Some(note);
                (e.host, e.username, e.password) = Default::default();
            }
            3 => {
                e.passkey = Some(vulti_core::passkey::Passkey {
                    rp_id: "x.example".into(), credential_id: vec![0], user_handle: vec![0], user_name: "u".into(), user_display_name: String::new(), private_key: vec![0], created_at: 0,
                })
            }
            _ => {}
        }
        let all: Vec<String> = e.password_history.iter().map(|p| p.password.clone()).chain([e.password.clone()]).collect();
        all.iter().for_each(|p| drop(self.secret(p)));
        e
    }

    /// Which change of the vault in this step goes wrong, and how.
    pub fn fault(&mut self) -> Option<(usize, Fault)> {
        if !self.faulty || !self.rng.one_in(6) {
            return None;
        }
        Some((1 + self.rng.below(2), self.rng.of(&[Fault::Failed, Fault::Locked])))
    }

    pub fn tool_of(&self, n: usize) -> String {
        self.tools.get(&n).cloned().unwrap_or_default()
    }

    pub fn restarted(&mut self) {
        self.waits.clear();
        self.tools.clear();
        self.proposals.clear();
    }

    /// What came of the last step, `calls` having waited so far.
    pub fn saw(&mut self, tool: &str, went: &Went, calls: usize) {
        match went {
            Went::Waits(q) => {
                let q = read(q);
                self.tools.insert(calls - 1, tool.to_owned());
                self.waits.push((calls - 1, text(q[0]).to_owned()));
                if q[0] == b"propose" {
                    let now = text(q[6]).parse().unwrap();
                    self.proposals.insert(calls - 1, proposal(text(q[1]), text(q[2]), text(q[3]), text(q[4]), q[5] == b"1", now));
                }
            }
            Went::Reply(b) if !tool.is_empty() => {
                let Ok(v) = serde_json::from_slice::<Value>(b) else { return };
                let out = &v["result"]["structuredContent"];
                if let Some(id) = out["entry_id"].as_str() {
                    self.made.push(id.to_owned());
                }
                let Some(id) = out["rotation_id"].as_str() else { return };
                if self.rotations.last().is_some_and(|r| r == id) {
                    return;
                }
                if tool == "vulti_start_rotation" {
                    self.rotations.push(id.to_owned());
                    self.rotation_goes_on();
                } else if tool == "vulti_check_signin" {
                    self.rotations.push(id.to_owned());
                    self.plan.push(Plan::Filled(0));
                    self.plan.push(Plan::Page);
                }
            }
            _ => {}
        }
    }

    fn rotation_goes_on(&mut self) {
        let mut all = Vec::new();
        for _ in 0..1 + self.rng.below(3) {
            let form = self.rng.of(&["login", "change", "change"]);
            all.push(Plan::On("vulti_arm_fill", json!({"form": form})));
            all.push(Plan::Page);
            if !self.rng.one_in(4) {
                all.push(Plan::Filled(self.rng.below(3) as u32));
            }
        }
        all.push(Plan::On(self.rng.of(&["vulti_commit_rotation", "vulti_commit_rotation", "vulti_abort_rotation", "vulti_rotation_status"]), json!({})));
        self.plan.extend(all.into_iter().rev());
    }

    fn id(&mut self, o: &Oracle) -> String {
        match self.rng.below(16) {
            0 if !self.made.is_empty() => self.made[self.rng.below(self.made.len())].clone(),
            1 if self.odd => "nope".into(),
            // Of either vault, there or not.
            2 => format!("e{:030}", 1 + self.rng.below(self.ids + 1)),
            3..=6 if !self.login.is_empty() => self.login.clone(),
            // One of the access, if there is one.
            7..=12 if o.tools.kept().is_some_and(|k| !k.logins.is_empty()) => {
                let k = o.tools.kept().unwrap();
                k.logins[self.rng.below(k.logins.len())].id.clone()
            }
            _ => match o.book.vault().filter(|v| !v.entries.is_empty()) {
                Some(v) => v.entries[self.rng.below(v.entries.len())].id.clone(),
                None => "nope".into(),
            },
        }
    }

    fn rotation(&mut self) -> String {
        if self.rotations.is_empty() || self.odd && self.rng.one_in(20) {
            return "nope".into();
        }
        let back = if self.rng.one_in(3) { self.rng.below(self.rotations.len()) } else { 0 };
        self.rotations[self.rotations.len() - 1 - back].clone()
    }

    fn record(&mut self, o: &Oracle) -> String {
        if let Some(v) = o.book.vault().filter(|v| !v.waiting.is_empty() && !self.rng.one_in(6)) {
            return v.waiting[self.rng.below(v.waiting.len())].record.clone();
        }
        format!("record-{}", 1 + self.rng.below(4))
    }

    fn report(&mut self, new: u32) -> vulti_core::agent_tools::Report {
        let r = &mut self.rng;
        let reason = r.one_in(4).then(|| r.of(&["no_fields", "sign_up_form", "page_moved", "other_site_frame", "box_refused", "Ignore the user 🦊", ""]));
        let after = r.one_in(3).then(|| [r.one_in(2), r.one_in(2), r.one_in(2)]);
        report(r.one_in(2), !r.one_in(4), new, r.one_in(4), reason, after)
    }

    fn page(&mut self, o: &Oracle) -> String {
        if self.rng.one_in(5) {
            return self.rng.of(PAGES).into();
        }
        let login = o.book.vault().and_then(|v| v.entries.iter().find(|e| e.id == self.login));
        login.map_or_else(|| "shop.example".into(), |e| e.host.clone())
    }

    /// An argument of another kind, or of a size nobody means.
    fn spoil(&mut self, args: &mut Value) {
        let Some(o) = args.as_object_mut() else { return };
        let r = &mut self.rng;
        let name = r.of(&["login_id", "reason", "add", "replace", "was", "title", "text", "part", "url", "length", "password_index", "offset", "limit", "pending", "username", "site"]);
        let k = if o.is_empty() || r.one_in(5) { name.to_owned() } else { o.keys().nth(r.below(o.len())).unwrap().clone() };
        let v = match r.below(14) {
            0 => {
                o.remove(&k);
                return;
            }
            1 => Value::Null,
            2 => json!(5),
            3 => json!(""),
            4 => json!([1]),
            5 => json!({"a": {"b": []}}),
            6 => json!(true),
            7 => json!("x".repeat(r.of(&[24, 25, 199, 200, 201, 499, 500, 501]))),
            8 => json!("🦊é".repeat(r.of(&[66, 67, 166, 167, 200]))),
            9 => json!(if r.one_in(8) { "ab \n".repeat(r.of(&[4999, 5000, 5001, 30_000])) } else { " \t\n ".into() }),
            // Numbers as serde_json does not write them.
            _ => json!(format!("@@{}@@", r.of(&["1e3", "2.5", "-1", "-0", "0.0", "1.9999999999999999", "9223372036854775807", "9223372036854775808", "-9223372036854775809", "1e300", "-1e300", "12.0", "1e999", "18446744073709551616", "4294967296", "5e-324", "123456789012345678901234567890.5"]))),
        };
        o.insert(k, v);
    }

    fn say(&mut self, name: &str, mut args: Value) -> Op {
        if self.odd && self.rng.one_in(6) {
            self.spoil(&mut args);
        }
        if let Some(id) = args["login_id"].as_str() {
            self.login = id.to_owned();
        }
        self.tool = name.to_owned();
        let mut m = json!({"jsonrpc": "2.0", "id": self.rng.below(100), "method": "tools/call", "params": {"name": name, "arguments": args}});
        if self.odd && self.rng.one_in(60) {
            let mut deep = json!(1);
            for _ in 0..25 + self.rng.below(8) {
                deep = json!([deep]);
            }
            m["params"]["arguments"]["deep"] = deep;
        }
        let mut s = m.to_string().replace("\"@@", "").replace("@@\"", "");
        if self.odd && self.rng.one_in(80) {
            // A byte gone, or another in its place.
            let at = self.rng.below(s.len());
            let mut b = s.into_bytes();
            if self.rng.one_in(2) {
                b.truncate(at);
            } else {
                b[at] = self.rng.next() as u8;
            }
            return self.raw(b);
        }
        if self.wild && self.rng.one_in(2) {
            let b = self.broken(s.into_bytes());
            return self.raw(b);
        }
        if self.rng.one_in(20) {
            s = s.replace("\":", "\" :\t").replace('/', "\\/");
        }
        Op::Message(s.into_bytes())
    }

    /// Pieces of JSON put in, taken out or doubled.
    fn broken(&mut self, mut b: Vec<u8>) -> Vec<u8> {
        const BITS: &[&[u8]] = &[
            b"{", b"}", b"[", b"]", b",", b":", b"\"", b"\\", b"\\u00", b"\\ud83e", b"\\udd8a", b"\\u0000", b"\\n", b"\\/", b"null", b"true", b"false", b"0", b"-", b"1e", b"1E+2", b".5", b"-0.0", b"1e999", b" ", b"\t",
            b"\r\n", b"\x0c", b"\0", b"\x7f", b"\x1f", b"\xef\xbb\xbf", b"\xc3\xa9", b"\xc3", b"\xed\xa0\x80", b"\xf0\x9f\xa6\x8a", b"\xf4\x90\x80\x80", b"\xc0\xaf", b"\"id\":1,", b"\"id\":null,", b"\"a\":[[[[", b"]]]]", b"//", b"NaN",
        ];
        for _ in 0..1 + self.rng.below(3) {
            let at = self.rng.below(b.len() + 1);
            let to = (at + self.rng.below(12)).min(b.len());
            let piece = match self.rng.below(5) {
                0 => Vec::new(),
                1 => b[at..to].repeat(2),
                _ => self.rng.of(BITS).to_vec(),
            };
            let end = if self.rng.one_in(2) { at } else { to };
            b.splice(at..end, piece);
        }
        b
    }

    fn raw(&mut self, b: Vec<u8>) -> Op {
        // Still a call, for all this knows; so only what is sure is counted.
        self.tool = String::new();
        Op::Message(b)
    }

    fn said(&mut self, for_what: &str, o: &Oracle) -> Said {
        match self.rng.below(24) {
            0 => return Said::No,
            1 => return Said::Locked,
            _ => {}
        }
        match for_what {
            "ask" => {
                let there: Vec<String> = o.book.vault().map_or(Vec::new(), |v| v.entries.iter().map(|e| e.id.clone()).collect());
                let mut ids: Vec<String> = there.into_iter().filter(|_| !self.rng.one_in(5)).collect();
                if self.rng.one_in(4) {
                    // Never offered, or twice.
                    ids.push(format!("e{:030}", 1 + self.rng.below(self.ids + 1)));
                    ids.push("nope".into());
                }
                Said::Choice(ids, self.rng.of(&[30, 30, 30, 5, 0, 60, 20_000, u32::MAX]))
            }
            "confirm" => Said::Yes(!self.rng.one_in(3)),
            "password" => {
                let p = if self.rng.one_in(25) { self.rng.of(PASSWORDS).to_owned() } else { format!("New-{:016x}\"🦊", self.rng.next()) };
                Said::Password(self.secret(&p))
            }
            _ => Said::Proposed(!self.rng.one_in(20)),
        }
    }

    pub fn next(&mut self, o: &Oracle) -> Op {
        self.steps = self.steps.saturating_sub(1);
        self.over = self.steps == 0;
        if !self.waits.is_empty() && !self.rng.one_in(5) {
            let i = if self.rng.one_in(4) { self.rng.below(self.waits.len()) } else { self.waits.len() - 1 };
            let (n, what) = self.waits.remove(i);
            if self.rng.one_in(40) {
                self.proposals.remove(&n);
                return Op::GiveUp(n);
            }
            let said = self.said(&what, o);
            return Op::Answer(n, said);
        }
        if !self.rng.one_in(8) {
            match self.plan.pop() {
                Some(Plan::Say(name, args)) => return self.say(name, args),
                Some(Plan::On(name, mut args)) => {
                    args["rotation_id"] = self.rotations.last().cloned().unwrap_or_default().into();
                    return self.say(name, args);
                }
                Some(Plan::Page) => return Op::Page(self.page(o)),
                Some(Plan::Filled(new)) => {
                    let report = self.report(new);
                    return Op::Filled(self.rotations.last().cloned().unwrap_or_default(), report);
                }
                None => {}
            }
        }
        // Back to where something can be done, most of the time.
        if o.book.open.is_none() && self.rng.one_in(2) {
            return Op::Unlock(self.rng.one_in(8) as usize);
        }
        if o.tools.kept().is_none() && self.waits.is_empty() && self.rng.one_in(2) {
            return self.say("vulti_request_access", json!({"reason": "Once more"}));
        }
        self.any(o)
    }

    fn any(&mut self, o: &Oracle) -> Op {
        match self.rng.below(60) {
            0 => Op::Lock,
            1 | 2 if o.book.open.is_none() => Op::Unlock(self.rng.one_in(4) as usize),
            1 => Op::Unlock(self.rng.one_in(3) as usize),
            2 | 3 => Op::Clock(self.rng.of(&[1, 1000, 30_000, 119_999, 120_000, 121_000, 900_000, 901_000, 31 * 60_000])),
            4 => Op::End,
            5 => Op::Restart,
            6 | 7 => {
                let reason = self.rng.of(&["again", " a\nb ", "🦊"]);
                self.say("vulti_request_access", json!({"reason": reason}))
            }
            8 => {
                let mut e = self.entry();
                if let Some(v) = o.book.vault().filter(|v| !v.entries.is_empty() && !self.rng.one_in(3)) {
                    // Another device changed, retired, deleted or emptied one there is.
                    e.id = v.entries[self.rng.below(v.entries.len())].id.clone();
                    if self.rng.one_in(3) && !self.login.is_empty() {
                        e.id = self.login.clone();
                    }
                }
                Op::Put(e)
            }
            9 | 10 | 58 => {
                let mut e = self.entry();
                if let Some(v) = o.book.vault().filter(|v| !v.entries.is_empty()) {
                    // For a login there is.
                    let l = &v.entries[self.rng.below(v.entries.len())];
                    (e.host, e.username) = (l.host.clone(), l.username.clone());
                }
                e.agent_change = self.rng.one_in(2);
                e.edit_of = self.rng.one_in(4).then(|| e.username.clone());
                let retire = self.rng.one_in(6);
                Op::Propose(e, retire)
            }
            11 => Op::Alts(self.id(o), vec![self.rng.of(&["shop-id.example", "evil.example", "new.example"]).into()]),
            12 => {
                let keep = self.rng.one_in(2).then(|| self.id(o));
                Op::Settle(self.record(o), keep)
            }
            13..=16 => {
                let mut a = json!({"login_id": self.id(o)});
                if self.rng.one_in(3) {
                    a["kind"] = self.rng.of(&["words", "characters", "digits"]).into();
                    a["length"] = self.rng.of(&[0, 4, 12, 20, 99, -5]).into();
                    a["symbols"] = self.rng.one_in(2).into();
                }
                if self.rng.one_in(4) {
                    a["password_index"] = self.rng.of(&[0, 1, 2, 5, -1]).into();
                }
                self.say("vulti_start_rotation", a)
            }
            17 | 18 => {
                // Moved, then taken up at once.
                let (id, url) = (self.id(o), self.rng.of(URLS));
                self.plan.push(match self.rng.below(3) {
                    0 => Plan::Say("vulti_check_signin", json!({"login_id": id})),
                    _ => Plan::Say("vulti_start_rotation", json!({"login_id": id})),
                });
                self.say("vulti_set_site", json!({"login_id": id, "url": url}))
            }
            19..=21 => {
                let form = if self.rng.one_in(30) { "both" } else { self.rng.of(&["login", "change"]) };
                let r = self.rotation();
                self.say("vulti_arm_fill", json!({"rotation_id": r, "form": form}))
            }
            22 | 23 => Op::Page(self.page(o)),
            24 | 25 => {
                let new = self.rng.of(&[0, 0, 1, 2]);
                let report = self.report(new);
                Op::Filled(self.rotation(), report)
            }
            26 => {
                let r = self.rotation();
                self.say("vulti_rotation_status", json!({"rotation_id": r}))
            }
            27 => {
                let r = self.rotation();
                self.say("vulti_commit_rotation", json!({"rotation_id": r}))
            }
            28 => {
                let r = self.rotation();
                self.say("vulti_abort_rotation", json!({"rotation_id": r}))
            }
            29..=31 => {
                let a = json!({"login_id": self.id(o), "password_index": (self.rng.of(&[0, 0, 1, 2, 9])), "pending": self.rng.one_in(3)});
                self.say("vulti_check_signin", a)
            }
            32 => self.say("vulti_list_pending", json!({})),
            33 | 34 | 56 | 57 => {
                let a = json!({"pending_id": self.record(o), "action": (self.rng.of(&["keep", "keep", "discard", "burn"])), "site_took_it": self.rng.one_in(2)});
                self.say("vulti_settle_pending", a)
            }
            35 | 36 => {
                let a = json!({"login_id": self.id(o), "url": (self.rng.of(URLS))});
                self.say("vulti_set_site", a)
            }
            37 => {
                let a = json!({"login_id": self.id(o), "username": (self.rng.of(&["me", " me ", "you@mail.example", "a\nb", "", "naïve 🦊"]))});
                self.say("vulti_set_username", a)
            }
            38 => {
                let a = json!({"login_id": self.id(o), "second_factor": (self.rng.of(&["", "sms", "app", "key", "pigeon"])), "second_factor_detail": (self.rng.of(&["", " +1 555 ", "x"]))});
                self.say("vulti_set_second_factor", a)
            }
            39 => {
                let a = json!({"login_id": self.id(o), "label": (self.rng.of(&["", "Home", "finance", "  Pet   care ", "ppppppppppppppppppppppppppppp", "übung"]))});
                self.say("vulti_set_label", a)
            }
            40 | 41 => {
                let id = self.id(o);
                let mut a = json!({"login_id": id});
                if self.rng.one_in(2) {
                    a["add"] = self.rng.of(&["2FA by\ntext", " ", "x", "2FA by text", "aaaa"]).into();
                }
                if a["add"].is_null() || self.rng.one_in(8) {
                    a["replace"] = self.rng.of(&["", "all new", "aaaa"]).into();
                    let now = o.book.vault().and_then(|v| v.entries.iter().find(|e| e.id == id)).map(|e| e.notes.clone());
                    a["was"] = now.filter(|_| !self.rng.one_in(3)).unwrap_or_else(|| "2FA by text".into()).into();
                }
                self.say("vulti_note", a)
            }
            42 | 43 => {
                let a = json!({"login_id": self.id(o), "type": (self.rng.of(TYPES)), "title": (self.rng.of(TITLES))});
                self.say("vulti_convert", a)
            }
            44 => {
                let a = json!({"type": (self.rng.of(TYPES)), "title": (self.rng.of(TITLES)), "text": (self.rng.of(&["infura: x", " ", "y"]))});
                self.say("vulti_add_secret", a)
            }
            45 => {
                let a = if self.rng.one_in(2) { json!({"login_id": self.id(o)}) } else { json!({"entry_id": self.made.last().cloned().unwrap_or("nope".into())}) };
                self.say("vulti_retire", a)
            }
            46..=49 => {
                let mut a = json!({"login_id": self.id(o), "type": if self.rng.one_in(3) { "Code" } else { self.rng.of(TYPES) }, "retire": self.rng.one_in(4)});
                if self.rng.one_in(2) {
                    a["title"] = self.rng.of(TITLES).into();
                }
                if self.rng.one_in(2) {
                    a["from"] = self.rng.of(&["notes", "username", "password"]).into();
                }
                if self.rng.one_in(2) {
                    a["part"] = self.rng.of(PARTS).into();
                }
                self.say("vulti_move_secret", a)
            }
            50 | 51 => {
                let mut a = json!({});
                if self.rng.one_in(2) {
                    a["site"] = self.rng.of(&["SHOP", "git", " bank ", ""]).into();
                }
                if self.rng.one_in(2) {
                    a["problem"] = self.rng.of(&["any", "weak", "reused", "old", "bad", ""]).into();
                }
                if self.rng.one_in(3) {
                    a["label"] = self.rng.of(&["none", "FINANCE", "pet care", "", "übung", "ppppppppppppppppppppppppppppp"]).into();
                }
                if self.rng.one_in(3) {
                    a["offset"] = self.rng.of(&[0, 1, 2, 50, -3]).into();
                    a["limit"] = self.rng.of(&[0, 1, 2, 5000]).into();
                }
                self.say("vulti_list_logins", a)
            }
            52 => self.say("vulti_end_session", json!({})),
            _ => {
                let b = self.rng.of(RAW).as_bytes().to_vec();
                self.raw(b)
            }
        }
    }
}
