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
    grant: bool,
    pub fills: u64,
    pub confirmed: u64,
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
                }
            }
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
            self.of.insert(rotation.into(), login.into());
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
            let ids = out["g"][1].as_array().into_iter().flatten().filter_map(Value::as_str);
            self.allowed = ids.map(|id| (id.to_owned(), self.users.get(id).cloned().unwrap_or_default())).collect();
            for (id, site) in &self.stays {
                if let Some(sites) = self.allowed.get_mut(id) {
                    sites.insert(site.clone());
                }
            }
        }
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
            for p in ["current", "new"].map(|k| text(&out["a"], k)) {
                if self.made_for.get(p).is_some_and(|whose| !whose.contains(login)) {
                    return Err("a fill with the new password of another login".into());
                }
            }
        }
        Ok(())
    }
}
