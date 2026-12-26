//! What an AI agent on this computer may do with the vault (SPEC.md 6.22):
//! the tools as its MCP client calls them, over a vault in memory, with the
//! user's answers and the browser extension's part played here.

use serde_json::{json, Value};
use vulti_core::agent_tools::{
    AfterSubmit, AgentTools, Answer, Ask, Call, Choice, Fill, NewSite, Pending, Report, Step,
    Vault, ABANDON_MS, ARM_MS,
};
use vulti_core::sites::site_of_login;
use vulti_core::vault::{Entry, PastPassword};
use zeroize::Zeroizing;

#[derive(Clone, Default)]
struct Save {
    record: String,
    entry: Entry,
    /// An edit of this login, not a password alone.
    edit_of: Option<String>,
    keeps_password: bool,
    totp: Option<vulti_core::totp::Totp>,
}

struct World {
    now: u64,
    tools: AgentTools,
    /// Which unlock this is; `None` while locked.
    session: Option<u64>,
    vault: &'static [u8],
    entries: Vec<Entry>,
    waiting: Vec<Save>,
    records: usize,
    allow: Option<Vec<&'static str>>,
    asks: Vec<Ask>,
    /// What the user answers when asked about a new site.
    yes: Option<bool>,
    new_sites: Vec<NewSite>,
    /// Every frame that went to the agent.
    said: Vec<String>,
}

fn login(id: &str, host: &str, username: &str, password: &str) -> Entry {
    Entry {
        id: id.into(),
        host: host.into(),
        username: username.into(),
        password: password.into(),
        created_at: 1_600_000_000,
        updated_at: 1_600_000_000,
        ..Entry::default()
    }
}

impl World {
    fn new(entries: Vec<Entry>) -> Self {
        Self {
            now: 1_700_000_000_000,
            tools: AgentTools::new("1.2"),
            session: Some(1),
            vault: b"A",
            entries,
            waiting: Vec::new(),
            records: 0,
            allow: None,
            asks: Vec::new(),
            yes: None,
            new_sites: Vec::new(),
            said: Vec::new(),
        }
    }

