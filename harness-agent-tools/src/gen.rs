//! Random sessions; the scripted attacks are in `scripts.rs`.

use crate::Rng;
use serde_json::{json, Value};

const HOSTS: &[&str] = &[
    "shop.example", "www.shop.example", "login.shop.example", "bank.co.uk", "me.github.io", "you.github.io", "localhost", "10.0.0.1",
    "evil.example", "shop-id.example",
];
const PAGES: &[&str] = &[
    "shop.example", "www.shop.example", "account.shop.example", "bank.co.uk", "me.github.io", "you.github.io", "evil.github.io", "localhost",
    "10.0.0.1", "bank.com", "evil.example", "shop-id.example", "shop.example.evil.example", "not a host", "",
];
const USERS: &[&str] = &["me", "you@mail.example", "", "me PIN 4471", "Tiger!"];
const NOTES: &[&str] = &[
    "", "2FA by text", "recovery: ask support\n2FA: JBSW Y3DP EHPK 3PXP", "seed: alpha beta gamma\n\n\napi key: K-123", "otpauth://totp/a?secret=JBSWY3DPEHPK3PXP",
    " spaced ", "naïve ünï 🦊",
];
const LABELS: &[&str] = &["", "", "finance", "Pet care"];
const PASSWORDS: &[&str] = &["Summer2024!", "password1", "correct-Horse-battery-Staple-99", "hT8@qL2!zR5w#Kd9", "seed-pass", ""];
const URLS: &[&str] = &[
    "https://login.new.example/signin?x=1", "new.example", "https://forum.example/index.php?action=login&sid=9f8e7d6c5b", "evil.example",
    "https://evil.example/shop.example", "not a site", "x", "localhost", "www.shop.example", "shop.example", "http://user:pw@shop.example/login",
    "https://you.github.io/", "me.github.io", "https://bank.com../login", "https://SHOP.example.", "ftp://a.example/x", "", "10.0.0.1:8080", "https://[::1]/",
];
const TITLES: &[&str] = &["", " ", "Wallet", " My  key ", "naïve 🦊"];

pub struct Session {
    pub rng: Rng,
    ids: usize,
    vault_b: bool,
    locked: bool,
    vaults: [bool; 2],
    /// Weird messages too.
    pub odd: bool,
    /// Ops to come, the next one last.
    queue: Vec<(Value, Option<String>)>,
    /// Where each login is, as far as the ops say.
    hosts: Vec<String>,
    /// And whose, as it was made.
    users: Vec<String>,
}

impl Session {
    pub fn new(seed: u64) -> Self {
        let mut rng = Rng(seed);
        let odd = rng.one_in(3);
        Self { rng, ids: 0, vault_b: false, locked: true, vaults: [false; 2], odd, queue: Vec::new(), hosts: Vec::new(), users: Vec::new() }
    }

    pub fn entry(&mut self) -> Value {
        self.ids += 1;
        let r = &mut self.rng;
        let updated = 1_700_000_000 - r.below(3) as u64 * 40_000_000 + r.below(1000) as u64;
        let mut e = json!({"id": format!("e{:030}", self.ids), "host": r.of(HOSTS), "username": r.of(USERS), "password": r.of(PASSWORDS), "notes": r.of(NOTES),
            "quick": r.one_in(2), "created": 1_600_000_000, "updated": updated, "label": r.of(LABELS)});
        if r.one_in(4) {
            e["totp"] = "JBSWY3DPEHPK3PXP".into();
        }
        if r.one_in(3) {
            let n = if r.one_in(4) { 7 + r.below(4) } else { 1 + r.below(2) };
            e["history"] = (1..=n).map(|i| format!("earlier-Password-{i}")).collect::<Vec<_>>().into();
        }
        if r.one_in(4) {
            e["page"] = r.of(&["https://shop.example/login", "https://evil.example/login", "https://me.github.io/in?sid=99999999999", "junk"]).into();
        }
        if r.one_in(4) {
            e["alts"] = json!([r.of(&["shop-id.example", "evil.github.io", "new.example"])]);
        }
        if r.one_in(5) {
            e["second"] = json!(["sms", "+1 555 0100"]);
        }
        self.hosts.push(crate::world::text(&e, "host").into());
        self.users.push(crate::world::text(&e, "username").into());
        match r.below(16) {
            0 => e["retired"] = 1_650_000_000.into(),
            1 => e["deleted"] = true.into(),
            2 => {
                e["item"] = "note".into();
                for k in ["host", "username", "password"] {
                    e[k] = "".into();
                }
            }
            3 => e["passkey"] = true.into(),
            _ => {}
        }
        e
    }

