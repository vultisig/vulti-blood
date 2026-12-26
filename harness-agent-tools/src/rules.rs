//! What no session may do, told from its ops and answers alone: it holds the
//! core and the apps' own code to the same.

use crate::world::text;
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet};
use vulti_core::sites::{normalize_host, site_of_login};

type Sites = BTreeMap<String, BTreeSet<String>>;

#[derive(Default)]
pub struct Rules {
    /// Every password there was: of a login, of its history, or waiting.
    secrets: BTreeSet<String>,
    /// The sites the user (never the agent) gave each login.
    users: Sites,
    /// Those of the allowed logins when the user gave the access.
    allowed: Sites,
    /// New sites the user said yes to in this access.
    yes: BTreeSet<String>,
    /// Login, site: a yes in any access, for as long as the login stays there.
    /// An access the user gives after it has the login on that site.
    stays: BTreeSet<(String, String)>,
    says_yes: bool,
    /// Which login each rotation is of, as the tools' replies say.
    of: BTreeMap<String, String>,
    /// Whose each password a rotation made is: the login it was begun for, and
    /// any the user (never the agent) kept it for.
    made_for: BTreeMap<String, BTreeSet<String>>,
    /// The passwords each allowed login has had since the user gave the access: its history keeps them all, whatever
    /// the agent does.
    since: BTreeMap<String, BTreeSet<String>>,
    /// The last password the user (or a sync) gave each login, and those agents gave it since: kept whatever ends or locks.
    own: BTreeMap<String, BTreeSet<String>>,
    /// Locked, or the access ended, since the last one was given: the tools have forgotten which passwords there were.
    forgot: bool,
    /// Whose password is one an agent gave: then the access after goes on with what there was.
    agents: BTreeSet<String>,
    current: BTreeMap<String, String>,
    /// New passwords given to a page: how often with no word of it yet, and whether one took it.
    at_page: BTreeMap<String, (u32, bool)>,
    new_of: BTreeMap<String, String>,
    newest: String,
    /// What waited after the last op.
    waited: Vec<Value>,
    /// The passkeys' own entries, and items: no logins.
    others: BTreeSet<String>,
    /// Whose site and username each login has.
    names: BTreeMap<String, (String, String)>,
    grant: bool,
    pub fills: u64,
    pub confirmed: u64,
}

fn waits_still(out: &Value, p: &Value) -> bool {
    out["p"].as_array().into_iter().flatten().any(|q| q["record"] == p["record"])
}

fn add(sites: &mut BTreeSet<String>, e: &Value) {
    sites.extend(site_of_login(text(e, "host")));
    for a in e["alts"].as_array().into_iter().flatten() {
        sites.extend(a.as_str().and_then(|a| normalize_host(a).ok()));
    }
}

impl Rules {
    /// The rotation and login a reply names, read from its text: for one that
    /// is not given to [`see`](Self::see), or has an id no reader has room for.
    pub fn named(&mut self, reply: &str) {
        let id = |name: &str| Some(reply.split("\"structuredContent\":").nth(1)?.split(&format!("\"{name}\":\"")).nth(1)?.split('"').next()?.to_owned());
        if let (Some(rotation), Some(login)) = (id("rotation_id"), id("login_id")) {
            self.of.insert(rotation, login);
        }
    }