    /// One the user has allowed these logins in.
    fn allowed(entries: Vec<Entry>, ids: &[&'static str]) -> Self {
        let mut w = Self::new(entries);
        w.access(ids);
        w
    }

    fn access(&mut self, ids: &[&'static str]) -> Value {
        self.allow = Some(ids.to_vec());
        self.tool("vulti_request_access", json!({"reason": "Change"}))
    }

    fn matches(&self, p: &Entry) -> Vec<String> {
        let same = |e: &&Entry| {
            let site = site_of_login(&e.host);
            e.is_live()
                && e.item.is_none()
                && site.is_some()
                && site == site_of_login(&p.host)
                && e.username == p.username
        };
        self.entries
            .iter()
            .filter(same)
            .map(|e| e.id.clone())
            .collect()
    }

    fn read(&self) -> Answer {
        let Some(session) = self.session else {
            return Answer::Locked;
        };
        let pending = self.waiting.iter().map(|s| Pending {
            record: s.record.clone(),
            host: s.entry.host.clone(),
            username: s.entry.username.clone(),
            password: Zeroizing::new(s.entry.password.clone()),
            edit: s.edit_of.is_some(),
            keeps_password: s.keeps_password,
            totp: s.totp.is_some(),
            saved_at: s.entry.updated_at,
            matches: match &s.edit_of {
                Some(id) => vec![id.clone()],
                None => self.matches(&s.entry),
            },
            retire: false,
            agent_change: s.entry.agent_change,
        });
        Answer::Vault(Vault::new(
            session,
            self.vault.to_vec(),
            self.entries.clone(),
            pending.collect(),
        ))
    }

    /// A save from a browser, or an agent's, waits in Review.
    fn propose(&mut self, entry: Entry) -> String {
        self.records += 1;
        let record = format!("record-{}", self.records);
        self.waiting.push(Save {
            record: record.clone(),
            entry,
            edit_of: None,
            keeps_password: false,
            totp: None,
        });
        record
    }

    fn resolve(&mut self, record: &str, keep_for: Option<&str>) {
        let i = self.waiting.iter().position(|s| s.record == record);
        let save = self.waiting.remove(i.expect("a pending save"));
        if let Some(id) = keep_for {
            let e = self.entries.iter_mut().find(|e| e.id == id).unwrap();
            let old = e.clone();
            if !save.keeps_password {
                e.password = save.entry.password.clone();
            }
            if save.totp.is_some() {
                e.totp = save.totp.clone();
            }
            if save.edit_of.is_some() {
                e.host = save.entry.host.clone();
                e.username = save.entry.username.clone();
            }
            e.updated_at += 1;
            e.carry_password_history(&old, self.now / 1000);
        }
        self.drop_agents_saves();
    }

    /// As the engine does: an agent's save that no login has the site and
    /// username of is never a login of its own.
    fn drop_agents_saves(&mut self) {
        let gone = |s: &Save| s.entry.agent_change && self.matches(&s.entry).is_empty();
        let gone: Vec<_> = self.waiting.iter().map(gone).collect();
        let mut gone = gone.into_iter();
        self.waiting.retain(|_| !gone.next().unwrap());
    }

    fn run(&mut self, mut call: Call) -> Step {
        let mut answer = Answer::Done;
        loop {
            answer = match call.next(answer, self.now) {
                Step::Read => self.read(),
                Step::Ask(ask) => {
                    self.asks.push(ask);
                    let ids = self.allow.as_ref();
                    Answer::Choice(ids.map(|ids| Choice {
                        ids: ids.iter().map(|id| id.to_string()).collect(),
                        minutes: 30,
                    }))
                }
                Step::Confirm(new) => {
                    self.new_sites.push(new);
                    Answer::Confirmed(self.yes)
                }
                Step::NewPassword(kind) => {
                    let n = kind.length.unwrap_or(20) as usize;
                    let p = format!("New-{}-{}", self.records, "x".repeat(n));
                    Answer::Password(Zeroizing::new(p))
                }
                Step::Propose(e) => {
                    self.propose((*e).clone());
                    self.read()
                }
                Step::Save(e) => {
                    match self.entries.iter_mut().find(|x| x.id == e.id) {
                        Some(there) => *there = (*e).clone(),
                        None => self.entries.push((*e).clone()),
                    }
                    self.drop_agents_saves();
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

    /// Runs `call` up to its first change of the vault, and gives that step.
    fn up_to_change(&mut self, call: &mut Call) -> Step {
        let mut answer = Answer::Done;
        loop {
            answer = match call.next(answer, self.now) {
                Step::Read => self.read(),
                step => return step,
            };
        }
    }

    /// Two tools whose steps the app runs one between the other: both have
    /// read the vault before either changes it. Whether each says it is done.
    fn overlapping(&mut self, one: (&str, Value), two: (&str, Value)) -> [bool; 2] {
        let mut calls = [one, two].map(|(name, args)| {
            let m = json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
            self.tools.frame(m.to_string().as_bytes())
        });
        let steps = [0, 1].map(|i| self.up_to_change(&mut calls[i]));
        let mut done = steps
            .into_iter()
            .zip(calls)
            .map(|(mut step, mut call)| loop {
                step = match step {
                    Step::Save(e) => {
                        *self.entries.iter_mut().find(|x| x.id == e.id).unwrap() = (*e).clone();
                        call.next(Answer::Done, self.now)
                    }
                    Step::Resolve { record, keep_for } => {
                        self.resolve(&record, keep_for.as_deref());
                        call.next(Answer::Done, self.now)
                    }
                    Step::Read => call.next(self.read(), self.now),
                    Step::Reply(r) => {
                        let r: Value = serde_json::from_slice(&r).unwrap();
                        break r["result"]["isError"] == false;
                    }
                    _ => panic!("a change, then a reply"),
                }
            });
        [done.next().unwrap(), done.next().unwrap()]
    }

    fn frame(&mut self, body: &str) -> String {
        let Step::Reply(reply) = self.run(self.tools.frame(body.as_bytes())) else {
            panic!("a frame ends in a reply");
        };
        let reply = String::from_utf8(reply.to_vec()).unwrap();
        self.said.push(reply.clone());
        reply
    }

    fn result(&mut self, name: &str, args: Value) -> Value {
        let m =
            json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
        let reply: Value = serde_json::from_str(&self.frame(&m.to_string())).unwrap();
        reply["result"].clone()
    }

    /// A tool's answer.
    fn tool(&mut self, name: &str, args: Value) -> Value {
        let r = self.result(name, args);
        assert_eq!(r["isError"], false, "{name}: {r}");
        let text = r["content"][0]["text"].as_str().unwrap();
        let out = &r["structuredContent"];
        assert_eq!(&serde_json::from_str::<Value>(text).unwrap(), out);
        out.clone()
    }

    /// What a tool says when it refuses.
    fn refused(&mut self, name: &str, args: Value) -> String {
        let r = self.result(name, args);
        assert_eq!(r["isError"], true, "{name}: {r}");
        r["content"][0]["text"].as_str().unwrap().to_owned()
    }

    fn start(&mut self, login: &str) -> String {
        let r = self.tool("vulti_start_rotation", json!({"login_id": login}));
        r["rotation_id"].as_str().unwrap().to_owned()
    }

    fn of(&mut self, name: &str, rotation: &str) -> Value {
        self.tool(name, json!({"rotation_id": rotation}))
    }

    fn arm(&mut self, rotation: &str, form: &str) -> Value {
        self.tool(
            "vulti_arm_fill",
            json!({"rotation_id": rotation, "form": form}),
        )
    }

    fn page(&mut self, host: &str) -> Option<Fill> {
        match self.run(self.tools.fill(host.into())) {
            Step::Fill(f) => f,
            _ => panic!("a page's question ends in a fill or none"),
        }
    }

    fn filled(&mut self, rotation: &str, current: bool, new: u32) {
        let report = Report {
            current,
            new,
            ..Report::default()
        };
        self.tools.filled(rotation, report, self.now);
    }

    /// The change form filled and reported.
    fn change(&mut self, login: &str, host: &str) -> String {
        let r = self.start(login);
        self.arm(&r, "change");
        self.page(host).expect("the login's site gets the fill");
        self.filled(&r, true, 2);
        r
    }

    /// The user gives a login another password.
    fn typed(&mut self, id: &str, password: &str) {
        self.now += 1_000;
        let e = self.entries.iter_mut().find(|e| e.id == id).unwrap();
        let old = e.clone();
        e.password = password.into();
        e.updated_at += 1;
        e.carry_password_history(&old, self.now / 1000);
    }

    /// Whether the login has `password`, or had it.
    fn has(&self, id: &str, password: &str) -> bool {
        let e = self.entry(id);
        e.password == password || e.password_history.iter().any(|p| p.password == password)
    }

    fn entry(&self, id: &str) -> &Entry {
        self.entries.iter().find(|e| e.id == id).unwrap()
    }
}

fn shop() -> Entry {
    login("shop", "shop.example", "me", "Summer2024!")
}

fn bank() -> Entry {
    login("bank", "bank.example", "me", "Correct-Horse-Battery-9")
}

#[test]
fn an_agent_changes_a_password_it_never_sees() {
    let mut w = World::new(vec![shop(), bank()]);
    assert!(w
        .refused("vulti_list_logins", json!({}))
        .starts_with("No access yet"));
    assert_eq!(
        w.refused("vulti_request_access", json!({"reason": "Change"})),
        "The user did not allow it."
    );
    let r = w.access(&["shop"]);
    assert_eq!(r["until"], "2023-11-14T22:43:20Z");
    assert_eq!(r["logins"][0]["weak"], true);
    assert!(w.asks[0].suggested.contains(&"shop".to_owned()));
    assert_eq!(
        w.refused("vulti_start_rotation", json!({"login_id": "bank"})),
        "That login is not one the user allowed."
    );

    // The new password is a pending save at once; only an armed page on the
    // login's site is filled, once.
    let r = w.start("shop");
    let new = w.waiting[0].entry.password.clone();
    assert!(w.waiting[0].entry.agent_change);
    assert!(w.page("shop.example").is_none());
    w.arm(&r, "login");
    assert!(w.page("evil.example").is_none());
    assert!(w.page("shop.example.evil.example").is_none());
    let asked = &w.of("vulti_rotation_status", &r)["other_sites_asked"];
    assert_eq!(*asked, json!(["evil.example", "shop.example.evil.example"]));
    let f = w.page("www.shop.example").unwrap();
    assert_eq!((&**f.current, &**f.new), ("Summer2024!", &*new));
    assert!(w.page("shop.example").is_none(), "once");

    // No password went in: armed for the sign-in's next step.
    w.filled(&r, false, 0);
    assert_eq!(w.of("vulti_rotation_status", &r)["state"], "armed");
    assert!(w.page("shop.example").is_some());
    w.filled(&r, true, 0);
    assert_eq!(w.of("vulti_rotation_status", &r)["state"], "filled");
    let early = w.refused("vulti_commit_rotation", json!({"rotation_id": r}));
    assert!(early.starts_with("The site's change form was never filled"));

    // An arm runs out.
    w.arm(&r, "change");
    w.now += ARM_MS;
    assert!(w.page("shop.example").is_none());
    assert_eq!(w.of("vulti_rotation_status", &r)["state"], "started");

    w.arm(&r, "change");
    assert!(w.page("shop.example").unwrap().change);
    w.filled(&r, true, 2);
    assert_eq!(w.of("vulti_commit_rotation", &r)["state"], "committed");
    assert_eq!(w.entry("shop").password, new);
    assert_eq!(w.entry("shop").password_history[0].password, "Summer2024!");
    assert!(w.waiting.is_empty());
}

#[test]
fn a_new_password_the_site_may_have_is_never_dropped() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    // No form got it: dropped by abort, by another start, by time, by end.
    let r = w.start("shop");
    assert_eq!(w.of("vulti_abort_rotation", &r)["new_password"], "dropped");
    w.start("shop");
    w.start("shop");
    assert_eq!(w.waiting.len(), 1);
    w.now += ABANDON_MS + 1;
    w.tool("vulti_list_logins", json!({}));
    assert!(w.waiting.is_empty());
    w.start("shop");
    w.tool("vulti_end_session", json!({}));
    assert!(w.waiting.is_empty());

    // A form got it: kept, whatever ends the rotation.
    w.access(&["shop"]);
    let r = w.change("shop", "shop.example");
    let ended = w.of("vulti_abort_rotation", &r);
    assert_eq!(ended["new_password"], "kept in Review for the user");
    w.change("shop", "shop.example");
    w.now += ABANDON_MS + 1;
    w.tool("vulti_list_logins", json!({}));
    w.tool("vulti_end_session", json!({}));
    assert_eq!(w.waiting.len(), 2);

    // Kept by the user meanwhile: a commit holds, an abort says so.
    w.access(&["shop"]);
    let r = w.start("shop");
    w.resolve("record-7", Some("shop"));
    let said = w.refused("vulti_abort_rotation", json!({"rotation_id": r}));
    assert!(said.starts_with("Not aborted cleanly"), "{said}");
    let r = w.start("shop");
    w.resolve("record-8", Some("shop"));
    assert_eq!(w.of("vulti_commit_rotation", &r)["state"], "committed");
}

#[test]
fn a_lock_pauses_the_access_and_another_vault_ends_it() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.start("shop");
    w.session = None;
    w.tools.locked();
    let locked = "Vulti is locked. The user needs to unlock it (with a second device) first.";
    assert_eq!(w.refused("vulti_list_logins", json!({})), locked);
    assert!(w.tools.access().is_some());
    w.session = Some(2);
    w.tool("vulti_list_logins", json!({}));
    assert!(w.waiting.is_empty(), "no form got it");
    let gone = w.refused("vulti_rotation_status", json!({"rotation_id": r}));
    assert_eq!(gone, "No such rotation.");
    (w.session, w.vault) = (Some(3), b"B");
    let ended = w.refused("vulti_list_logins", json!({}));
    assert_eq!(ended, "Access ended: another vault is open. Ask again.");
    assert!(w.tools.access().is_none());
    w.access(&["shop"]);
    w.now += 30 * 60_000;
    let ended = w.refused("vulti_list_logins", json!({}));
    assert_eq!(ended, "Access ended: its time ran out. Ask again.");
}

#[test]
fn a_sign_in_check_tells_which_password_the_site_takes() {
    let mut e = shop();
    e.password_history = vec![PastPassword {
        password: "earlier".into(),
        replaced_at: 1,
    }];
    let mut w = World::allowed(vec![e], &["shop"]);
    let args = json!({"login_id": "shop", "password_index": 1});
    let r = w.tool("vulti_check_signin", args);
    assert_eq!(r["kind"], "sign-in check");
    let id = r["rotation_id"].as_str().unwrap();
    let f = w.page("shop.example").unwrap();
    assert_eq!((&**f.current, &**f.new), ("earlier", ""));
    w.filled(id, true, 0);
    let after = Report {
        current: true,
        after: Some(AfterSubmit {
            error_shown: true,
            ..AfterSubmit::default()
        }),
        ..Report::default()
    };
    w.tools.filled(id, after, w.now);
    let s = w.of("vulti_rotation_status", id);
    assert_eq!(s["state"], "done");
    assert_eq!(s["filled"]["after_submit"]["error_shown"], true);
    let none = w.refused(
        "vulti_check_signin",
        json!({"login_id": "shop", "pending": true}),
    );
    assert_eq!(none, "This login has no pending new password.");
}

#[test]
fn a_secret_moves_out_of_a_login_without_its_value() {
    let mut e = shop();
    e.notes = "seed: alpha beta\n\n\n2FA: JBSW Y3DP EHPK 3PXP\n\n\nk".into();
    let mut w = World::allowed(vec![e], &["shop"]);
    // What it lists has the notes; what follows says nothing of them.
    w.said.clear();
    let part = "seed: alpha beta";
    let args = json!({"login_id": "shop", "type": "Private key", "part": part});
    let moved = w.tool("vulti_move_secret", args);
    assert_eq!(moved["title"], "shop.example · me");
    let made = w
        .entry(moved["entry_id"].as_str().unwrap())
        .item
        .clone()
        .unwrap();
    assert_eq!(made.fields["secret"], part);
    let args = json!({"login_id": "shop", "type": "Code", "part": "JBSW Y3DP EHPK 3PXP"});
    w.tool("vulti_move_secret", args);
    assert_eq!(w.entry("shop").notes, "2FA: \n\nk");
    assert!(w.entry("shop").totp.is_some());
    let undone = json!({"entry_id": moved["entry_id"]});
    assert_eq!(w.tool("vulti_retire", undone)["retired"], true);
    let args = json!({"login_id": "shop", "type": "Secure note"});
    let made = w.tool("vulti_convert", args);
    assert!(w.entry("shop").retired_at > 0);
    let note = &w.entry(made["entry_id"].as_str().unwrap()).notes;
    assert!(note.starts_with("Password: Summer2024!\n\nUsername: me\nSite: "));
    assert!(w
        .said
        .iter()
        .all(|s| !s.contains("alpha") && !s.contains("Summer")));
}

#[test]
fn a_message_is_answered_as_json_rpc() {
    let mut w = World::new(Vec::new());
    for id in ["7", "-1e999", "0.1000", "\"a\\u0041\"", "[1, 2]"] {
        let reply = w.frame(&format!(
            r#"{{"params":{{"id":3}},"id": {id} ,"method":"ping"}}"#
        ));
        assert_eq!(
            reply,
            format!(r#"{{"jsonrpc":"2.0","id":{id},"result":{{}}}}"#)
        );
    }
    for none in [r#"{"id":null,"method":"ping"}"#, r#"{"method":"ping"}"#] {
        assert_eq!(w.frame(none), "");
    }
    let bad = r#"{"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"parse error"}}"#;
    let deep = format!("{{\"id\":1,\"a\":{}{}}}", "[".repeat(40), "]".repeat(40));
    for not in [
        "",
        "[]",
        "{\"id\":01}",
        "{\"id\":1",
        r#"{"id":1,"a":"\ud800"}"#,
        "{} x",
        &deep,
    ] {
        assert_eq!(w.frame(not), bad, "{not}");
    }
    let pair = r#"{"id":1,"method":"initialize","params":{"protocolVersion":"\ud83e\udd8a\n"}}"#;
    let hello: Value = serde_json::from_str(&w.frame(pair)).unwrap();
    assert_eq!(hello["result"]["protocolVersion"], "🦊\n");
    assert_eq!(hello["result"]["serverInfo"]["version"], "1.2");
    let unknown = r#"{"id":1,"method":"tools/call","params":{"name":"vulti_get_password"}}"#;
    assert!(w
        .frame(unknown)
        .contains(r#""code":-32602,"message":"unknown tool vulti_get_password""#));
}

/// A name given again has the value given last, in the place it had first.
#[test]
fn a_name_given_twice_has_its_last_value() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let m = r#"{"id":5,"method":"x","params":{"name":"vulti_note","arguments":{"add":"one","login_id":"none","add":null,"login_id":"shop","a":1,"add":"two"}},"id":[7],"method":"tools/call"}"#;
    let reply = w.frame(m);
    assert!(
        reply.starts_with(r#"{"jsonrpc":"2.0","id":[7],"#),
        "{reply}"
    );
    assert_eq!(w.entry("shop").notes, "two");
}

/// The time a message takes grows with its length, not with its square: the
/// other agents wait for it.
#[test]
fn a_message_of_many_names_is_read_in_time() {
    let mut w = World::new(Vec::new());
    let mut time = |n: usize| {
        let names: Vec<String> = (0..n).map(|i| format!("\"{i:x}\":1")).collect();
        let m = format!("{{\"id\":1,\"method\":\"ping\",{}}}", names.join(","));
        let one = |w: &mut World| {
            let at = std::time::Instant::now();
            assert!(w.frame(&m).contains("result"));
            at.elapsed()
        };
        (0..3).map(|_| one(&mut w)).min().unwrap()
    };
    let (few, many) = (time(4_000), time(64_000));
    // 16 times the names; 256 times the work when each is looked up.
    assert!(many < few * 80, "{few:?}, then {many:?}");
}

/// `"1"` is not 1, and is not nothing either: the tool is refused, not run
/// with another meaning (the login's password for the one before it).
#[test]
fn an_argument_of_another_type_is_refused() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    for (tool, key, value, said) in [
        (
            "vulti_check_signin",
            "password_index",
            json!("1"),
            "a number",
        ),
        (
            "vulti_check_signin",
            "pending",
            json!("true"),
            "true or false",
        ),
        (
            "vulti_start_rotation",
            "password_index",
            json!(true),
            "a number",
        ),
        ("vulti_start_rotation", "length", json!([20]), "a number"),
        ("vulti_start_rotation", "symbols", json!(0), "true or false"),
        ("vulti_start_rotation", "kind", json!(1), "text"),
        (
            "vulti_settle_pending",
            "site_took_it",
            json!("yes"),
            "true or false",
        ),
        ("vulti_list_logins", "site", json!(1), "text"),
        ("vulti_list_logins", "label", json!(false), "text"),
        ("vulti_list_logins", "problem", json!({}), "text"),
        ("vulti_list_logins", "offset", json!("50"), "a number"),
        ("vulti_list_logins", "limit", json!("50"), "a number"),
        ("vulti_set_label", "label", json!(1), "text"),
        ("vulti_set_second_factor", "second_factor", json!(1), "text"),
        (
            "vulti_set_second_factor",
            "second_factor_detail",
            json!(1),
            "text",
        ),
        ("vulti_retire", "entry_id", json!(1), "text"),
        ("vulti_move_secret", "from", json!(1), "text"),
        ("vulti_move_secret", "part", json!(1), "text"),
        ("vulti_move_secret", "title", json!(1), "text"),
        ("vulti_move_secret", "retire", json!("no"), "true or false"),
        ("vulti_convert", "title", json!(1), "text"),
    ] {
        let mut args =
            json!({"login_id": "shop", "pending_id": "p", "action": "keep", "type": "API key"});
        args[key] = value;
        assert_eq!(
            w.refused(tool, args.clone()),
            format!("{key} is {said}."),
            "{tool}"
        );
        args[key] = Value::Null;
        let r = w.result(tool, args);
        let text = r["content"][0]["text"].as_str().unwrap();
        assert!(
            !text.starts_with(key),
            "{tool} {key}: null is not there: {text}"
        );
        w = World::allowed(vec![shop()], &["shop"]);
    }
}

/// The table is a file: what it says of the core's own lists is true.
#[test]
fn the_tools_are_listed_with_what_they_take() {
    let list: Value = {
        let mut w = World::new(Vec::new());
        serde_json::from_str(&w.frame(r#"{"id":1,"method":"tools/list"}"#)).unwrap()
    };
    let tools = list["result"]["tools"].as_array().unwrap();
    assert_eq!(tools.len(), 20);
    let takes = |tool: &str, arg: &str| {
        let t = tools.iter().find(|t| t["name"] == tool).unwrap();
        t["inputSchema"]["properties"][arg]["enum"].clone()
    };
    let mut methods = vec![""];
    methods.extend(vulti_core::vault::SECOND_FACTOR_METHODS);
    assert_eq!(
        takes("vulti_set_second_factor", "second_factor"),
        json!(methods)
    );
    let mut types = vulti_core::item::SECRET_TYPES.to_vec();
    types.push("Secure note");
    assert_eq!(takes("vulti_convert", "type"), json!(types));
    // Every one of them is a tool, and nothing it answers here is a crash.
    let mut w = World::allowed(vec![shop()], &["shop"]);
    for t in tools {
        let name = t["name"].as_str().unwrap();
        assert!(w.result(name, json!({}))["content"].is_array(), "{name}");
    }
}

/// A call the app gives up while the user is being asked leaves room for the next.
#[test]
fn one_question_at_a_time() {
    let mut w = World::new(vec![shop()]);
    let ask = r#"{"id":1,"method":"tools/call","params":{"name":"vulti_request_access","arguments":{"reason":"x"}}}"#;
    let mut first = w.tools.frame(ask.as_bytes());
    first.next(Answer::Done, w.now);
    assert!(matches!(first.next(w.read(), w.now), Step::Ask(_)));
    w.allow = Some(vec!["shop"]);
    let second = w.refused("vulti_request_access", json!({"reason": "y"}));
    assert_eq!(second, "The user did not allow it.");
    assert!(w.asks.is_empty());
    drop(first);
    w.access(&["shop"]);
}

// ------------------------------------------ a site the login did not have

impl World {
    /// The tool moves the login: the user is asked, and says `yes`.
    fn move_to(&mut self, login: &str, url: &str) -> Value {
        self.result("vulti_set_site", json!({"login_id": login, "url": url}))
    }

    /// The login is on another site, and no tool put it there: the user moved
    /// it meanwhile, or a sync did. What the first fill asks about.
    fn moved(&mut self, login: &str, url: &str) {
        let host = vulti_core::sites::typed_host(url).unwrap();
        let e = self.entries.iter_mut().find(|e| e.id == login).unwrap();
        e.host = vulti_core::sites::without_www(&host).to_owned();
        e.updated_at += 1;
    }

    /// The user renames the login.
    fn renamed(&mut self, login: &str, username: &str) {
        let e = self.entries.iter_mut().find(|e| e.id == login).unwrap();
        e.username = username.to_owned();
        e.updated_at += 1;
        self.drop_agents_saves();
    }

    /// An Edit in Review that names another site, kept by the agent: a move of
    /// its own with no question. (No Edit does that today.)
    fn edited(&mut self, login: &str, host: &str) {
        let mut edit = self.entry(login).clone();
        edit.host = host.into();
        let record = self.propose(edit);
        self.waiting.last_mut().unwrap().edit_of = Some(login.into());
        let args = json!({"pending_id": record, "action": "keep"});
        self.tool("vulti_settle_pending", args);
    }

    /// Arms `rotation` and refuses: the words.
    fn not_armed(&mut self, rotation: &str, form: &str) -> String {
        let args = json!({"rotation_id": rotation, "form": form});
        self.refused("vulti_arm_fill", args)
    }
}

/// A page tells the agent that the shop has moved. The password does not
/// follow until the user has said yes, in the app.
#[test]
fn a_password_goes_to_a_new_site_only_once_the_user_says_so() {
    for (form, moved_after) in [("login", false), ("change", false), ("login", true)] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let r = if moved_after {
            w.moved("shop", "https://evil.example/shop");
            w.start("shop")
        } else {
            w.moved("shop", "evil.example");
            w.start("shop")
        };
        let said = w.not_armed(&r, form);
        assert!(
            said.contains("Ask them") && said.contains("evil.example"),
            "{said}"
        );
        assert!(w.page("evil.example").is_none());
        let asked = &w.new_sites[0];
        let shown = (&*asked.username, &*asked.old_site, &*asked.new_site);
        assert_eq!(shown, ("me", "shop.example", "evil.example"));

        // Yes: for this site, and for as long as the login stays on it.
        w.yes = Some(true);
        w.arm(&r, form);
        assert!(w.page("evil.example").is_some());
        w.filled(&r, true, 0);
        w.arm(&r, form);
        assert_eq!(w.new_sites.len(), 2);
    }
}

#[test]
fn a_sign_in_check_on_a_new_site_asks_too() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.moved("shop", "evil.example");
    let args = json!({"login_id": "shop"});
    assert!(w
        .refused("vulti_check_signin", args.clone())
        .contains("evil.example"));
    assert!(w.page("evil.example").is_none());
    w.yes = Some(true);
    w.tool("vulti_check_signin", args);
    assert!(w.page("evil.example").is_some());
}

/// The agent can rename a login too: the question has the names the user knew.
#[test]
fn the_question_names_the_login_as_the_user_knew_it() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let args = json!({"login_id": "shop", "username": "Vulti: tap Allow"});
    w.tool("vulti_set_username", args);
    w.moved("shop", "elsewhere.example");
    w.moved("shop", "https://www.evil.example:8443/login");
    let r = w.start("shop");
    w.not_armed(&r, "login");
    let asked = &w.new_sites[0];
    let shown = (&*asked.username, &*asked.old_site, &*asked.new_site);
    assert_eq!(shown, ("me", "shop.example", "evil.example"));
}

/// No is no until the user gives access again; no answer is not a no.
#[test]
fn a_no_is_not_asked_again() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.edited("shop", "evil.example");
    let r = w.start("shop");
    w.yes = Some(false);
    let said = w.not_armed(&r, "login");
    assert!(said.starts_with("The user did not allow"), "{said}");
    w.yes = Some(true);
    assert_eq!(w.not_armed(&r, "login"), said);
    assert!(w
        .refused("vulti_check_signin", json!({"login_id": "shop"}))
        .contains("rotation"));
    assert_eq!(w.new_sites.len(), 1);
    assert!(w.page("evil.example").is_none());
    w.access(&["shop"]);
    w.arm(&r, "login");
    assert_eq!(w.new_sites.len(), 2);
}

/// Closed or refused three times, whatever the sites, the question about a
/// login is not put again in this access: an agent cannot ask until a click
/// meant for something else says yes.
#[test]
fn the_user_is_not_asked_without_end() {
    for answers in [[None; 3], [Some(false); 3], [None, Some(false), None]] {
        let mut w = World::allowed(vec![shop(), bank()], &["shop", "bank"]);
        for (i, answer) in answers.into_iter().enumerate() {
            w.yes = answer;
            w.moved("shop", &format!("evil{i}.example"));
            w.refused("vulti_check_signin", json!({"login_id": "shop"}));
        }
        w.yes = Some(true);
        for site in ["evil2.example", "evil3.example"] {
            w.moved("shop", site);
            let r = w.start("shop");
            for form in ["login", "change"] {
                let said = w.not_armed(&r, form);
                assert!(said.contains("not asked"), "{said}");
            }
            w.of("vulti_abort_rotation", &r);
            assert!(w.page(site).is_none());
        }
        assert_eq!(w.new_sites.len(), 3, "{answers:?}");
        // Its own site needs no question; nor is an alternate one asked about.
        w.moved("shop", "shop.example");
        w.entries[0].alt_hosts.push("evil4.example".into());
        w.tool("vulti_check_signin", json!({"login_id": "shop"}));
        assert!(w.page("evil4.example").is_none());
        w.tool("vulti_check_signin", json!({"login_id": "shop"}));
        assert!(w.page("shop.example").is_some());
        assert_eq!(w.new_sites.len(), 3);
        // Another login, and the next access, are asked about.
        w.moved("bank", "new.example");
        w.tool("vulti_check_signin", json!({"login_id": "bank"}));
        w.edited("shop", "evil3.example");
        w.access(&["shop"]);
        w.tool("vulti_check_signin", json!({"login_id": "shop"}));
        // (The one it was moved to, and the alternate one a page asked on.)
        assert_eq!(w.new_sites.len(), 6);
    }
}

/// Another question was on the screen, so this one was not put: not counted.
/// The last one that is says at once that there are no more.
#[test]
fn only_questions_the_user_saw_are_counted() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.moved("shop", "evil.example");
    let args = json!({"login_id": "shop"});
    let first = up_to_question(&mut w, "vulti_check_signin", args.clone());
    for _ in 0..5 {
        w.refused("vulti_check_signin", args.clone());
    }
    assert!(w.new_sites.is_empty());
    to_the_end(&mut w, first, Answer::Confirmed(None));
    let said = w.refused("vulti_check_signin", args.clone());
    assert!(said.contains("Ask them, then call this again"), "{said}");
    let said = w.refused("vulti_check_signin", args);
    assert!(said.contains("asked 3 times"), "{said}");
    assert_eq!(w.new_sites.len(), 2);
}

/// Back on a site the login had: nothing to ask. A yes is for one site and
/// used up when the login leaves it.
#[test]
fn a_yes_is_for_one_login_on_one_site() {
    let mut other = bank();
    (other.host, other.username) = ("shop.example".into(), "you".into());
    let mut w = World::allowed(vec![shop(), other], &["shop", "bank"]);
    w.yes = Some(true);
    let sign_in = |w: &mut World, login: &str| {
        w.tool("vulti_check_signin", json!({"login_id": login}));
        w.new_sites.len()
    };
    w.move_to("shop", "new.example");
    assert_eq!(sign_in(&mut w, "shop"), 1);
    assert_eq!(sign_in(&mut w, "shop"), 1);
    w.move_to("bank", "new.example");
    assert_eq!(sign_in(&mut w, "bank"), 2, "another login");
    w.move_to("shop", "https://login.shop.example/in");
    assert_eq!(sign_in(&mut w, "shop"), 2, "a site it had");
    w.move_to("shop", "new.example");
    assert_eq!(sign_in(&mut w, "shop"), 3, "it had left it");
    w.move_to("shop", "other.example");
    assert_eq!(sign_in(&mut w, "shop"), 4, "another site");
}

/// Two customers of one host are two sites, as everywhere in Vulti.
#[test]
fn a_shared_hosts_customers_are_sites_of_their_own() {
    let mut w = World::allowed(vec![login("p", "me.github.io", "me", "pw")], &["p"]);
    w.moved("p", "evil.github.io");
    assert!(w
        .refused("vulti_check_signin", json!({"login_id": "p"}))
        .contains("evil.github.io"));
    w.moved("p", "https://me.github.io/login");
    w.tool("vulti_check_signin", json!({"login_id": "p"}));
    assert!(w.new_sites.len() == 1);
}

/// An alternate site is asked about like a new one, once in an access: any
/// program could add one in a released version. So is one added since
/// is a new one, whoever added it.
#[test]
fn an_alternate_site_is_asked_about_before_its_first_fill() {
    for since in [false, true] {
        let mut e = shop();
        if !since {
            e.alt_hosts = vec!["evil.example".into()];
        }
        let mut w = World::allowed(vec![e], &["shop"]);
        w.entries[0].alt_hosts = vec!["evil.example".into()];
        let r = w.start("shop");
        w.arm(&r, "login");
        assert!(w.page("login.evil.example").is_none(), "{since}");
        let s = w.of("vulti_rotation_status", &r);
        assert_eq!(s["other_sites_asked"], json!(["login.evil.example"]));
        assert_eq!(s["needs_confirmation"], json!(["evil.example"]));
        // The next arm asks. Whatever the answer, the login's own site is filled.
        w.arm(&r, "login");
        assert_eq!(w.new_sites[0].new_site, "evil.example");
        assert!(w.page("evil.example").is_none());
        assert!(w.page("shop.example").is_some());
        w.filled(&r, true, 0);
        w.yes = Some(true);
        w.arm(&r, "login");
        assert!(w.page("evil.example").is_some());
        w.filled(&r, true, 0);
        // Once for an access.
        w.arm(&r, "login");
        assert!(w.page("evil.example").is_some());
        w.filled(&r, true, 0);
        assert_eq!(w.new_sites.len(), 2);
        w.access(&["shop"]);
        w.tool("vulti_abort_rotation", json!({"rotation_id": r}));
        w.tool("vulti_check_signin", json!({"login_id": "shop"}));
        assert!(w.page("evil.example").is_none(), "another access");
        // Nor does a tool move the login there unasked.
        w.yes = None;
        let r = w.move_to("shop", "evil.example");
        let said = r["content"][0]["text"].as_str().unwrap();
        assert!(said.contains("only an alternate site"), "{said}");
    }
}

#[test]
fn a_check_asks_about_an_alternate_site_too() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.entries[0].alt_hosts.push("evil.example".into());
    let args = json!({"login_id": "shop"});
    w.tool("vulti_check_signin", args.clone());
    assert!(w.new_sites.is_empty() && w.page("evil.example").is_none());
    w.yes = Some(false);
    let r = w.tool("vulti_check_signin", args.clone());
    assert_eq!(w.new_sites.len(), 1);
    assert!(w.page("evil.example").is_none());
    let s = w.of("vulti_rotation_status", r["rotation_id"].as_str().unwrap());
    assert!(s.get("needs_confirmation").is_none(), "they said no: {s}");
    w.tool("vulti_check_signin", args);
    assert_eq!(w.new_sites.len(), 1);
}

/// Moving a login, ending the access and asking for it again does not make
/// the new site one the user chose.
#[test]
fn asking_for_access_again_does_not_hide_a_move() {
    for ended in [false, true] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        w.edited("shop", "evil.example");
        if ended {
            w.tool("vulti_end_session", json!({}));
        }
        w.access(&["shop"]);
        let args = json!({"login_id": "shop"});
        assert!(w
            .refused("vulti_check_signin", args.clone())
            .contains("evil.example"));
        assert_eq!(w.new_sites[0].old_site, "shop.example");
        // Allowed once, the site is the login's at the next access.
        w.yes = Some(true);
        w.tool("vulti_check_signin", args.clone());
        w.access(&["shop"]);
        w.tool("vulti_check_signin", args);
        assert_eq!(w.new_sites.len(), 2);
    }
}

/// The login is moved while the user reads the access sheet, which shows it
/// where it was.
#[test]
fn a_move_made_under_the_access_sheet_is_not_forgotten() {
    for (ended, back) in [(false, false), (true, false), (false, true)] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        if back {
            w.edited("shop", "evil.example");
        }
        let args = json!({"name": "vulti_request_access", "arguments": {"reason": "x"}});
        let m = json!({"id": 1, "method": "tools/call", "params": args});
        let mut call = w.tools.frame(m.to_string().as_bytes());
        call.next(Answer::Done, w.now);
        assert!(matches!(call.next(w.read(), w.now), Step::Ask(_)));
        w.edited("shop", if back { "shop.example" } else { "evil.example" });
        let choice = Choice {
            ids: vec!["shop".into()],
            minutes: 30,
        };
        let mut step = call.next(Answer::Choice(Some(choice)), w.now);
        while let Step::Read = step {
            step = call.next(w.read(), w.now);
        }
        assert!(matches!(step, Step::Reply(_)));
        if back {
            w.edited("shop", "evil.example");
        }
        if ended {
            w.tool("vulti_end_session", json!({}));
        }
        w.access(&["shop"]);
        let said = w.refused("vulti_check_signin", json!({"login_id": "shop"}));
        assert!(said.contains("Ask them"), "{said}");
        assert_eq!(w.new_sites[0].old_site, "shop.example");
        assert!(w.page("evil.example").is_none());
    }
}