    fn id(&mut self) -> String {
        let r = &mut self.rng;
        match r.below(12) {
            0 => format!("«E{}»", 1 + r.below(3)),
            1 if self.odd => "nope".into(),
            _ => format!("e{:030}", 1 + r.below(self.ids.max(1))),
        }
    }

    fn rotation(&mut self) -> String {
        if self.odd && self.rng.one_in(20) {
            return "nope".into();
        }
        // The latest are the ones still open.
        format!("«R{}»", 1 + self.rng.below(6))
    }

    fn record(&mut self) -> String {
        format!("record-{}", 1 + self.rng.below(4) + if self.vault_b { 1000 } else { 0 })
    }

    fn unlock(&mut self, b: bool) -> Value {
        self.vault_b = b;
        self.locked = false;
        let name = if b { "B" } else { "A" };
        if std::mem::replace(&mut self.vaults[b as usize], true) {
            return json!({"op": "unlock", "vault": name});
        }
        let n = 1 + self.rng.below(5);
        let entries: Vec<Value> = (0..n).map(|_| self.entry()).collect();
        json!({"op": "unlock", "vault": name, "entries": entries})
    }

    fn choice(&mut self) -> Value {
        if self.rng.one_in(8) {
            return json!({"op": "choice", "ids": null});
        }
        let ids: Vec<String> = (1..=self.ids).filter(|_| !self.rng.one_in(4)).map(|i| format!("e{i:030}")).collect();
        let minutes = [30, 30, 5, 0, 60, 20_000][self.rng.below(6)];
        json!({"op": "choice", "ids": ids, "minutes": minutes})
    }

    pub fn start(&mut self) -> Vec<(Value, Option<String>)> {
        let mut out = vec![(json!({"op": "new", "now": 1_700_000_000_000u64 + self.rng.below(1000) as u64 * 1000}), None)];
        out.push((self.unlock(false), None));
        out.push((self.choice(), None));
        let yes = [Value::Bool(true), Value::Bool(true), Value::Bool(false), Value::Null][self.rng.below(4)].clone();
        out.push((json!({"op": "yes", "yes": yes}), None));
        out.push(self.tool("vulti_request_access", json!({"reason": "Change weak passwords"})));
        out
    }

    pub fn tool(&mut self, name: &str, mut args: Value) -> (Value, Option<String>) {
        if self.odd && self.rng.one_in(8) {
            // An argument of another kind, or one gone.
            if let Some(o) = args.as_object_mut().filter(|o| !o.is_empty()) {
                let k = o.keys().nth(self.rng.below(o.len())).unwrap().clone();
                match self.rng.below(5) {
                    0 => drop(o.remove(&k)),
                    1 => drop(o.insert(k, Value::Null)),
                    2 => drop(o.insert(k, 5.into())),
                    3 => drop(o.insert(k, "".into())),
                    _ => drop(o.insert(k, json!([1]))),
                }
            }
        }
        let m = json!({"jsonrpc": "2.0", "id": self.rng.below(100), "method": "tools/call", "params": {"name": name, "arguments": args}});
        (json!({"op": "frame"}), Some(m.to_string()))
    }