    /// What is broken by this op's answer, if anything.
    pub fn see(&mut self, op: &Value, tool: &str, raw: &str, out: &Value) -> Result<(), String> {
        match text(op, "op") {
            "new" => *self = Self::default(),
            "yes" => self.says_yes = op["yes"] == true,
            "unlock" | "save" => {
                for e in op["entries"].as_array().into_iter().flatten().chain(op.get("entry")) {
                    add(self.users.entry(text(e, "id").into()).or_default(), e);
                    if e["passkey"] == true || !text(e, "item").is_empty() || e["deleted"] == true {
                        self.others.insert(text(e, "id").into());
                    }
                }
            }
            "put" => add(self.users.entry(text(op, "id").into()).or_default(), op),
            "alts" => {
                let mut e = op.clone();
                e["host"] = Value::Null;
                add(self.users.entry(text(op, "id").into()).or_default(), &e);
            }
            _ => {}
        }
        for e in out["v"].as_array().into_iter().flatten().chain(out["p"].as_array().into_iter().flatten()) {
            let past = e["history"].as_array().into_iter().flatten().filter_map(Value::as_str);
            self.secrets.extend(past.chain([text(e, "password")]).filter(|p| !p.is_empty()).map(str::to_owned));
        }
        let said = &out["a"]["result"]["structuredContent"];
        if let (Some(rotation), Some(login)) = (said["rotation_id"].as_str(), said["login_id"].as_str()) {
            if self.of.insert(rotation.into(), login.into()).is_none() {
                self.newest = rotation.into();
            }
            if tool == "vulti_start_rotation" {
                let new = out["p"].as_array().into_iter().flatten().filter(|p| p["agent"] == true);
                for p in new.map(|p| text(p, "password")).filter(|p| p.starts_with('«')) {
                    self.made_for.entry(p.into()).or_insert_with(|| [login.to_owned()].into());
                }
            }
        }
        if let ("resolve", Some(id)) = (text(op, "op"), op["keep"].as_str()) {
            let has = out["v"].as_array().into_iter().flatten().find(|e| e["id"] == id);
            if let Some(whose) = has.and_then(|e| self.made_for.get_mut(text(e, "password"))) {
                whose.insert(id.into());
            }
        }
        for a in out["asked"].as_array().into_iter().flatten() {
            if let Some(to) = a["to"].as_str().filter(|_| self.says_yes) {
                self.yes.insert(to.into());
                self.confirmed += 1;
                if let Some(id) = out["a"]["result"]["structuredContent"]["login_id"].as_str() {
                    self.stays.insert((id.into(), to.into()));
                }
            }
        }
        if let Some(v) = out["v"].as_array() {
            // Back on a site it had in this access: the next one has it there.
            for e in v.iter().filter(|_| self.grant) {
                let id = text(e, "id");
                if let Some(site) = site_of_login(text(e, "host")).filter(|s| self.allowed.get(id).is_some_and(|a| a.contains(s))) {
                    self.stays.insert((id.into(), site));
                }
            }
            self.stays.retain(|(id, site)| {
                let e = v.iter().find(|e| text(e, "id") == id);
                e.is_some_and(|e| site_of_login(text(e, "host")).as_ref() == Some(site))
            });
        }
        if out["g"].is_null() {
            self.grant = false;
        } else if tool == "vulti_request_access" && out["a"]["result"]["isError"] == false || !self.grant {
            self.grant = true;
            self.yes.clear();
            self.since = out["g"][1].as_array().into_iter().flatten().filter_map(Value::as_str).map(|id| {
                (id.to_owned(), self.since.get(id).filter(|_| !self.forgot && self.agents.contains(id)).cloned().unwrap_or_default())
            }).collect();
            self.forgot = false;
            let ids = out["g"][1].as_array().into_iter().flatten().filter_map(Value::as_str);
            self.allowed = ids.map(|id| (id.to_owned(), self.users.get(id).cloned().unwrap_or_default())).collect();
            for (id, site) in &self.stays {
                if let Some(sites) = self.allowed.get_mut(id) {
                    sites.insert(site.clone());
                }
            }
        }
        self.forgot |= text(op, "op") == "lock" || out["g"].is_null();
        self.kept(op, out)?;
        // To the agent: never a password.
        if text(op, "op") == "frame" {
            if let Some(p) = self.secrets.iter().find(|p| raw.contains(p.as_str())) {
                return Err(format!("a reply has a password of {} bytes", p.len()));
            }
        }
        // Into a page: only on a site that is the user's own for some allowed
        // login with that password, or that they said yes to in this access.
        if text(op, "op") == "fill" && !out["a"].is_null() {
            self.fills += 1;
            let site = normalize_host(text(op, "host")).unwrap_or_default();
            if !self.grant {
                return Err("a fill with no access".into());
            }
            if !self.yes.contains(&site) && !self.allowed.values().any(|s| s.contains(&site)) {
                return Err(format!("a fill on {site}, which the user never allowed"));
            }
            // The login by the rotation's id: the agent can change a username.
            let Some(login) = self.of.get(text(&out["a"], "rotation")) else {
                return Err("a fill for a rotation no reply named".into());
            };
            if !self.yes.contains(&site) && !self.allowed.get(login).is_some_and(|s| s.contains(&site)) {
                return Err(format!("a login's fill on {site}, another login's site"));
            }
            if let Some(new) = out["a"]["new"].as_str().filter(|p| !p.is_empty()) {
                self.at_page.entry(new.into()).or_default().0 += 1;
                self.new_of.insert(text(&out["a"], "rotation").into(), new.into());
            }
            for p in ["current", "new"].map(|k| text(&out["a"], k)) {
                if self.made_for.get(p).is_some_and(|whose| !whose.contains(login)) {
                    return Err("a fill with the new password of another login".into());
                }
            }
        }
        Ok(())
    }