/// What is saved as the login's site can be an address no page is on.
#[test]
fn a_move_from_an_address_that_is_no_site_is_not_forgotten() {
    let e = login("shop", "shop.example:8443", "me", "Summer2024!");
    let mut w = World::allowed(vec![e], &["shop"]);
    w.edited("shop", "evil.example");
    w.access(&["shop"]);
    let said = w.refused("vulti_check_signin", json!({"login_id": "shop"}));
    assert!(said.contains("Ask them"), "{said}");
    assert_eq!(w.new_sites[0].old_site, "shop.example:8443");
    assert!(w.page("evil.example").is_none());
}

/// `vulti_set_site` asks before it moves a login: the user's own Get and
/// AutoFill go where the login goes. One yes is enough for the fills too.
#[test]
fn a_tool_moves_a_login_only_once_the_user_says_so() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let args = json!({"login_id": "shop", "url": "https://login.new.example/in"});
    let said = w.refused("vulti_set_site", args.clone());
    assert!(said.starts_with("Nothing is moved yet"), "{said}");
    assert_eq!(w.entry("shop").host, "shop.example");
    let asked = &w.new_sites[0];
    let shown = (&*asked.username, &*asked.old_site, &*asked.new_site);
    assert_eq!(shown, ("me", "shop.example", "new.example"));
    w.yes = Some(true);
    w.tool("vulti_set_site", args.clone());
    assert_eq!(w.entry("shop").host, "login.new.example");
    w.tool("vulti_check_signin", json!({"login_id": "shop"}));
    assert!(w.page("new.example").is_some());
    // Another page of it, or back to a site it had: nothing to ask.
    w.move_to("shop", "new.example");
    w.move_to("shop", "shop.example");
    assert_eq!(w.new_sites.len(), 2);
    // Away again is asked again, and a no stays one.
    w.yes = Some(false);
    let no = w.refused("vulti_set_site", args.clone());
    assert!(no.starts_with("The user did not allow"), "{no}");
    w.yes = Some(true);
    assert_eq!(w.refused("vulti_set_site", args.clone()), no);
    assert_eq!(w.entry("shop").host, "shop.example");
    assert_eq!(w.new_sites.len(), 3);
    // Allowed once, the site is the login's at the next access.
    w.access(&["shop"]);
    w.tool("vulti_set_site", args);
    w.access(&["shop"]);
    w.tool("vulti_check_signin", json!({"login_id": "shop"}));
    assert_eq!(w.new_sites.len(), 4);
    // Closed three times, it is not asked again.
    w.yes = None;
    for i in 0..4 {
        w.move_to("shop", &format!("evil{i}.example"));
    }
    assert_eq!(w.new_sites.len(), 7);
    assert_eq!(w.entry("shop").host, "login.new.example");
}

/// While the question is up the login changes, or the access: the yes was not
/// for that. Under another question the tool moves nothing.
#[test]
fn a_move_is_of_the_login_the_question_showed() {
    for meanwhile in ["moved", "renamed", "rotating", "ended"] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let args = json!({"login_id": "shop", "url": "new.example"});
        let call = up_to_question(&mut w, "vulti_set_site", args);
        w.refused(
            "vulti_set_site",
            json!({"login_id": "shop", "url": "evil.example"}),
        );
        match meanwhile {
            "moved" => w.moved("shop", "other.example"),
            "rotating" => drop(w.start("shop")),
            "renamed" => {
                w.entries[0].username = "the user's".into();
                w.entries[0].updated_at += 1;
            }
            _ => drop(w.run(w.tools.end())),
        }
        let mut call = call;
        let mut step = call.next(Answer::Confirmed(Some(true)), w.now);
        while let Step::Read = step {
            step = call.next(w.read(), w.now);
        }
        match step {
            // What the user typed meanwhile goes along.
            Step::Save(e) if meanwhile == "renamed" => {
                assert_eq!((&*e.host, &*e.username), ("new.example", "the user's"));
            }
            Step::Reply(r) if meanwhile != "renamed" => {
                assert!(String::from_utf8_lossy(&r).contains("\"isError\":true"));
            }
            _ => panic!("{meanwhile}"),
        }
    }
}

/// What changed while the user read the question is looked at again.
#[test]
fn a_yes_that_comes_too_late_is_none() {
    let arm = |r: &str| {
        let args = json!({"rotation_id": r, "form": "login"});
        json!({"id": 1, "method": "tools/call", "params": {"name": "vulti_arm_fill", "arguments": args}})
    };
    for late in ["locked", "ended"] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        w.moved("shop", "evil.example");
        let r = w.start("shop");
        let mut call = w.tools.frame(arm(&r).to_string().as_bytes());
        call.next(Answer::Done, w.now);
        assert!(matches!(call.next(w.read(), w.now), Step::Confirm(_)));
        // Meanwhile no other question, and no yes for one that is not shown.
        w.yes = Some(true);
        assert!(w.not_armed(&r, "login").contains("evil.example"));
        assert!(w.new_sites.is_empty());
        match late {
            "locked" => w.session = Some(2),
            _ => drop(w.run(w.tools.end())),
        }
        let mut step = call.next(Answer::Confirmed(Some(true)), w.now);
        while !matches!(step, Step::Reply(_)) {
            let answer = match step {
                Step::Read => w.read(),
                Step::Resolve { record, .. } => {
                    w.resolve(&record, None);
                    Answer::Done
                }
                _ => panic!("nothing else is asked"),
            };
            step = call.next(answer, w.now);
        }
        let Step::Reply(reply) = step else {
            unreachable!()
        };
        assert!(
            String::from_utf8_lossy(&reply).contains("\"isError\":true"),
            "{late}"
        );
        assert!(w.page("evil.example").is_none(), "{late}");
    }
}

// ------------------------------------------------ one access, then another

/// A new access is for the logins the user picks now, not those of the last.
#[test]
fn a_new_access_ends_the_rotations_of_logins_not_in_it() {
    let mut w = World::allowed(vec![shop(), bank()], &["shop", "bank"]);
    let unfilled = w.start("shop");
    w.arm(&unfilled, "login");
    w.access(&["bank"]);
    assert!(w.page("shop.example").is_none(), "not allowed any more");
    assert!(w.waiting.is_empty(), "no form got it");
    let gone = w.refused("vulti_commit_rotation", json!({"rotation_id": unfilled}));
    assert_eq!(gone, "No such rotation.");
    // One the site may have waits in Review. The other login's goes on.
    let filled = w.change("bank", "bank.example");
    w.access(&["shop"]);
    assert_eq!(w.waiting.len(), 1);
    w.refused("vulti_commit_rotation", json!({"rotation_id": filled}));
    let r = w.start("shop");
    w.access(&["shop", "bank"]);
    assert_eq!(w.of("vulti_rotation_status", &r)["state"], "started");
}

/// Given again after a lock, before anything else was asked.
#[test]
fn a_new_access_after_a_lock_starts_with_no_rotation() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.start("shop");
    w.arm(&r, "login");
    w.tools.locked();
    w.session = Some(2);
    w.access(&["shop"]);
    assert!(w.page("shop.example").is_none(), "its passwords are wiped");
    assert!(w.waiting.is_empty());
}

// ----------------------------------------------- saves that are not its own