    fn kind(&mut self) -> &'static str {
        self.rng.of(&["Private key", "API key", "Secure note", "Secure note", "Password"])
    }

    /// One login taken through a rotation or a check, as an agent would, with something in the way now and then.
    fn flow(&mut self) {
        let i = self.rng.below(self.ids);
        let id = format!("e{:030}", i + 1);
        let mut ops = Vec::new();
        if self.rng.one_in(3) {
            let (url, host) = [("https://login.new.example/signin?x=1", "login.new.example"), ("evil.example", "evil.example"), ("shop.example", "shop.example"),
                ("https://you.github.io/", "you.github.io"), ("me.github.io", "me.github.io"), ("localhost", "localhost")][self.rng.below(6)];
            self.hosts[i] = host.into();
            ops.push(self.tool("vulti_set_site", json!({"login_id": id, "url": url})));
        }
        let check = self.rng.one_in(4);
        if check {
            let pending = self.rng.one_in(6);
            ops.push(self.tool("vulti_check_signin", json!({"login_id": id, "pending": pending})));
        } else {
            ops.push(self.tool("vulti_start_rotation", json!({"login_id": id})));
        }
        for _ in 0..1 + self.rng.below(3) {
            if !check {
                let form = self.rng.of(&["login", "change", "change"]);
                ops.push(self.tool("vulti_arm_fill", json!({"rotation_id": "«R*»", "form": form})));
            }
            if self.rng.one_in(8) {
                let next = self.next();
                ops.push(next);
            }
            let host = if self.rng.one_in(8) { "shop-id.example".into() } else { self.hosts[i].clone() };
            ops.push((json!({"op": "fill", "host": host}), None));
            if !self.rng.one_in(4) {
                let new = [0, 1, 2][self.rng.below(3)];
                let report = json!({"username": true, "current": !self.rng.one_in(5), "new": new, "code": self.rng.one_in(3)});
                ops.push((json!({"op": "filled", "rotation": "«R*»", "report": report}), None));
            }
        }
        let end = self.rng.of(&["vulti_commit_rotation", "vulti_commit_rotation", "vulti_abort_rotation", "vulti_rotation_status", ""]);
        if !end.is_empty() {
            ops.push(self.tool(end, json!({"rotation_id": "«R*»"})));
        }
        ops.reverse();
        self.queue.extend(ops);
    }

    /// One login's password changed again and again, the user changing it too now and then.
    fn rounds(&mut self) {
        let i = self.rng.below(self.ids);
        let id = format!("e{:030}", i + 1);
        let mut ops = Vec::new();
        for n in 0..4 + self.rng.below(24) {
            ops.push((json!({"op": "clock", "add": 1000}), None));
            if self.rng.one_in(3) {
                ops.push((json!({"op": "typed", "id": id, "password": format!("typed-Password-{}-{n}", self.rng.below(1000))}), None));
                continue;
            }
            ops.push(self.tool("vulti_start_rotation", json!({"login_id": id})));
            ops.push(self.tool("vulti_arm_fill", json!({"rotation_id": "«R*»", "form": "change"})));
            ops.push((json!({"op": "fill", "host": self.hosts[i]}), None));
            ops.push((json!({"op": "filled", "rotation": "«R*»", "report": {"username": false, "current": true, "new": 2, "code": false}}), None));
            let end = self.rng.of(&["vulti_commit_rotation", "vulti_commit_rotation", "vulti_commit_rotation", "vulti_abort_rotation"]);
            ops.push(self.tool(end, json!({"rotation_id": "«R*»"})));
            if self.rng.one_in(20) {
                ops.push(self.tool("vulti_request_access", json!({"reason": "again"})));
            }
        }
        ops.reverse();
        self.queue.extend(ops);
    }

    /// The next op.
    pub fn next(&mut self) -> (Value, Option<String>) {
        if self.queue.is_empty() && self.rng.one_in(8) {
            self.flow();
        }
        if self.queue.is_empty() && self.rng.one_in(100) {
            self.rounds();
        }
        if let Some(op) = self.queue.pop() {
            return op;
        }
        let plain = |v: Value| (v, None);
        if self.rng.one_in(30) {
            let id = self.id();
            let to = if self.rng.one_in(2) { ("host", self.rng.of(HOSTS)) } else { ("username", self.rng.of(USERS)) };
            return plain(json!({"op": "put", "id": id, (to.0): to.1}));
        }
        match self.rng.below(46) {
            0 => {
                self.locked = true;
                plain(json!({"op": "lock"}))
            }
            1 | 2 if self.locked => {
                let other = self.rng.one_in(4);
                plain(self.unlock(self.vault_b ^ other))
            }
            1 => {
                let v = self.unlock(self.vault_b);
                plain(v)
            }
            2 => plain(json!({"op": "clock", "add": ([1000, 30_000, 121_000, 901_000, 31 * 60_000][self.rng.below(5)])})),
            3 => plain(json!({"op": "end"})),
            4 => plain(self.choice()),
            5 => plain(json!({"op": "yes", "yes": ([Value::Bool(true), Value::Bool(false), Value::Null][self.rng.below(3)])})),
            6 | 7 => self.tool("vulti_request_access", json!({"reason": "again"})),
            8 => {
                let of = self.rng.below(self.ids);
                let mut e = self.entry();
                let propose = !self.rng.one_in(3);
                if propose {
                    if !self.rng.one_in(4) {
                        // For a login there is.
                        (e["host"], e["username"]) = (self.hosts[of].clone().into(), self.users[of].clone().into());
                    }
                    match self.rng.below(4) {
                        0 | 1 => e["agent"] = true.into(),
                        2 => {
                            e["edit"] = e["username"].clone();
                            e["keeps"] = self.rng.one_in(2).into();
                            if self.rng.one_in(3) {
                                e["username"] = self.rng.of(USERS).into();
                            }
                        }
                        _ => {}
                    }
                    e["password"] = format!("proposed-Password-{}", self.ids).into();
                }
                plain(json!({"op": if propose { "propose" } else { "save" }, "entry": e}))
            }
            9 => {
                let id = self.id();
                plain(json!({"op": "alts", "id": id, "alts": [self.rng.of(&["shop-id.example", "evil.example", "new.example"])]}))
            }
            10 => {
                let id = self.id();
                let keep = if self.rng.one_in(2) { json!(id) } else { Value::Null };
                plain(json!({"op": "resolve", "record": self.record(), "keep": keep}))
            }
            11..=15 => {
                let id = self.id();
                let mut a = json!({"login_id": id});
                if self.rng.one_in(3) {
                    a["kind"] = self.rng.of(&["words", "characters", "digits"]).into();
                    a["length"] = [0, 4, 12, 20, 99][self.rng.below(5)].into();
                    a["symbols"] = self.rng.one_in(2).into();
                }
                if self.rng.one_in(4) {
                    a["password_index"] = [0, 1, 2, 5, -1][self.rng.below(5)].into();
                }
                self.tool("vulti_start_rotation", a)
            }
            16..=20 => {
                let r = self.rotation();
                let form = if self.rng.one_in(30) { "both" } else { self.rng.of(&["login", "change"]) };
                self.tool("vulti_arm_fill", json!({"rotation_id": r, "form": form}))
            }
            21..=25 => {
                let host = self.rng.of(PAGES);
                plain(json!({"op": "fill", "host": host}))
            }
            26..=29 => {
                let r = self.rotation();
                let mut report = json!({"username": self.rng.one_in(2), "current": self.rng.one_in(2), "new": ([0, 0, 1, 2][self.rng.below(4)]), "code": self.rng.one_in(4)});
                if self.rng.one_in(4) {
                    report["reason"] = "no_fields".into();
                }
                if self.rng.one_in(3) {
                    report["after"] = json!([self.rng.one_in(2), self.rng.one_in(2), self.rng.one_in(2)]);
                }
                plain(json!({"op": "filled", "rotation": r, "report": report}))
            }
            30 => {
                let r = self.rotation();
                self.tool("vulti_rotation_status", json!({"rotation_id": r}))
            }
            31 | 32 => {
                let r = self.rotation();
                self.tool("vulti_commit_rotation", json!({"rotation_id": r}))
            }
            33 | 34 => {
                let r = self.rotation();
                self.tool("vulti_abort_rotation", json!({"rotation_id": r}))
            }
            35 | 36 => {
                let id = self.id();
                { let a = json!({"login_id": id, "password_index": ([0, 0, 1, 2, 9][self.rng.below(5)]), "pending": self.rng.one_in(3)}); self.tool("vulti_check_signin", a) }
            }
            37 => self.tool("vulti_list_pending", json!({})),
            38 => {
                let action = self.rng.of(&["keep", "discard"]);
                { let a = json!({"pending_id": self.record(), "action": action, "site_took_it": self.rng.one_in(2)}); self.tool("vulti_settle_pending", a) }
            }
            39 | 40 => {
                let (id, url) = (self.id(), self.rng.of(URLS));
                self.tool("vulti_set_site", json!({"login_id": id, "url": url}))
            }
            41 => {
                let (id, user) = (self.id(), self.rng.of(&["me", " me ", "you@mail.example", "a\nb", "", "naïve 🦊"]));
                self.tool("vulti_set_username", json!({"login_id": id, "username": user}))
            }
            42 => {
                let id = self.id();
                match self.rng.below(3) {
                    0 => {
                        let (m, d) = (self.rng.of(&["", "sms", "app", "pigeon"]), self.rng.of(&["", " +1 555 ", "x"]));
                        self.tool("vulti_set_second_factor", json!({"login_id": id, "second_factor": m, "second_factor_detail": d}))
                    }
                    1 => {
                        let l = self.rng.of(&["", "Home", "finance", "  Pet   care ", "ppppppppppppppppppppppppppppp"]);
                        self.tool("vulti_set_label", json!({"login_id": id, "label": l}))
                    }
                    _ => {
                        let (a, w) = (self.rng.of(&["2FA by\ntext", " ", "x", "2FA by text"]), self.rng.of(NOTES));
                        let args = if self.rng.one_in(2) { json!({"login_id": id, "add": a}) } else { json!({"login_id": id, "replace": a, "was": w}) };
                        self.tool("vulti_note", args)
                    }
                }
            }
            43 => {
                let (id, kind) = (self.id(), self.kind());
                let title = self.rng.of(TITLES);
                match self.rng.below(5) {
                    0 => self.tool("vulti_convert", json!({"login_id": id, "type": kind, "title": title})),
                    1 => { let a = json!({"type": kind, "title": title, "text": self.rng.of(&["infura: x", " ", "y"])}); self.tool("vulti_add_secret", a) },
                    2 => { let a = if self.rng.one_in(2) { json!({"login_id": id}) } else { json!({"entry_id": format!("«E{}»", 1 + self.rng.below(3))}) }; self.tool("vulti_retire", a) },
                    _ => {
                        let mut a = json!({"login_id": id, "type": if self.rng.one_in(3) { "Code" } else { kind }, "retire": self.rng.one_in(4)});
                        if self.rng.one_in(2) {
                            a["title"] = title.into();
                        }
                        if self.rng.one_in(2) {
                            a["from"] = self.rng.of(&["notes", "username", "password"]).into();
                        }
                        if self.rng.one_in(2) {
                            a["part"] = self.rng.of(&["JBSW Y3DP EHPK 3PXP", "seed: alpha beta gamma", "PIN 4471", "a", "", "not there"]).into();
                        }
                        self.tool("vulti_move_secret", a)
                    }
                }
            }
            44 => {
                let mut a = json!({});
                if self.rng.one_in(2) {
                    a["site"] = self.rng.of(&["SHOP", "git", " bank ", ""]).into();
                }
                if self.rng.one_in(2) {
                    a["problem"] = self.rng.of(&["any", "weak", "reused", "old", "bad", ""]).into();
                }
                if self.rng.one_in(3) {
                    a["label"] = self.rng.of(&["none", "FINANCE", "pet care", "", "ppppppppppppppppppppppppppppp"]).into();
                }
                if self.rng.one_in(3) {
                    a["offset"] = [0, 1, 2, 50, -3][self.rng.below(5)].into();
                    a["limit"] = [0, 1, 2, 5000][self.rng.below(4)].into();
                }
                self.tool("vulti_list_logins", a)
            }
            _ => {
                if self.rng.one_in(3) {
                    return self.tool("vulti_end_session", json!({}));
                }
                let m = self.rng.of(&[
                    r#"{"id":1,"method":"ping"}"#, r#"{"id":1.50,"method":"ping"}"#, r#"{"method":"ping"}"#, r#"{"id":null,"method":"tools/call","params":{"name":"vulti_end_session"}}"#,
                    r#"{"id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05"}}"#, r#"{"id":1,"method":"tools/list"}"#, r#"{"id":[1, "a"],"method":"nope"}"#,
                    r#"{"id":1,"method":"tools/call"}"#, r#"{"id":1,"method":"tools/call","params":{"name":"vulti_get_password","arguments":{}}}"#, "{\"id\":1", "[]", "{\"id\":01}", "",
                    r#"{"id":1,"id":2,"method":"ping"}"#, r#"{"id":1,"method":5}"#,
                ]);
                (json!({"op": "frame"}), Some(m.into()))
            }
        }
    }
}