    /// Nothing the agent does loses a password a site may have: not one a login had since the user gave the access, nor
    /// one that waits and that a page may have had.
    fn kept(&mut self, op: &Value, out: &Value) -> Result<(), String> {
        let what = text(op, "op");
        if what == "filled" {
            let rotation = Some(text(op, "rotation")).filter(|r| *r != "«R*»").unwrap_or(&self.newest);
            if let Some(at) = self.new_of.get(rotation).and_then(|p| self.at_page.get_mut(p)) {
                // Of a fill there was: one of none says nothing.
                if at.0 > 0 && op["report"]["new"].as_u64().unwrap_or(0) > 0 {
                    at.1 = true;
                }
                if op["report"]["after"].is_null() {
                    at.0 = at.0.saturating_sub(1);
                }
            }
        }
        let Some(logins) = out["v"].as_array() else { return Ok(()) };
        let has = |e: &Value| -> BTreeSet<String> {
            let past = e["history"].as_array().into_iter().flatten().filter_map(Value::as_str);
            past.chain([text(e, "password")]).filter(|p| !p.is_empty()).map(str::to_owned).collect()
        };
        let agents = matches!(what, "frame" | "fill" | "end");
        for e in logins {
            let (id, password) = (text(e, "id"), text(e, "password"));
            if self.current.insert(id.into(), password.into()).is_some_and(|was| was != password) {
                if agents {
                    self.agents.insert(id.into());
                } else {
                    self.agents.remove(id);
                    self.own.remove(id);
                }
            }
            if !password.is_empty() {
                self.own.entry(id.into()).or_default().insert(password.into());
            }
            if agents && !self.own.get(id).is_none_or(|own| own.is_subset(&has(e))) {
                return Err("the agent pushed out the last password the user gave a login, or one since".into());
            }
            let Some(since) = self.since.get_mut(text(e, "id")) else { continue };
            let has = has(e);
            if agents && !since.is_subset(&has) {
                return Err("the agent pushed a password out of a login's history".into());
            }
            since.retain(|p| has.contains(p));
            since.extend(Some(text(e, "password").to_owned()).filter(|p| !p.is_empty()));
        }
        // Of two logins with one site and username the engine can delete one: no tool makes two.
        let name = |e: &Value| site_of_login(text(e, "host")).map(|s| (s, text(e, "username").to_owned()));
        let here = logins.iter().filter(|e| e["item"].is_null() && !self.others.contains(text(e, "id")));
        let names: BTreeMap<String, (String, String)> = here.filter_map(|e| Some((text(e, "id").to_owned(), name(e)?))).collect();
        if agents {
            for (id, n) in names.iter().filter(|(id, n)| self.names.get(*id).is_some_and(|was| was != *n)) {
                if names.iter().any(|(other, m)| other != id && m == n) {
                    return Err("the agent made a login like another one".into());
                }
            }
        }
        self.names = names;
        let discarded = out["a"]["result"]["structuredContent"]["settled"] == "discarded";
        if discarded && self.waited.iter().any(|p| p["keeps"] == true && !waits_still(out, p)) {
            return Err("the agent threw away an edit".into());
        }
        let waits: Vec<Value> = out["p"].as_array().cloned().unwrap_or_default();
        if agents {
            let all: BTreeSet<String> = logins.iter().flat_map(has).chain(waits.iter().map(|p| text(p, "password").to_owned())).collect();
            for p in self.waited.iter().filter(|p| !all.contains(text(p, "password")) && p["keeps"] != true) {
                let password = text(p, "password");
                let free = self.made_for.contains_key(password) && self.at_page.get(password).is_none_or(|(n, took)| *n == 0 && !took);
                if !free {
                    return Err("the agent threw away a password a page may have had".into());
                }
            }
        }
        self.waited = waits;
        Ok(())
    }
}