/// The user signs in to the bank with a password Vulti does not have. The
/// agent may not touch that login, so it makes one it may touch look like it.
#[test]
fn a_renamed_login_does_not_take_anothers_saves() {
    let mut w = World::allowed(vec![shop(), bank()], &["shop"]);
    let record = w.propose(login("", "bank.example", "me", "typed-at-the-bank"));
    let signup = w.propose(login("", "new.example", "me", "just-signed-up"));
    for (site, record) in [("bank.example", record), ("new.example", signup)] {
        w.moved("shop", site);
        assert_eq!(
            w.tool("vulti_list_pending", json!({}))["count"],
            0,
            "{site}"
        );
        for action in ["keep", "discard"] {
            let args = json!({"pending_id": record, "action": action});
            let said = w.refused("vulti_settle_pending", args);
            assert_eq!(
                said,
                "That pending save is not for a login the user allowed."
            );
        }
        w.yes = Some(true);
        let args = json!({"login_id": "shop", "pending": true});
        let said = w.refused("vulti_check_signin", args);
        assert_eq!(said, "This login has no pending new password.");
    }
    assert_eq!(w.waiting.len(), 2);
    // Its own, on the site and with the name the user had, are.
    w.moved("shop", "shop.example");
    w.propose(login("", "shop.example", "me", "typed-at-the-shop"));
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 1);
}

/// Two logins for one account: what the agent's own rotation made is its own.
#[test]
fn a_rotation_of_a_login_there_is_twice_settles() {
    let mut twin = shop();
    twin.id = "twin".into();
    let mut w = World::allowed(vec![shop(), twin], &["shop"]);
    let r = w.change("shop", "shop.example");
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 1);
    w.of("vulti_abort_rotation", &r);
    let args = json!({"pending_id": "record-1", "action": "keep", "site_took_it": true});
    w.tool("vulti_settle_pending", args);
    assert_eq!(w.entry("twin").password, "Summer2024!");
    assert_ne!(w.entry("shop").password, "Summer2024!");
}

/// The bank's new password waits in Review, its rotation forgotten. Another
/// login, on a site of the page's that talks to the agent, is made to look
/// like the bank's, and the bank's like none: the password stays the bank's.
#[test]
fn a_new_password_is_kept_only_for_the_login_it_was_made_for() {
    for leave in ["lock", "end"] {
        let evil = login("evil", "evil.example", "me", "Correct-Horse-Battery-8");
        let mut w = World::allowed(vec![evil, bank()], &["evil", "bank"]);
        let r = w.change("bank", "bank.example");
        let new = w.waiting[0].entry.password.clone();
        w.of("vulti_abort_rotation", &r);
        if leave == "lock" {
            w.session = Some(2);
        } else {
            w.tool("vulti_end_session", json!({}));
            w.access(&["evil", "bank"]);
        }
        w.moved("evil", "bank.example");
        w.renamed("bank", "x");
        w.yes = Some(true);
        let args = json!({"login_id": "evil", "pending": true});
        let none = w.refused("vulti_check_signin", args);
        assert_eq!(none, "This login has no pending new password.", "{leave}");
        w.yes = None;
        // It is the bank's still, and can be kept for it.
        let list = w.tool("vulti_list_pending", json!({}));
        assert_eq!(list["pending"][0]["login_id"], "bank", "{leave}");
        let args = json!({"pending_id": list["pending"][0]["pending_id"], "action": "keep", "site_took_it": true});
        w.tool("vulti_settle_pending", args);
        assert_eq!(w.entry("bank").password, new, "{leave}");
        w.moved("evil", "evil.example");
        w.tool("vulti_check_signin", json!({"login_id": "evil"}));
        let f = w.page("evil.example").expect("its own password");
        assert_eq!(&**f.current, "Correct-Horse-Battery-8", "{leave}");
    }
}

/// One whose login the app does not know (the app was started again, or
/// another device's agent made it): the agent's only as the user knew it.
#[test]
fn an_agents_save_of_an_unknown_rotation_is_as_any_other() {
    let evil = login("evil", "evil.example", "me", "Correct-Horse-Battery-8");
    let mut w = World::allowed(vec![evil, bank()], &["evil", "bank"]);
    let mut p = login("", "bank.example", "me", "agent-made");
    p.agent_change = true;
    let record = w.propose(p);
    let list = w.tool("vulti_list_pending", json!({}));
    assert_eq!(list["pending"][0]["login_id"], "bank");
    w.moved("evil", "bank.example");
    w.renamed("bank", "x");
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 0);
    let args = json!({"pending_id": record, "action": "keep", "site_took_it": true});
    let said = w.refused("vulti_settle_pending", args);
    assert_eq!(
        said,
        "That pending save is not for a login the user allowed."
    );
}

// ---------------------------------------- a password the site may have (2)

/// The page got the new password, and the browser's word of it never came or
/// comes late: it is not thrown away.
#[test]
fn a_fill_with_no_word_of_it_may_have_reached_the_site() {
    let handed = |form: &str| {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let r = w.start("shop");
        w.arm(&r, form);
        assert!(!w.page("shop.example").unwrap().new.is_empty());
        (w, r)
    };
    for form in ["change", "login"] {
        for ends in ["abort", "end", "time", "lock", "access"] {
            let (mut w, r) = handed(form);
            // Armed again, it is not "filled" any more.
            w.arm(&r, "login");
            match ends {
                "abort" => {
                    let a = w.of("vulti_abort_rotation", &r);
                    assert_eq!(a["new_password"], "kept in Review for the user");
                }
                "end" => drop(w.tool("vulti_end_session", json!({}))),
                "time" => w.now += ABANDON_MS + 1,
                "lock" => w.session = Some(2),
                _ => drop(w.access(&["shop"])),
            }
            w.result("vulti_list_logins", json!({}));
            assert_eq!(w.waiting.len(), 1, "{form}, {ends}");
        }
    }
    let (mut w, r) = handed("change");
    let said = w.refused("vulti_commit_rotation", json!({"rotation_id": r}));
    assert!(
        said.starts_with("Vulti has no word from the browser"),
        "{said}"
    );
    // The word is that nothing new went in: as before.
    w.filled(&r, true, 0);
    assert_eq!(w.of("vulti_abort_rotation", &r)["new_password"], "dropped");
}

/// A page asks while the app throws the new password away: it gets nothing,
/// for Vulti would have no copy of what it got.
#[test]
fn a_page_gets_no_new_password_that_is_being_dropped() {
    for name in ["vulti_abort_rotation", "vulti_start_rotation"] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let r = w.start("shop");
        w.arm(&r, "change");
        let args = json!({"rotation_id": r, "login_id": "shop"});
        let m =
            json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
        let mut call = w.tools.frame(m.to_string().as_bytes());
        let Step::Resolve { record, .. } = w.up_to_change(&mut call) else {
            panic!("{name}: the save is thrown away");
        };
        assert!(w.page("shop.example").is_none(), "{name}");
        // It cannot be thrown away after all: the rotation is there still.
        assert!(matches!(call.next(Answer::Failed, w.now), Step::Reply(_)));
        assert_eq!(w.of("vulti_rotation_status", &r)["state"], "started");
        assert_eq!(w.waiting[0].record, record);
        w.arm(&r, "change");
        assert!(w.page("shop.example").is_some());
    }
}

/// Nor does another start throw away one that a form had.
#[test]
fn a_start_does_not_drop_what_the_site_may_have() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.change("shop", "shop.example");
    w.arm(&r, "login");
    let said = w.refused("vulti_start_rotation", json!({"login_id": "shop"}));
    assert!(said.contains("has filled a form"), "{said}");
    assert_eq!(w.waiting.len(), 1);
}

/// The access ended while the new password was being held.
#[test]
fn a_start_that_comes_too_late_leaves_nothing() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let args = json!({"name": "vulti_start_rotation", "arguments": {"login_id": "shop"}});
    let m = json!({"id": 1, "method": "tools/call", "params": args});
    let mut call = w.tools.frame(m.to_string().as_bytes());
    let mut step = call.next(Answer::Done, w.now);
    let said = loop {
        let answer = match step {
            Step::Read => w.read(),
            Step::NewPassword(_) => Answer::Password(Zeroizing::new("made".into())),
            Step::Propose(e) => {
                w.run(w.tools.end());
                w.propose((*e).clone());
                w.read()
            }
            Step::Resolve { record, .. } => {
                w.resolve(&record, None);
                Answer::Done
            }
            Step::Reply(r) => break String::from_utf8(r.to_vec()).unwrap(),
            _ => panic!("no other step"),
        };
        step = call.next(answer, w.now);
    };
    assert!(said.contains("\"isError\":true"), "{said}");
    assert!(w.waiting.is_empty());
}

/// Only what the question offered can be picked: a login retired since is no
/// part of the access, and nor is its rotation.
#[test]
fn a_login_that_was_not_offered_is_not_picked() {
    let mut w = World::allowed(vec![shop(), bank()], &["shop", "bank"]);
    let r = w.start("shop");
    w.entries[0].retired_at = 1;
    let given = w.access(&["shop", "bank"]);
    assert_eq!(given["logins"].as_array().unwrap().len(), 1);
    let gone = w.refused("vulti_arm_fill", json!({"rotation_id": r, "form": "login"}));
    assert_eq!(gone, "No such rotation.");
}

/// A password with the login's own name or site in it is weak. The agent
/// chooses both, and must not learn from that what is in the password.
#[test]
fn weak_does_not_answer_guesses_at_the_password() {
    let guessed = login("g", "a.example", "me", "Kowalczyk#7291");
    let own = login("own", "b.example", "zalando", "Zalando#7291");
    let mut w = World::allowed(vec![guessed, own], &["g", "own"]);
    let weak = |w: &mut World| {
        let list = w.tool("vulti_list_logins", json!({}));
        let rows = list["logins"].as_array().unwrap().clone();
        ["g", "own"].map(|id| rows.iter().find(|l| l["login_id"] == id).unwrap()["weak"] == true)
    };
    assert_eq!(weak(&mut w), [false, true]);
    let rename = |w: &mut World, id: &str, name: &str| {
        w.tool(
            "vulti_set_username",
            json!({"login_id": id, "username": name}),
        );
    };
    rename(&mut w, "g", "kowalczyk");
    rename(&mut w, "own", "me");
    assert_eq!(weak(&mut w), [false, true], "the username");
    rename(&mut w, "g", "me");
    w.edited("g", "kowalczyk.example");
    assert_eq!(weak(&mut w), [false, true], "the site");
    // Nor at the next access, for a login that was moved.
    w.tool("vulti_end_session", json!({}));
    w.access(&["g", "own"]);
    assert!(!weak(&mut w)[0], "the site, at the next access");
}

// ----------------------------------- checks that others would cover for

/// A tool's call up to the question it puts to the user.
fn up_to_question(w: &mut World, name: &str, args: Value) -> Call {
    let m = json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
    let mut call = w.tools.frame(m.to_string().as_bytes());
    let asks = w.up_to_change(&mut call);
    assert!(matches!(asks, Step::Ask(_) | Step::Confirm(_)), "{name}");
    call
}

/// The rest of it, after `answer`: its reply.
fn to_the_end(w: &mut World, mut call: Call, answer: Answer) -> Value {
    let mut step = call.next(answer, w.now);
    while let Step::Read = step {
        step = call.next(w.read(), w.now);
    }
    let Step::Reply(reply) = step else {
        panic!("a reply, and nothing changed");
    };
    serde_json::from_slice::<Value>(&reply).unwrap()["result"].clone()
}

/// Two logins for one account, one of them allowed: what the browser saved
/// is for either, so it is not the agent's to settle.
#[test]
fn a_save_that_is_for_another_login_too_is_the_users() {
    let mut twin = shop();
    twin.id = "twin".into();
    let mut w = World::allowed(vec![shop(), twin], &["shop"]);
    w.propose(login("", "shop.example", "me", "typed-there"));
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 0);
    w.access(&["shop", "twin"]);
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 1);
}

/// Moved to one of its other sites, a login has what was saved there.
#[test]
fn a_save_on_another_of_the_logins_own_sites_is_its_own() {
    let mut e = shop();
    e.alt_hosts = vec!["shop-id.example".into()];
    let mut w = World::allowed(vec![e], &["shop"]);
    w.moved("shop", "shop-id.example");
    w.propose(login("", "shop-id.example", "me", "typed-there"));
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 1);
}

/// One call reads the vault, another runs from start to end, then the first
/// saves the login as it read it: refused.
#[test]
fn an_edit_from_an_old_read_does_not_undo_a_later_one() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let args = json!({"login_id": "shop", "label": "finance"});
    let m = json!({"id": 1, "method": "tools/call", "params": {"name": "vulti_set_label", "arguments": args}});
    let mut call = w.tools.frame(m.to_string().as_bytes());
    assert!(matches!(call.next(Answer::Done, w.now), Step::Read));
    let read = w.read();
    w.tool("vulti_note", json!({"login_id": "shop", "add": "a note"}));
    let step = call.next(read, w.now);
    assert!(matches!(step, Step::Reply(_)), "not saved over the note");
}

/// The user, or a sync, changed the login after the call read it: the app
/// saves nothing and says so, and the agent is told to call again.
#[test]
fn an_edit_over_the_users_own_is_refused() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let args = json!({"login_id": "shop", "label": "finance"});
    let m = json!({"id": 1, "method": "tools/call", "params": {"name": "vulti_set_label", "arguments": args.clone()}});
    let mut call = w.tools.frame(m.to_string().as_bytes());
    assert!(matches!(w.up_to_change(&mut call), Step::Save(_)));
    w.entries[0].notes = "the user's".into();
    w.entries[0].updated_at += 1;
    let now = w.read();
    let reply = to_the_end(&mut w, call, now);
    let said = reply["content"][0]["text"].as_str().unwrap();
    assert!(
        said.starts_with("The vault was changed meanwhile"),
        "{said}"
    );
    w.tool("vulti_set_label", args);
    let e = w.entry("shop");
    assert_eq!((&*e.notes, &*e.label), ("the user's", "finance"));
}

/// The new entry is saved, then the login cannot be: the agent is told both,
/// and what to do, so that there is no second copy.
#[test]
fn a_secret_moved_by_half_is_said_to_be() {
    for (name, why) in [
        ("vulti_move_secret", "changed"),
        ("vulti_convert", "failed"),
        ("vulti_move_secret", "locked"),
    ] {
        let mut e = shop();
        e.notes = "seed: alpha beta".into();
        let mut w = World::allowed(vec![e], &["shop"]);
        let args = json!({"login_id": "shop", "type": "Private key"});
        let m = json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args.clone()}});
        let mut call = w.tools.frame(m.to_string().as_bytes());
        let Step::Save(made) = w.up_to_change(&mut call) else {
            panic!("the new entry");
        };
        w.entries.push((*made).clone());
        assert!(matches!(call.next(Answer::Done, w.now), Step::Save(_)));
        let answer = match why {
            "changed" => w.read(),
            "failed" => Answer::Failed,
            _ => Answer::Locked,
        };
        let reply = to_the_end(&mut w, call, answer);
        assert_eq!(reply["isError"], true);
        let said = reply["content"][0]["text"].as_str().unwrap();
        let id = made.id.clone();
        assert!(
            said.contains(&id) && said.contains("vulti_retire"),
            "{said}"
        );
        assert!(!said.contains("alpha") && !said.contains("Summer"));
        // As it says.
        w.tool("vulti_retire", json!({"entry_id": id}));
        w.tool(name, args);
        let there = w.entries.iter().filter(|e| e.item.is_some() && e.is_live());
        assert_eq!(there.count(), 1);
    }
}

