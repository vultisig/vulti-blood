//! What an AI agent on this computer may do with the vault (SPEC.md 6.22):
//! the tools as its MCP client calls them, over a vault in memory, with the
//! user's answers and the browser extension's part played here.

use serde_json::{json, Value};
use vulti_core::agent_tools::{
    AfterSubmit, AgentTools, Answer, Ask, Call, Choice, Fill, Pending, Report, Step, Vault,
    ABANDON_MS, ARM_MS,
};
use vulti_core::sites::site_of_login;
use vulti_core::vault::{Entry, PastPassword};
use zeroize::Zeroizing;

#[derive(Default)]
struct Save {
    record: String,
    entry: Entry,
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
            edit: false,
            saved_at: s.entry.updated_at,
            matches: self.matches(&s.entry),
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
        });
        record
    }

    fn resolve(&mut self, record: &str, keep_for: Option<&str>) {
        let i = self.waiting.iter().position(|s| s.record == record);
        let save = self.waiting.remove(i.expect("a pending save"));
        if let Some(id) = keep_for {
            let e = self.entries.iter_mut().find(|e| e.id == id).unwrap();
            let old = e.clone();
            e.password = save.entry.password.clone();
            e.updated_at += 1;
            e.carry_password_history(&old, self.now / 1000);
        }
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