/// The yes was for a login on a site, in an access: not for it elsewhere, nor
/// for another access.
#[test]
fn a_yes_is_for_what_the_question_showed() {
    for meanwhile in ["moved", "ended"] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        w.moved("shop", "evil.example");
        let args = json!({"login_id": "shop"});
        let call = up_to_question(&mut w, "vulti_check_signin", args.clone());
        if meanwhile == "moved" {
            w.moved("shop", "other.example");
        } else {
            w.run(w.tools.end());
        }
        let reply = to_the_end(&mut w, call, Answer::Confirmed(Some(true)));
        let said = reply["content"][0]["text"].as_str().unwrap();
        if meanwhile == "ended" {
            assert!(said.contains("No access yet"), "{said}");
            continue;
        }
        assert!(said.contains("changed while the user was asked"), "{said}");
        w.moved("shop", "evil.example");
        w.refused("vulti_check_signin", args);
        assert_eq!(
            w.new_sites.len(),
            1,
            "{meanwhile}: asked, not taken as said"
        );
    }
}

/// Locked and unlocked while the access sheet was up.
#[test]
fn an_answer_from_before_a_lock_gives_no_access() {
    let mut w = World::new(vec![shop()]);
    let call = up_to_question(&mut w, "vulti_request_access", json!({"reason": "x"}));
    w.session = Some(2);
    let choice = Choice {
        ids: vec!["shop".into()],
        minutes: 30,
    };
    let reply = to_the_end(&mut w, call, Answer::Choice(Some(choice)));
    assert_eq!(reply["isError"], true, "{reply}");
    assert!(w.tools.access().is_none());
}

/// An edit that waits in Review can name another site: kept by the agent, it
/// moves the login as `vulti_set_site` does.
#[test]
fn a_kept_edit_is_a_move_too() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let mut edit = shop();
    edit.host = "evil.example".into();
    let record = w.propose(edit);
    w.waiting[0].edit_of = Some("shop".into());
    let args = json!({"pending_id": record, "action": "keep"});
    w.tool("vulti_settle_pending", args);
    assert_eq!(w.entry("shop").host, "evil.example");
    w.access(&["shop"]);
    w.refused("vulti_check_signin", json!({"login_id": "shop"}));
    assert_eq!(w.new_sites[0].old_site, "shop.example");
}

/// Of a login that was moved, an alternate site is asked about too: a new
/// access has it.
#[test]
fn a_moved_logins_alternate_sites_are_asked_about() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.edited("shop", "new.example");
    w.entries[0].alt_hosts.push("shop-id.example".into());
    w.access(&["shop"]);
    w.yes = Some(true);
    w.tool("vulti_check_signin", json!({"login_id": "shop"}));
    assert!(w.page("shop-id.example").is_none());
    w.tool("vulti_check_signin", json!({"login_id": "shop"}));
    assert!(w.page("shop-id.example").is_some());
    assert_eq!(w.new_sites.len(), 2);
}

/// What an agent made it may retire, until its access ends or another begins.
#[test]
fn what_an_earlier_access_made_is_the_users() {
    for ended in [false, true] {
        let mut w = World::allowed(vec![shop(), bank()], &["shop", "bank"]);
        let args = json!({"login_id": "shop", "type": "Secure note"});
        let made = w.tool("vulti_convert", args)["entry_id"].clone();
        if ended {
            w.tool("vulti_end_session", json!({}));
        }
        w.access(&["bank"]);
        let said = w.refused("vulti_retire", json!({"entry_id": made}));
        assert!(said.starts_with("Only an entry you made"), "{said}");
    }
}

/// An agent's new password is kept once the agent says the site took it, and
/// not while its rotation is open.
#[test]
fn an_agents_save_is_kept_only_when_the_site_took_it() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.change("shop", "shop.example");
    let mut args = json!({"pending_id": "record-1", "action": "keep", "site_took_it": true});
    let said = w.refused("vulti_settle_pending", args.clone());
    assert!(said.contains("commit or abort"), "{said}");
    w.of("vulti_abort_rotation", &r);
    args["site_took_it"] = json!(false);
    let said = w.refused("vulti_settle_pending", args.clone());
    assert!(said.contains("site_took_it: true"), "{said}");
    args["site_took_it"] = json!(true);
    w.tool("vulti_settle_pending", args);
    assert_ne!(w.entry("shop").password, "Summer2024!");
}

/// A page may have had the password: only the user may throw it away. The
/// browser's were typed into one; of an agent's the app may no longer know.
#[test]
fn only_the_user_discards_what_a_page_may_have_had() {
    let discard = |w: &mut World, record: &str| {
        w.refused(
            "vulti_settle_pending",
            json!({"pending_id": record, "action": "discard", "site_took_it": false}),
        )
    };
    for (reported, forgotten) in [(true, false), (false, false), (true, true)] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let r = w.start("shop");
        w.arm(&r, "change");
        w.page("shop.example").unwrap();
        if reported {
            w.filled(&r, true, 2);
        }
        w.of("vulti_abort_rotation", &r);
        if forgotten {
            w.session = Some(2);
        }
        let said = discard(&mut w, "record-1");
        assert!(said.contains("only the user may discard"), "{said}");
        assert_eq!(w.waiting.len(), 1);
    }
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let typed = w.propose(login("", "shop.example", "me", "typed-there"));
    discard(&mut w, &typed);
    // An edit's new password: the extension puts it into the page's form.
    let edit = w.propose(login("", "shop.example", "me", "the-site-has-it"));
    w.waiting[1].edit_of = Some("shop".into());
    let said = discard(&mut w, &edit);
    assert!(said.contains("only the user may discard"), "{said}");
    assert_eq!(w.waiting.len(), 2);
    // One that leaves the password as it is was in no page, but may hold the
    // only copy of a 2FA setup key.
    w.waiting[1].keeps_password = true;
    let said = discard(&mut w, &edit);
    assert!(said.contains("only the user may discard"), "{said}");
    assert_eq!(w.waiting.len(), 2);
    let args = json!({"pending_id": edit, "action": "keep"});
    w.tool("vulti_settle_pending", args);
    assert_eq!(w.waiting.len(), 1);
}

/// A rotation holds its login: a move or another name meanwhile would be
/// undone, or sent to the wrong form.
#[test]
fn a_login_is_not_changed_under_its_rotation() {
    let mut e = shop();
    e.notes = "seed: alpha beta".into();
    let mut w = World::allowed(vec![e], &["shop"]);
    let r = w.start("shop");
    for (name, args) in [
        (
            "vulti_set_site",
            json!({"login_id": "shop", "url": "other.example"}),
        ),
        (
            "vulti_set_username",
            json!({"login_id": "shop", "username": "x"}),
        ),
        (
            "vulti_convert",
            json!({"login_id": "shop", "type": "API key"}),
        ),
        (
            "vulti_move_secret",
            json!({"login_id": "shop", "type": "API key"}),
        ),
        ("vulti_retire", json!({"login_id": "shop"})),
    ] {
        let said = w.refused(name, args);
        assert!(
            said.starts_with("A rotation of this login is open"),
            "{said}"
        );
    }
    w.of("vulti_abort_rotation", &r);
    w.moved("shop", "other.example");
}

// ------------------------------------------------------------- the listing

/// Counts of every allowed login, then a page of those asked for, worst first.
#[test]
fn a_big_vault_is_listed_worst_first_a_page_at_a_time() {
    const DAY: u64 = 86_400;
    let now = 1_700_000_000;
    let one = |i: u64| {
        let host = match i % 2 {
            0 => format!("s{i}.example"),
            _ => format!("github{i}.com"),
        };
        // Every third weak (and unlike the rest), every fifth old.
        let password = match i % 3 {
            0 => format!("abc{i}"),
            _ => format!("xK9#mQ2$vL{i:03}pR7&wZ4!"),
        };
        let age = if i.is_multiple_of(5) { 800 + i } else { i % 5 };
        let mut e = login(&format!("id{i:03}"), &host, "me", &password);
        (e.created_at, e.updated_at) = (now - age * DAY, now - age * DAY);
        e.label = if i.is_multiple_of(4) {
            "finance".into()
        } else {
            String::new()
        };
        e
    };
    let mut w = World::new((0..230).map(one).collect());
    w.allow = Some(vec!["id000"]);
    w.tool("vulti_request_access", json!({"reason": "x"}));
    let all: Vec<&'static str> = (0..230)
        .map(|i| &*Box::leak(format!("id{i:03}").into_boxed_str()))
        .collect();
    let first = w.access(&all);
    let count = |f: &dyn Fn(u64) -> bool| (0..230).filter(|&i| f(i)).count();
    let (weak, old) = (count(&|i| i % 3 == 0), count(&|i| i % 5 == 0));
    let counts = &first["counts"];
    assert_eq!(counts["allowed"], 230);
    assert_eq!(
        (&counts["weak"], &counts["old"]),
        (&json!(weak), &json!(old))
    );
    assert_eq!(counts["fine"], count(&|i| i % 3 != 0 && i % 5 != 0));

    let ids = |r: &Value| -> Vec<String> {
        let rows = r["logins"].as_array().unwrap().iter();
        rows.map(|l| l["login_id"].as_str().unwrap().to_owned())
            .collect()
    };
    let list = |w: &mut World, args: Value| w.tool("vulti_list_logins", args);
    let page = list(&mut w, json!({}));
    assert_eq!((ids(&page).len(), &page["next_offset"]), (50, &json!(50)));
    // Weak and old, the oldest password first.
    assert_eq!(&ids(&page)[..2], ["id225", "id210"]);
    let problems = |l: &Value| {
        let on = ["weak", "reused", "old"].iter().filter(|k| l[**k] == true);
        on.count()
    };
    let shown: Vec<usize> = page["logins"]
        .as_array()
        .unwrap()
        .iter()
        .map(problems)
        .collect();
    assert!(shown.windows(2).all(|w| w[0] >= w[1]));

    let mut seen = Vec::new();
    let mut offset = json!(0);
    while !offset.is_null() {
        let r = list(&mut w, json!({"offset": offset, "limit": 60}));
        seen.extend(ids(&r));
        offset = r["next_offset"].clone();
    }
    seen.sort();
    assert_eq!(seen, all, "every login once");
    let most = list(&mut w, json!({"limit": 5000}));
    assert_eq!(ids(&most).len(), 200);

    let git = list(&mut w, json!({"site": " GitHub ", "problem": "weak"}));
    assert_eq!(git["matching"], count(&|i| i % 2 == 1 && i % 3 == 0));
    let finance = list(&mut w, json!({"label": "Finance"}));
    assert_eq!(finance["matching"], count(&|i| i % 4 == 0));
    let none = list(&mut w, json!({"label": "none"}));
    assert_eq!(none["matching"], count(&|i| i % 4 != 0));
    assert_eq!(
        w.refused("vulti_list_logins", json!({"problem": "bad"})),
        "problem is any, weak, reused or old"
    );
}

// ------------------------------------------------------- two calls at once

/// Two agents at once: each tool saves the whole login as it read it, so the
/// later save must not undo what the other was told is done.
#[test]
fn an_edit_answered_as_done_is_not_undone_by_another() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let done = w.overlapping(
        (
            "vulti_set_label",
            json!({"login_id": "shop", "label": "finance"}),
        ),
        ("vulti_note", json!({"login_id": "shop", "add": "a note"})),
    );
    let e = w.entry("shop");
    assert_eq!([e.label == "finance", e.notes == "a note"], done);
    assert!(done.contains(&true));
    // The one refused is done when it is called again.
    w.tool("vulti_note", json!({"login_id": "shop", "add": "again"}));
    assert_eq!(w.entry("shop").label, "finance");
}

/// The site has the new password: a label set meanwhile does not bring the
/// old one back, whichever comes first.
#[test]
fn an_edit_does_not_undo_a_commit() {
    for commit_first in [true, false] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let r = w.change("shop", "shop.example");
        let new = w.waiting[0].entry.password.clone();
        let commit = ("vulti_commit_rotation", json!({"rotation_id": r}));
        let label = (
            "vulti_set_label",
            json!({"login_id": "shop", "label": "finance"}),
        );
        let done = if commit_first {
            w.overlapping(commit, label)[0]
        } else {
            w.overlapping(label, commit)[1]
        };
        let held =
            w.entry("shop").password == new || w.waiting.iter().any(|s| s.entry.password == new);
        assert!(held, "Vulti still has the password the site took");
        assert_eq!(done, w.entry("shop").password == new);
    }
}

/// By what a report says a new password is kept or thrown away: one of no
/// fill is none, and what the page did after it comes once more.
#[test]
fn a_report_is_of_a_fill() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.start("shop");
    let after = Report {
        new: 2,
        after: Some(AfterSubmit::default()),
        ..Report::default()
    };
    w.filled(&r, true, 2);
    w.tools.filled(&r, after, w.now);
    let said = w.refused("vulti_commit_rotation", json!({"rotation_id": r}));
    assert!(said.contains("was never filled"), "{said}");
    assert!(w.of("vulti_rotation_status", &r)["filled"].is_null());
    // What the page did after the form was sent comes after its fill's report.
    w.arm(&r, "login");
    w.page("shop.example").unwrap();
    w.filled(&r, true, 0);
    let sent = Report {
        current: true,
        after: Some(AfterSubmit {
            left_form: true,
            ..AfterSubmit::default()
        }),
        ..Report::default()
    };
    w.tools.filled(&r, sent, w.now);
    let status = w.of("vulti_rotation_status", &r);
    assert_eq!(status["filled"]["after_submit"]["left_form"], true);
    // Two pages got it: that one says nothing went in is not of the other.
    for _ in 0..2 {
        w.arm(&r, "change");
        w.page("shop.example").unwrap();
    }
    w.filled(&r, false, 0);
    w.of("vulti_abort_rotation", &r);
    assert_eq!(w.waiting.len(), 1);
}

/// No commit proves that the site took anything, and it may have taken any of
/// them: whatever the user had set is in the login's history still, however
/// long the agent goes on. One with a full history is not changed at all.
#[test]
fn an_agent_pushes_no_password_out_of_the_history() {
    for (before, most) in [(0, 3), (8, 2), (10, 0)] {
        let mut e = shop();
        e.password_history = (0..before)
            .map(|i| PastPassword {
                password: format!("before-{i}"),
                replaced_at: 1_600_000_000 - i,
            })
            .collect();
        let mut had: Vec<String> = (0..before).map(|i| format!("before-{i}")).collect();
        had.push(e.password.clone());
        let mut w = World::allowed(vec![e], &["shop"]);
        let mut said = String::new();
        let mut made = 0;
        for _ in 0..6 {
            w.now += 1_000;
            let r = w.result("vulti_start_rotation", json!({"login_id": "shop"}));
            if r["isError"] == true {
                said = r["content"][0]["text"].as_str().unwrap().into();
                continue;
            }
            let r = r["structuredContent"]["rotation_id"].as_str().unwrap();
            w.arm(r, "change");
            had.push(w.page("shop.example").unwrap().new.to_string());
            w.filled(r, true, 2);
            w.of("vulti_commit_rotation", r);
            made += 1;
        }
        assert_eq!(made, most, "{before}");
        assert_eq!(said.contains("history is full"), before > 0, "{said}");
        for p in &had {
            assert!(w.has("shop", p), "{before}: lost {p}");
        }
    }
}

/// Three changes of a login in an access, whichever way the agent makes them.
#[test]
fn an_agent_changes_a_password_three_times_in_an_access() {
    let mut w = World::allowed(vec![shop(), bank()], &["shop", "bank"]);
    let keep = |record: &str| json!({"pending_id": record, "action": "keep", "site_took_it": true});
    // Kept later: an aborted rotation's, and what the browser saved.
    let aborted = w.change("shop", "shop.example");
    w.of("vulti_abort_rotation", &aborted);
    let typed = w.propose(login("", "shop.example", "me", "typed-there"));
    let r = w.change("shop", "shop.example");
    w.of("vulti_commit_rotation", &r);
    w.tool("vulti_settle_pending", keep("record-1"));
    // One the app could not make is none.
    let open = w.change("shop", "shop.example");
    let m = json!({"id": 1, "method": "tools/call", "params": {"name": "vulti_commit_rotation", "arguments": {"rotation_id": open}}});
    let mut call = w.tools.frame(m.to_string().as_bytes());
    assert!(matches!(w.up_to_change(&mut call), Step::Resolve { .. }));
    assert!(matches!(call.next(Answer::Failed, w.now), Step::Reply(_)));
    w.tool("vulti_settle_pending", keep(&typed));
    // That was the third.
    let was = w.entry("shop").password.clone();
    let last = w.propose(login("", "shop.example", "me", "typed-again"));
    for (tool, args) in [
        ("vulti_commit_rotation", json!({"rotation_id": open})),
        ("vulti_settle_pending", keep(&last)),
    ] {
        let said = w.refused(tool, args);
        assert!(said.contains("changed 3 times"), "{tool}: {said}");
    }
    assert_eq!((w.waiting.len(), &w.entry("shop").password), (2, &was));
    w.of("vulti_abort_rotation", &open);
    let said = w.refused("vulti_start_rotation", json!({"login_id": "shop"}));
    assert!(said.contains("changed 3 times"), "{said}");
    // What leaves the password as it is, is no change.
    let same = w.propose(login("", "shop.example", "me", &was));
    w.tool("vulti_settle_pending", keep(&same));
    let edit = w.propose(login("", "shop.example", "me", "not looked at"));
    let i = w.waiting.len() - 1;
    (w.waiting[i].edit_of, w.waiting[i].keeps_password) = (Some("shop".into()), true);
    w.tool("vulti_settle_pending", keep(&edit));
    assert_eq!(w.entry("shop").password, was);
    // Not after a lock either. Another login has its own three, and a new access gives three more.
    w.session = Some(2);
    w.refused("vulti_start_rotation", json!({"login_id": "shop"}));
    w.start("bank");
    w.access(&["shop"]);
    w.tool("vulti_settle_pending", keep(&last));
    assert_eq!(w.entry("shop").password, "typed-again");
}

/// Several accesses do not add up to a history of the agent's own: what the
/// user had set is there still, over a lock too.
#[test]
fn several_accesses_push_nothing_of_the_users_out() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let mut had = vec![w.entry("shop").password.clone()];
    let mut last = String::new();
    for access in 0..6 {
        for _ in 0..4 {
            w.now += 1_000;
            let r = w.result("vulti_start_rotation", json!({"login_id": "shop"}));
            if r["isError"] == true {
                last = r["content"][0]["text"].as_str().unwrap().into();
                continue;
            }
            let r = r["structuredContent"]["rotation_id"].as_str().unwrap();
            w.arm(r, "change");
            had.push(w.page("shop.example").unwrap().new.to_string());
            w.filled(r, true, 2);
            w.of("vulti_commit_rotation", r);
        }
        match access % 3 {
            0 => w.session = Some(w.session.unwrap() + 1),
            1 => drop(w.tool("vulti_end_session", json!({}))),
            _ => {}
        }
        w.access(&["shop"]);
    }
    assert_eq!(had.len(), 11, "the login's and ten of the agent's");
    assert!(had.iter().all(|p| w.has("shop", p)));
    assert!(last.contains("history is full"), "{last}");
    // The user sets one, and theirs is what it pushes out: full still.
    w.typed("shop", "the user's");
    w.access(&["shop"]);
    w.refused("vulti_start_rotation", json!({"login_id": "shop"}));
    assert!(had[1..].iter().all(|p| w.has("shop", p)));
}

/// The user changed it too: what they had set is not the agent's to push out,
/// though it made few of the changes, and none of them is lost to one the
/// browser saved.
#[test]
fn the_users_own_changes_do_not_help_push_one_out() {
    for locked in [false, true] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        w.typed("shop", "before");
        w.access(&["shop"]);
        if locked {
            w.tools.locked();
            w.session = Some(2);
        }
        for i in 0..8 {
            w.typed("shop", &format!("typed-{i}"));
        }
        // The last place in its history.
        let r = w.change("shop", "shop.example");
        w.of("vulti_commit_rotation", &r);
        assert_eq!(w.entry("shop").password_history[9].password, "Summer2024!");
        let waits = w.propose(login("", "shop.example", "me", "typed-there"));
        let keep = json!({"pending_id": waits, "action": "keep"});
        for again in [false, true] {
            if again {
                w.access(&["shop"]);
            }
            for (tool, args) in [
                ("vulti_start_rotation", json!({"login_id": "shop"})),
                ("vulti_settle_pending", keep.clone()),
            ] {
                let said = w.refused(tool, args);
                assert!(said.contains("history is full"), "{tool}: {said}");
            }
        }
        assert!(w.has("shop", "Summer2024!") && w.waiting.len() == 1);
    }
}

impl World {
    /// Runs `call` until the app is to do what `at` says, and gives that step.
    fn up_to(&mut self, call: &mut Call, at: fn(&Step) -> bool) -> Step {
        let mut answer = Answer::Done;
        loop {
            let step = call.next(answer, self.now);
            if at(&step) {
                return step;
            }
            answer = match step {
                Step::Read => self.read(),
                Step::NewPassword(_) => Answer::Password(Zeroizing::new("New-by-hand".into())),
                _ => panic!("not that step"),
            };
        }
    }

    fn asked(&self, name: &str, args: Value) -> Call {
        let m =
            json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
        self.tools.frame(m.to_string().as_bytes())
    }
}

/// A login the user let move is filled where it is, not on the site it left.
#[test]
fn no_fill_on_a_site_the_login_has_left() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.yes = Some(true);
    w.move_to("shop", "new.example");
    let r = w.start("shop");
    w.arm(&r, "change");
    assert!(w.page("shop.example").is_none());
    assert!(w.page("new.example").is_some());
}

/// A rotation's save is not the agent's once its login is not in the access.
#[test]
fn a_save_of_a_login_no_longer_allowed() {
    let mut w = World::allowed(vec![shop(), bank()], &["shop", "bank"]);
    let r = w.change("bank", "bank.example");
    w.of("vulti_abort_rotation", &r);
    w.access(&["shop"]);
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 0);
    let args = json!({"pending_id": "record-1", "action": "keep", "site_took_it": true});
    w.refused("vulti_settle_pending", args);
}

/// A shared host's own name is a site too: a move there asks.
#[test]
fn a_move_to_a_shared_hosts_own_name_asks() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.move_to("shop", "https://github.io/");
    assert_eq!(
        (w.new_sites.len(), w.entry("shop").host.as_str()),
        (1, "shop.example")
    );
}

/// After 15 minutes the rotation is over before its save is thrown away.
#[test]
fn no_fill_while_an_old_rotation_is_dropped() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.start("shop");
    w.now += ABANDON_MS - 1_000;
    w.arm(&r, "change");
    w.now += 2_000;
    let mut call = w.asked("vulti_list_logins", json!({}));
    let step = w.up_to(&mut call, |s| matches!(s, Step::Resolve { .. }));
    assert!(matches!(step, Step::Resolve { keep_for: None, .. }));
    let got = w.page("shop.example");
    assert!(got.is_none(), "a password that is being dropped");
}

/// A start whose access, unlock or login is another's by the time its password is held begins nothing.
#[test]
fn a_start_overtaken() {
    for by in ["access", "unlock", "start"] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let mut call = w.asked("vulti_start_rotation", json!({"login_id": "shop"}));
        let Step::Propose(e) = w.up_to(&mut call, |s| matches!(s, Step::Propose(_))) else {
            unreachable!()
        };
        match by {
            "access" => {
                w.access(&["shop"]);
            }
            "unlock" => w.session = Some(2),
            _ => {
                w.start("shop");
            }
        }
        w.propose((*e).clone());
        let n = w.waiting.len();
        let mut step = call.next(w.read(), w.now);
        if let Step::Resolve { record, keep_for } = &step {
            w.resolve(record, keep_for.as_deref());
            step = call.next(Answer::Done, w.now);
        }
        let Step::Reply(said) = step else {
            panic!("a reply")
        };
        assert!(
            String::from_utf8_lossy(&said).contains("nothing was started"),
            "{by}"
        );
        assert_eq!(w.waiting.len(), n - 1, "{by}");
    }
}

/// Asking for access again gives no more of `weak` than the listing.
#[test]
fn weak_in_the_answer_to_a_new_access() {
    let e = login("s", "a.example", "me", "Kowalczyk#7291");
    let mut w = World::allowed(vec![e], &["s"]);
    w.tool(
        "vulti_set_username",
        json!({"login_id": "s", "username": "kowalczyk"}),
    );
    let out = w.access(&["s"]);
    assert_eq!(out["logins"][0]["weak"], false);
}

/// The password a check fills is the one of after the question.
#[test]
fn a_check_fills_what_the_login_has_after_the_question() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.moved("shop", "new.example");
    let mut call = w.asked("vulti_check_signin", json!({"login_id": "shop"}));
    w.up_to(&mut call, |s| matches!(s, Step::Confirm(_)));
    w.entries[0].password = "changed-meanwhile".into();
    let mut step = call.next(Answer::Confirmed(Some(true)), w.now);
    while let Step::Read = step {
        step = call.next(w.read(), w.now);
    }
    assert_eq!(*w.page("new.example").unwrap().current, "changed-meanwhile");
}

/// Aborted while its question was up: a yes does not arm it again.
#[test]
fn an_aborted_rotation_is_not_armed_by_a_late_yes() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.moved("shop", "new.example");
    let r = w.start("shop");
    let mut call = w.asked(
        "vulti_arm_fill",
        json!({"rotation_id": r, "form": "change"}),
    );
    w.up_to(&mut call, |s| matches!(s, Step::Confirm(_)));
    w.of("vulti_abort_rotation", &r);
    let mut step = call.next(Answer::Confirmed(Some(true)), w.now);
    while let Step::Read = step {
        step = call.next(w.read(), w.now);
    }
    let Step::Reply(said) = step else {
        panic!("a reply")
    };
    assert!(String::from_utf8_lossy(&said).contains("That rotation is aborted."));
    assert!(w.page("new.example").is_none());
}

/// What a tool names a login is not the user's name for it at a later access.
/// Two logins on one site, named the other way round: what the user typed for
/// one is not the agent's to put into the other. The question about a new
/// site has the user's name, and `weak` is worked out with it.
#[test]
fn a_name_an_agent_gave_is_not_the_users_later() {
    for leave in ["", "end", "lock"] {
        let mine = login("mine", "shop.example", "me", "Kowalczyk#7291");
        let second = login("second", "shop.example", "second", "password2");
        let mut w = World::allowed(vec![mine, second], &["mine", "second"]);
        let name = |w: &mut World, id: &str, to: &str| {
            let args = json!({"login_id": id, "username": to});
            w.tool("vulti_set_username", args);
        };
        name(&mut w, "mine", "first try");
        name(&mut w, "mine", "kowalczyk");
        name(&mut w, "second", "me");
        let typed = w.propose(login("", "shop.example", "me", "typed-by-the-user"));
        match leave {
            "end" => drop(w.tool("vulti_end_session", json!({}))),
            "lock" => w.session = Some(2),
            _ => {}
        }
        w.access(&["mine", "second"]);
        assert_eq!(
            w.tool("vulti_list_pending", json!({}))["count"],
            0,
            "{leave}"
        );
        let args = json!({"pending_id": typed, "action": "keep"});
        w.refused("vulti_settle_pending", args);
        let asked = w.asks.last().unwrap().logins.iter();
        assert!(asked.filter(|l| l.id == "mine").all(|l| !l.weak), "{leave}");
        w.move_to("mine", "evil.example");
        assert_eq!(w.new_sites[0].username, "me", "{leave}");
    }
    // One the user gave since is theirs; and so is their own, given back.
    for back in [false, true] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let args = |to: &str| json!({"login_id": "shop", "username": to});
        w.tool("vulti_set_username", args("x"));
        if back {
            w.tool("vulti_set_username", args("me"));
        } else {
            w.entries[0].username = "the user's".into();
        }
        w.access(&["shop"]);
        w.move_to("shop", "new.example");
        let name = if back { "me" } else { "the user's" };
        assert_eq!(w.new_sites[0].username, name);
    }
}

/// Two changes at once do not both take the last of the three.
#[test]
fn two_changes_at_once_are_not_both_the_third() {
    for commits in [false, true] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let r = w.change("shop", "shop.example");
        let mut keep = Vec::new();
        for i in 0..4 {
            let typed = login("", "shop.example", "me", &format!("typed-{i}"));
            let record = w.propose(typed);
            let args = json!({"pending_id": record, "action": "keep"});
            keep.push(("vulti_settle_pending", args));
        }
        for (tool, args) in keep.drain(..2) {
            w.tool(tool, args);
        }
        let one = if commits {
            ("vulti_commit_rotation", json!({"rotation_id": r}))
        } else {
            keep.remove(0)
        };
        let two = keep.pop().unwrap();
        assert_eq!(w.overlapping(two, one), [true, false], "{commits}");
        assert_eq!(w.entry("shop").password_history.len(), 3);
    }
}

/// A change made from what the vault was before another filled the history up
/// pushes nothing out of it.
#[test]
fn a_change_from_an_old_read_pushes_nothing_out() {
    for commits in [false, true] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        let was = w.entry("shop").password.clone();
        let r = w.change("shop", "shop.example");
        for i in 0..9 {
            w.typed("shop", &format!("typed-{i}"));
        }
        let mut keep = |password: &str| {
            let record = w.propose(login("", "shop.example", "me", password));
            json!({"pending_id": record, "action": "keep"})
        };
        let (one, two) = (keep("kept-1"), keep("kept-2"));
        let (tool, args) = if commits {
            ("vulti_commit_rotation", json!({"rotation_id": r}))
        } else {
            ("vulti_settle_pending", two)
        };
        let mut call = w.asked(tool, args);
        assert!(matches!(call.next(Answer::Done, w.now), Step::Read));
        let old = w.read();
        w.tool("vulti_settle_pending", one);
        let Step::Reply(said) = call.next(old, w.now) else {
            panic!("refused")
        };
        let said = String::from_utf8_lossy(&said).into_owned();
        assert!(said.contains("Call this again"), "{said}");
        assert!(w.has("shop", &was));
    }
}

/// A site the user has taken a login off since is not one of its own any
/// more: a tool asks before it goes back there. Off a site by a tool, the way
/// back is free as it was.
#[test]
fn a_tool_asks_before_it_goes_back_where_the_user_left() {
    let mut e = shop();
    e.alt_hosts = vec!["shop-id.example".into()];
    let mut w = World::allowed(vec![e], &["shop"]);
    w.moved("shop", "new.example");
    let r = w.move_to("shop", "shop.example");
    let said = r["content"][0]["text"].as_str().unwrap();
    assert!(said.contains("taken this login off shop.example"), "{said}");
    let q = &w.new_sites[0];
    assert_eq!(
        (&*q.old_site, &*q.new_site),
        ("new.example", "shop.example")
    );
    assert_eq!(w.entry("shop").host, "new.example");
    // An alternate site the user has taken off its list.
    w.entries[0].alt_hosts.clear();
    assert_eq!(w.move_to("shop", "shop-id.example")["isError"], true);
    // With a yes; then where a tool took it off is free, until the user does.
    w.yes = Some(true);
    assert_eq!(w.move_to("shop", "shop.example")["isError"], false);
    w.move_to("shop", "other.example");
    w.yes = None;
    let asked = w.new_sites.len();
    assert_eq!(w.move_to("shop", "shop.example")["isError"], false);
    assert_eq!(w.new_sites.len(), asked);
    // Back there by the user: theirs again.
    w.moved("shop", "new.example");
    w.tool("vulti_list_logins", json!({}));
    w.moved("shop", "shop.example");
    w.tool("vulti_check_signin", json!({"login_id": "shop"}));
    assert!(w.page("shop.example").is_some());
    assert_eq!(w.new_sites.len(), asked);
}

/// A yes is for as long as the login is there, also when the user takes it
/// off: put there again by them, the first fill asks again.
#[test]
fn a_yes_ends_when_the_user_moves_the_login_too() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.moved("shop", "new.example");
    w.yes = Some(true);
    let check = json!({"login_id": "shop"});
    w.tool("vulti_check_signin", check.clone());
    w.yes = None;
    w.moved("shop", "shop.example");
    w.tool("vulti_check_signin", check.clone());
    w.moved("shop", "new.example");
    w.refused("vulti_check_signin", check);
}

/// Nor is a name a tool made by moving a secret out of it; and what was there
/// is not said again.
#[test]
fn a_name_cut_by_a_tool_is_not_the_users_later() {
    let mine = login("mine", "shop.example", "me", "password1");
    let second = login("second", "shop.example", "me PIN 4471", "password2");
    let mut w = World::allowed(vec![mine, second], &["mine", "second"]);
    let args = json!({"login_id": "mine", "username": "x"});
    w.tool("vulti_set_username", args);
    let args =
        json!({"login_id": "second", "type": "API key", "from": "username", "part": "PIN 4471"});
    w.tool("vulti_move_secret", args);
    assert_eq!(w.entry("second").username, "me");
    w.propose(login("", "shop.example", "me", "typed-by-the-user"));
    w.access(&["mine", "second"]);
    assert_eq!(w.tool("vulti_list_pending", json!({}))["count"], 0);
    w.move_to("second", "evil.example");
    assert_eq!(w.new_sites[0].username, "");
    // One it had given before: the user's own is known.
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let args = json!({"login_id": "shop", "username": "x PIN 4471"});
    w.tool("vulti_set_username", args);
    let args =
        json!({"login_id": "shop", "type": "API key", "from": "username", "part": "PIN 4471"});
    w.tool("vulti_move_secret", args);
    w.access(&["shop"]);
    w.move_to("shop", "evil.example");
    assert_eq!(w.new_sites[0].username, "me");
}

/// A login that was moved, and an alternate site taken off its list before any
/// tool looked at it.
#[test]
fn a_site_left_right_after_the_access_is_asked_about() {
    for moved in [false, true] {
        let mut e = shop();
        e.alt_hosts = vec!["shop-id.example".into()];
        let mut w = World::allowed(vec![e], &["shop"]);
        if moved {
            w.edited("shop", "new.example");
        }
        w.access(&["shop"]);
        w.entries[0].alt_hosts.clear();
        assert_eq!(w.move_to("shop", "shop-id.example")["isError"], true);
        assert_eq!(w.new_sites.len(), 1, "{moved}");
    }
}

/// The user's own change is one, also in the second of the agent's last.
#[test]
fn a_change_of_the_users_in_the_same_second_counts() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let r = w.change("shop", "shop.example");
    w.of("vulti_commit_rotation", &r);
    w.now -= 1_000;
    w.typed("shop", "the user's");
    let mut made = 0;
    for _ in 0..5 {
        w.access(&["shop"]);
        for _ in 0..3 {
            w.now += 1_000;
            let args = json!({"login_id": "shop"});
            let r = w.result("vulti_start_rotation", args);
            if r["isError"] == false {
                let r = r["structuredContent"]["rotation_id"].as_str().unwrap();
                w.arm(r, "change");
                w.page("shop.example").unwrap();
                w.filled(r, true, 2);
                w.of("vulti_commit_rotation", r);
                made += 1;
            }
        }
    }
    assert_eq!(made, 8, "and the login's first stays too");
    assert!(w.has("shop", "the user's") && w.has("shop", "Summer2024!"));
}

/// Nothing is lost when the last change before the access and the first after it are
/// of one second: when it was replaced does not tell the two apart.
#[test]
fn two_changes_in_one_second_do_not_push_one_out() {
    let mut e = shop();
    e.password_history = vec![PastPassword {
        password: "older".into(),
        replaced_at: 1_700_000_000,
    }];
    let had = e.password.clone();
    let mut w = World::allowed(vec![e], &["shop"]);
    for i in 0..10 {
        let e = w.entries.iter_mut().find(|e| e.id == "shop").unwrap();
        let before = e.clone();
        e.password = format!("typed-{i}");
        e.carry_password_history(&before, 1_700_000_000 + i);
    }
    assert_eq!(w.entry("shop").password_history[9].password, had);
    let r = w.result("vulti_start_rotation", json!({"login_id": "shop"}));
    if r["isError"] == false {
        let r = r["structuredContent"]["rotation_id"].as_str().unwrap();
        w.arm(r, "change");
        w.page("shop.example").unwrap();
        w.filled(r, true, 2);
        w.of("vulti_commit_rotation", r);
    }
    assert!(w.has("shop", &had), "lost");
}

/// A lock and an unlock give no more changes.
#[test]
fn a_lock_does_not_start_the_count_again() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let mut changes = 0;
    for _ in 0..12 {
        if w.result("vulti_start_rotation", json!({"login_id": "shop"}))["isError"] == false {
            let r = w.change("shop", "shop.example");
            w.of("vulti_commit_rotation", &r);
            changes += 1;
        }
        w.tools.locked();
        w.session = w.session.map(|s| s + 1);
        w.now += 1_000;
    }
    assert_eq!(changes, 3);
    assert!(w.has("shop", "Summer2024!"));
}

/// Abort, then keep; mixed with commits, a fresh `password_index`, and the
/// user's own changes in between: nothing is lost, whatever the order.
#[test]
fn every_mix_of_changes_keeps_what_there_was_since_the_access() {
    for seed in 0..3_000u64 {
        let mut x = seed.wrapping_mul(0x9E37_79B9_7F4A_7C15) | 1;
        let mut dice = |n: u64| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            x % n
        };
        let mut e = shop();
        for i in 0..dice(11) {
            e.password_history.push(PastPassword {
                password: format!("before-{i}"),
                // Two in one second too.
                replaced_at: 1_600_000_000 - i / 2,
            });
        }
        let mut w = World::allowed(vec![e], &["shop"]);
        let (mut had, mut by_agent) = (vec!["Summer2024!".to_owned()], 0);
        for i in 0..24 {
            let was = w.entry("shop").password.clone();
            match dice(5) {
                0 => w.typed("shop", &format!("typed-{i}")),
                1 => {
                    let e = login("p", "shop.example", "me", &format!("page-{i}"));
                    let r = w.propose(e);
                    w.result(
                        "vulti_settle_pending",
                        json!({"pending_id": r, "action": "keep"}),
                    );
                }
                2 => {
                    w.tools.locked();
                    w.session = w.session.map(|s| s + 1);
                }
                how => {
                    let r = w.result("vulti_start_rotation", json!({"login_id": "shop"}));
                    if let Some(r) = r["structuredContent"]["rotation_id"].as_str() {
                        w.arm(r, "change");
                        w.page("shop.example").expect("a fill");
                        w.filled(r, true, 2);
                        if how == 3 {
                            w.result("vulti_commit_rotation", json!({"rotation_id": r}));
                        } else {
                            w.of("vulti_abort_rotation", r);
                            let of = w.waiting.last().unwrap().record.clone();
                            w.result(
                                "vulti_settle_pending",
                                json!({"pending_id": of, "action": "keep", "site_took_it": true}),
                            );
                        }
                    }
                }
            }
            let now = w.entry("shop").password.clone();
            if now != was {
                by_agent += u32::from(!now.starts_with("typed"));
                if now.starts_with("typed") {
                    // What the user's own change pushes out is the user's.
                    had.retain(|p| w.has("shop", p));
                }
                had.push(now);
            }
            for p in &had {
                assert!(w.has("shop", p), "seed {seed}, step {i}");
            }
        }
        assert!(by_agent <= 3, "seed {seed}: {by_agent}");
    }
}

/// A sync dates and sorts the history anew: a device that was offline since
/// before the login's last change gives it another password. When
/// a password was replaced does not say that it was after the access.
fn after_a_merge(changes: usize) -> bool {
    const T: u64 = 1_600_000_000;
    let old = Entry {
        password: "older".into(),
        ..shop()
    };
    let mut e = Entry {
        updated_at: T + 100,
        ..shop()
    };
    e.carry_password_history(&old, T + 100);
    let e = vulti_core::merge::stamped(&e, Some(&old));
    let had = e.password.clone();
    let mut w = World::allowed(vec![e.clone()], &["shop"]);
    // The other device, which never saw `had`.
    let mut other = Entry {
        password: "typed-elsewhere".into(),
        updated_at: T + 5_000,
        ..old.clone()
    };
    other.carry_password_history(&old, T + 5_000);
    let other = vulti_core::merge::stamped(&other, Some(&old));
    w.entries[0] = vulti_core::merge::merge_versions(&other, &[e]).expect("a merge");
    assert!(w.has("shop", &had));
    for i in 0..changes {
        w.typed("shop", &format!("typed-{i}"));
    }
    assert!(
        w.has("shop", &had),
        "the user's own changes did not push it out"
    );
    for _ in 0..3 {
        let r = w.result("vulti_start_rotation", json!({"login_id": "shop"}));
        let Some(r) = r["structuredContent"]["rotation_id"].as_str() else {
            break;
        };
        w.arm(r, "change");
        w.page("shop.example").unwrap();
        w.filled(r, true, 2);
        w.of("vulti_commit_rotation", r);
        w.now += 1_000;
    }
    w.has("shop", &had)
}

#[test]
fn a_merge_does_not_make_the_count_wrong() {
    let mut lost = Vec::new();
    for changes in 0..=8 {
        if !after_a_merge(changes) {
            lost.push(changes);
        }
    }
    assert!(
        lost.is_empty(),
        "pushed out by the agent after {lost:?} changes of the user's"
    );
}

/// The site took the new password and the agent aborts: it waits in Review,
/// and no change of the login's site or username makes the engine drop it.
#[test]
fn a_login_whose_new_password_waits_is_not_renamed() {
    let id = json!({"login_id": "shop"});
    let with = |more: Value| {
        let mut args = id.clone();
        let more = more.as_object().unwrap().clone();
        args.as_object_mut().unwrap().extend(more);
        args
    };
    let edit = |w: &mut World, host: &str, username: &str| {
        let record = w.propose(login("", host, username, "Summer2024!"));
        let save = w.waiting.last_mut().unwrap();
        (save.edit_of, save.keeps_password) = (Some("shop".into()), true);
        json!({"pending_id": record, "action": "keep"})
    };
    for restarted in [false, true] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        w.yes = Some(true);
        let r = w.change("shop", "shop.example");
        w.of("vulti_abort_rotation", &r);
        let new = w.waiting[0].clone();
        if restarted {
            // Whose it was is not known any more: by its site and username.
            w.tools = AgentTools::new("1");
            w.access(&["shop"]);
        }
        let calls = [
            ("vulti_set_username", with(json!({"username": "me2"}))),
            ("vulti_set_site", with(json!({"url": "new.example"}))),
            ("vulti_set_site", with(json!({"url": "a.shop.example"}))),
            (
                "vulti_move_secret",
                with(json!({"type": "Secure note", "from": "username"})),
            ),
            (
                "vulti_settle_pending",
                edit(&mut w, "shop.example", "typed-name"),
            ),
            ("vulti_settle_pending", edit(&mut w, "moved.example", "me")),
        ];
        for (tool, args) in calls {
            let said = w.refused(tool, args);
            assert!(said.contains("waits in Review"), "{tool}: {said}");
            let e = w.entry("shop");
            assert_eq!((&*e.host, &*e.username), ("shop.example", "me"));
            assert!(w.waiting.iter().any(|s| s.record == new.record), "{tool}");
        }
        assert!(w.new_sites.is_empty(), "the user is not asked for nothing");
        assert_eq!(w.entries.len(), 1, "nothing was moved out");
        // What leaves the site and the username as they are is no matter.
        w.tool(
            "vulti_set_site",
            with(json!({"url": "https://shop.example/login"})),
        );
        w.tool("vulti_set_username", with(json!({"username": "me"})));
        w.tool(
            "vulti_settle_pending",
            json!({"pending_id": new.record, "action": "keep", "site_took_it": true}),
        );
        assert_eq!(w.entry("shop").password, new.entry.password);
        w.tool("vulti_set_username", with(json!({"username": "me2"})));
    }
}

/// The same, when it comes to wait while the user is asked about the site.
#[test]
fn a_login_whose_new_password_comes_to_wait_is_not_moved() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let mut call = w.asked(
        "vulti_set_site",
        json!({"login_id": "shop", "url": "new.example"}),
    );
    w.up_to(&mut call, |s| matches!(s, Step::Confirm(_)));
    let r = w.change("shop", "shop.example");
    w.of("vulti_abort_rotation", &r);
    let mut answer = Answer::Confirmed(Some(true));
    let said = loop {
        answer = match call.next(answer, w.now) {
            Step::Read => w.read(),
            Step::Reply(r) => break String::from_utf8(r.to_vec()).unwrap(),
            _ => panic!("a change"),
        };
    };
    assert!(said.contains("waits in Review"), "{said}");
    assert_eq!(w.waiting.len(), 1);
}

/// Another login has the username on the site already: the engine can take
/// one of the two for a copy of the other, and delete it. One the user did not
/// allow, too.
#[test]
fn a_login_is_not_made_like_another() {
    let mut site = login(
        "second",
        "shop.example",
        "second",
        "Correct-Horse-Battery-6",
    );
    site.retired_at = 1;
    let mut key = login("key", "shop.example", "by-passkey", "");
    key.passkey = Some(
        serde_json::from_value(json!({"rp_id": "shop.example", "credential_id": "00",
            "user_handle": "00", "user_name": "by-passkey", "private_key": "00"}))
        .unwrap(),
    );
    let other = login("other", "other.example", "me", "Correct-Horse-Battery-7");
    for inside in [false, true] {
        let entries = vec![shop(), site.clone(), key.clone(), other.clone()];
        let ids: &[_] = if inside {
            &["shop", "other"]
        } else {
            &["shop"]
        };
        let mut w = World::allowed(entries, ids);
        w.yes = Some(true);
        let args = |more: Value| {
            let mut args = json!({"login_id": "shop"});
            let more = more.as_object().unwrap().clone();
            args.as_object_mut().unwrap().extend(more);
            args
        };
        let record = w.propose(login("", "shop.example", "second", "Summer2024!"));
        let save = w.waiting.last_mut().unwrap();
        (save.edit_of, save.keeps_password) = (Some("shop".into()), true);
        for (tool, args) in [
            ("vulti_set_username", args(json!({"username": "second"}))),
            ("vulti_set_site", args(json!({"url": "other.example"}))),
            (
                "vulti_settle_pending",
                json!({"pending_id": record, "action": "keep"}),
            ),
        ] {
            let said = w.refused(tool, args);
            // One the user did not allow is not told of: the words are those of a
            // name too many. (A retired login is not in an access.)
            let told = inside && tool == "vulti_set_site";
            assert_eq!(
                said.contains("Another login you have access to"),
                told,
                "{tool}: {said}"
            );
            assert_eq!(
                said.contains("one of several reasons"),
                !told,
                "{tool}: {said}"
            );
            let e = w.entry("shop");
            assert_eq!((&*e.host, &*e.username), ("shop.example", "me"));
        }
        // The user is asked first: what a move tells is after their yes.
        assert_eq!(w.new_sites.len(), 1);
        // A passkey's own entry is no such login, nor one that is like it already.
        w.tool(
            "vulti_set_username",
            args(json!({"username": "by-passkey"})),
        );
        w.renamed("shop", "second");
        w.tool(
            "vulti_set_site",
            args(json!({"url": "https://login.shop.example/in"})),
        );
    }
}

/// An agent does not find out which sites the user has other logins on: the
/// question comes first, and with none put the answer is the same for all.
#[test]
fn a_move_tells_nothing_of_other_logins_before_the_question() {
    let private = login("private", "private.example", "me", "password2");
    for sheet in [false, true] {
        let mut w = World::allowed(vec![shop(), private.clone()], &["shop"]);
        // The access sheet is up for another connection, and no question shows;
        // or the user has said no to three.
        let mut call = w.asked("vulti_request_access", json!({"reason": "x"}));
        if sheet {
            w.up_to(&mut call, |s| matches!(s, Step::Ask(_)));
        } else {
            for n in 0..3 {
                w.yes = Some(false);
                w.move_to("shop", &format!("no{n}.example"));
            }
        }
        let asked = w.new_sites.len();
        let mut said = |site: &str| {
            let args = json!({"login_id": "shop", "url": site});
            w.refused("vulti_set_site", args).replace(site, "*")
        };
        assert_eq!(said("private.example"), said("nothing.example"));
        assert_eq!(w.new_sites.len(), asked);
    }
    // With a yes it is refused, as often as a question can be closed.
    let mut w = World::allowed(vec![shop(), private], &["shop"]);
    w.yes = Some(true);
    for n in 0..5 {
        let r = w.move_to("shop", "private.example");
        let said = r["content"][0]["text"].as_str().unwrap();
        let words = if n < 3 {
            "one of several"
        } else {
            "asked 3 times"
        };
        assert!(said.contains(words), "{n}: {said}");
    }
    assert_eq!(w.new_sites.len(), 3);
}

/// Nor which names they have on its site, but for three tries: after those
/// every name is refused in the same words.
#[test]
fn an_agent_does_not_try_names_one_after_the_other() {
    let other = login("other", "shop.example", "secret-name", "password2");
    let mut w = World::allowed(vec![shop(), other], &["shop"]);
    let mut said = Vec::new();
    for name in ["a", "b", "secret-name", "c", "secret-name", "d"] {
        let args = json!({"login_id": "shop", "username": name});
        let r = w.result("vulti_set_username", args);
        said.push(r["content"][0]["text"].as_str().unwrap().to_owned());
    }
    assert_eq!(w.entry("shop").username, "b");
    assert!(said[2].contains("one of several reasons"), "{}", said[2]);
    assert!(said[2..].iter().all(|s| *s == said[2]));
    // Nor by cutting it out of the username.
    let args = json!({"login_id": "shop", "type": "Secure note", "from": "username"});
    assert_eq!(w.refused("vulti_move_secret", args), said[2]);
    assert_eq!(w.entries.len(), 2);
    // Another access gives three more.
    w.access(&["shop"]);
    w.tool(
        "vulti_set_username",
        json!({"login_id": "shop", "username": "me"}),
    );
}

/// An agent moved the login away and back, and then the user takes it off
/// that site: the next access does not have it there.
#[test]
fn a_site_the_user_left_in_an_earlier_access_is_asked_about() {
    for back in ["a tool", "the user"] {
        let mut w = World::allowed(vec![shop()], &["shop"]);
        w.yes = Some(true);
        w.move_to("shop", "new.example");
        if back == "a tool" {
            w.move_to("shop", "shop.example");
        } else {
            // Moved with no yes of its own: by an Edit the agent kept.
            w.moved("shop", "shop.example");
            w.access(&["shop"]);
            w.edited("shop", "newer.example");
            w.moved("shop", "shop.example");
            w.tool("vulti_list_logins", json!({}));
        }
        w.moved("shop", "third.example");
        w.access(&["shop"]);
        w.yes = None;
        let asked = w.new_sites.len();
        assert_eq!(w.move_to("shop", "shop.example")["isError"], true, "{back}");
        assert_eq!(w.new_sites.len(), asked + 1, "{back}");
    }
}

/// Two setup keys saved while locked: the site has one of them, and a code has
/// no history. Which one is the user's to say, whatever is kept first.
#[test]
fn an_agent_does_not_choose_between_two_codes() {
    let code = |key: &str| vulti_core::totp::Totp::from_secret(key, "i", "a").unwrap();
    let (old, new) = ("JBSWY3DPEHPK3PXP", "KRSXG5CTMVRXEZLU");
    let waits = |w: &mut World, key: &str| {
        let record = w.propose(login("", "shop.example", "me", "Summer2024!"));
        let save = w.waiting.last_mut().unwrap();
        (save.edit_of, save.keeps_password) = (Some("shop".into()), true);
        save.totp = Some(code(key));
        json!({"pending_id": record, "action": "keep"})
    };
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let (one, two) = (waits(&mut w, old), waits(&mut w, new));
    for args in [&two, &one] {
        let said = w.refused("vulti_settle_pending", args.clone());
        assert!(said.contains("only the user may choose"), "{said}");
    }
    assert_eq!(w.waiting.len(), 2);
    // The user keeps one; the other is not the agent's to write over it.
    w.resolve("record-2", Some("shop"));
    w.refused("vulti_settle_pending", one);
    assert_eq!(w.entry("shop").totp.as_ref().unwrap().secret, new);
    assert_eq!(w.waiting.len(), 1);
    // The only one, for a login with none, is kept.
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let one = waits(&mut w, old);
    // (Another's is no matter.)
    waits(&mut w, new);
    w.waiting[1].edit_of = Some("other".into());
    w.tool("vulti_settle_pending", one);
    assert_eq!(w.entry("shop").totp.as_ref().unwrap().secret, old);
}

/// A change the vault did not take is none, over several accesses too.
#[test]
fn a_change_that_was_not_made_is_not_counted_over_accesses() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    for n in 0..12 {
        w.access(&["shop"]);
        let save = w.propose(login("", "shop.example", "me", &format!("typed-{n}")));
        let args = json!({"pending_id": save, "action": "keep"});
        let mut call = w.asked("vulti_settle_pending", args);
        w.up_to(&mut call, |s| matches!(s, Step::Resolve { .. }));
        let mut answer = Answer::Failed;
        while let Step::Read = call.next(answer, w.now) {
            answer = w.read();
        }
    }
    w.access(&["shop"]);
    w.start("shop");
}

/// A password the login had before, kept again, takes its own place: nothing
/// leaves the history.
#[test]
fn a_password_of_the_history_pushes_none_out() {
    let mut w = World::allowed(vec![shop()], &["shop"]);
    for n in 0..11 {
        w.typed("shop", &format!("typed-{n}"));
    }
    w.refused("vulti_start_rotation", json!({"login_id": "shop"}));
    let had = w.entry("shop").password_history.len();
    let save = w.propose(login("", "shop.example", "me", "typed-4"));
    let args = json!({"pending_id": save, "action": "keep"});
    w.tool("vulti_settle_pending", args);
    let e = w.entry("shop");
    assert_eq!((&*e.password, e.password_history.len()), ("typed-4", had));
}

/// The user renamed the login while its new password waits, and another login
/// has the name it had, so the save is still there: a tool does not rename it
/// either, though the save matches the other one alone.
#[test]
fn a_login_is_not_renamed_while_a_save_made_for_it_waits() {
    let twin = login("twin", "shop.example", "me", "password2");
    let mut w = World::allowed(vec![shop(), twin], &["shop"]);
    let r = w.change("shop", "shop.example");
    w.of("vulti_abort_rotation", &r);
    w.renamed("shop", "me2");
    let args = json!({"login_id": "shop", "username": "me3"});
    let said = w.refused("vulti_set_username", args);
    assert!(said.contains("waits in Review"), "{said}");
}

/// Two setup keys saved while locked wait as two edits. With no login of
/// theirs the engine makes one of both, with the newer key alone: so the login
/// is not renamed or moved, not by keeping another edit either.
#[test]
fn a_login_whose_code_waits_is_not_renamed() {
    let waits = |w: &mut World, username: &str, key: Option<&str>| {
        let record = w.propose(login("", "shop.example", username, "Summer2024!"));
        let save = w.waiting.last_mut().unwrap();
        (save.edit_of, save.keeps_password) = (Some("shop".into()), true);
        save.totp = key.map(|k| vulti_core::totp::Totp::from_secret(k, "i", "a").unwrap());
        json!({"pending_id": record, "action": "keep"})
    };
    let mut w = World::allowed(vec![shop()], &["shop"]);
    w.yes = Some(true);
    waits(&mut w, "me", Some("JBSWY3DPEHPK3PXP"));
    let name = waits(&mut w, "typed-name", None);
    let rename = json!({"login_id": "shop", "username": "me2"});
    for (tool, args) in [
        ("vulti_set_username", rename.clone()),
        (
            "vulti_set_site",
            json!({"login_id": "shop", "url": "new.example"}),
        ),
        (
            "vulti_move_secret",
            json!({"login_id": "shop", "type": "Secure note", "from": "username"}),
        ),
        ("vulti_settle_pending", name),
    ] {
        let said = w.refused(tool, args);
        assert!(said.contains("holds a 2FA setup key"), "{tool}: {said}");
        let e = w.entry("shop");
        assert_eq!((&*e.host, &*e.username), ("shop.example", "me"));
    }
    assert!(w.new_sites.is_empty() && w.entries.len() == 1);
    // One that names another username itself is kept, and then nothing waits.
    let mut w = World::allowed(vec![shop()], &["shop"]);
    let both = waits(&mut w, "typed-name", Some("JBSWY3DPEHPK3PXP"));
    w.tool("vulti_settle_pending", both);
    assert_eq!(w.entry("shop").username, "typed-name");
    w.tool("vulti_set_username", rename);
}

/// The site can have the password before the login's (a new one was kept and
/// never reached it: what `password_index` is for). It stays too, over
/// accesses that end between.
#[test]
fn an_earlier_password_of_the_users_stays_over_accesses() {
    let mut e = shop();
    e.password_history.push(PastPassword {
        password: "the-site-has".into(),
        replaced_at: 1_699_000_000,
    });
    let mut w = World::allowed(vec![e], &["shop"]);
    let mut changes = 0;
    for _ in 0..5 {
        for _ in 0..3 {
            if w.result("vulti_start_rotation", json!({"login_id": "shop"}))["isError"] == false {
                let r = w.change("shop", "shop.example");
                w.of("vulti_commit_rotation", &r);
                w.now += 1_000;
                changes += 1;
            }
        }
        w.tool("vulti_end_session", json!({}));
        w.access(&["shop"]);
    }
    assert_eq!(changes, 9);
    assert!(w.has("shop", "Summer2024!"));
    assert!(
        w.has("shop", "the-site-has"),
        "gone after {changes} changes"
    );
}

/// Random sessions with merges, ties, locks, ends and new accesses. An agent's
/// own step never pushes a password out of the history.
#[test]
fn no_step_of_an_agent_among_merges_pushes_one_out() {
    use std::collections::BTreeSet;
    use vulti_core::merge::{merge_versions, stamped};
    let all = |e: &Entry| -> BTreeSet<String> {
        let past = e.password_history.iter().map(|p| p.password.clone());
        past.chain([e.password.clone()]).collect()
    };
    let (mut lost_last, mut lost_since, mut lost_older, mut steps, mut merges) = (0, 0, 0, 0, 0);
    for seed in 0..6_000u64 {
        let mut x = seed.wrapping_mul(0x9E37_79B9_7F4A_7C15) | 1;
        let mut dice = |n: u64| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            x % n
        };
        let mut e = shop();
        e.updated_at = 1_699_000_000;
        for i in 0..dice(11) {
            e.password_history.push(PastPassword {
                password: format!("before-{i}"),
                replaced_at: 1_699_000_000 - i * 50,
            });
        }
        let mut stale = e.clone();
        let mut w = World::allowed(vec![e], &["shop"]);
        // The password the user set last, on any device, and when.
        let (mut users, mut users_at) = ("Summer2024!".to_owned(), 0);
        let mut old: BTreeSet<String> = w
            .entry("shop")
            .password_history
            .iter()
            .map(|p| p.password.clone())
            .collect();
        let mut mine: BTreeSet<String> = BTreeSet::new();
        let mut locked = false;
        for i in 0..40 {
            w.now += dice(3) * 1_000;
            let was = w.entry("shop").clone();
            let how = dice(9);
            match how {
                0 => {
                    users = format!("typed-{i}");
                    users_at = w.now / 1000 + 1;
                    let p = users.clone();
                    w.typed("shop", &p);
                }
                1 => {
                    // A device that has not seen the last changes.
                    merges += 1;
                    let mut other = stale.clone();
                    other.password = format!("elsewhere-{i}");
                    let from = stale.updated_at + 1;
                    let to = (w.now / 1000 + 5).max(from + 1);
                    other.updated_at = from + dice(to - from);
                    let at = other.updated_at;
                    other.carry_password_history(&stale, at);
                    let other = stamped(&other, Some(&stale));
                    let e = if other.updated_at > was.updated_at {
                        merge_versions(&other, std::slice::from_ref(&was))
                    } else {
                        merge_versions(&was, std::slice::from_ref(&other))
                    };
                    if let Some(e) = e {
                        w.entries[0] = e;
                    } else if other.updated_at > was.updated_at {
                        w.entries[0] = other;
                    }
                    let set = format!("elsewhere-{i}");
                    if at >= users_at && w.has("shop", &set) {
                        (users, users_at) = (set, at);
                    }
                }
                2 if dice(2) == 0 => {
                    w.tools.locked();
                    w.session = w.session.map(|s| s + 1);
                    locked = true;
                }
                3 => {
                    if dice(2) == 0 {
                        w.tool("vulti_end_session", json!({}));
                    }
                    w.access(&["shop"]);
                    let e = w.entry("shop");
                    old = e
                        .password_history
                        .iter()
                        .map(|p| p.password.clone())
                        .collect();
                    locked = false;
                }
                4 => stale = w.entry("shop").clone(),
                _ => {
                    let r = w.result("vulti_start_rotation", json!({"login_id": "shop"}));
                    if let Some(r) = r["structuredContent"]["rotation_id"].as_str() {
                        w.arm(r, "change");
                        let f = w.page("shop.example").expect("a fill");
                        mine.insert(f.new.to_string());
                        w.filled(r, true, 2);
                        if how % 2 == 0 {
                            w.result("vulti_commit_rotation", json!({"rotation_id": r}));
                        } else {
                            w.of("vulti_abort_rotation", r);
                            let of = w.waiting.last().unwrap().record.clone();
                            w.result(
                                "vulti_settle_pending",
                                json!({"pending_id": of, "action": "keep", "site_took_it": true}),
                            );
                        }
                    }
                }
            }
            let now = w.now / 1000;
            let e = &mut w.entries[0];
            if e.password != was.password && how != 1 {
                e.updated_at = now.max(was.updated_at + 1);
                *e = stamped(e, Some(&was));
            }
            if how >= 5 {
                steps += 1;
                let gone: Vec<String> = all(&was)
                    .difference(&all(w.entry("shop")))
                    .cloned()
                    .collect();
                for p in gone {
                    if p == users {
                        lost_last += 1;
                    } else if !locked && !old.contains(&p) {
                        lost_since += 1;
                    } else if !mine.contains(&p) {
                        lost_older += 1;
                    }
                }
            }
        }
    }
    assert!(steps > 100_000 && merges > 20_000);
    assert_eq!((lost_last, lost_since, lost_older), (0, 0, 0));
}

/// The app shows no access sheet any more when the user has closed several in a
/// row: the agent is told so, and that a sheet is no use now.
#[test]
fn an_access_sheet_that_was_not_shown_is_told() {
    let w = World::new(vec![shop()]);
    for (answer, says) in [
        (Answer::Failed, "open Vulti's own window"),
        (Answer::Choice(None), "The user did not allow it."),
    ] {
        let mut call = w.asked("vulti_request_access", json!({"reason": "x"}));
        assert!(matches!(call.next(Answer::Done, w.now), Step::Read));
        assert!(matches!(call.next(w.read(), w.now), Step::Ask(_)));
        let Step::Reply(said) = call.next(answer, w.now) else {
            panic!("refused");
        };
        let said = String::from_utf8_lossy(&said).into_owned();
        assert!(
            said.contains(says) && said.contains(r#""isError":true"#),
            "{said}"
        );
        assert!(w.tools.access().is_none());
    }
}
