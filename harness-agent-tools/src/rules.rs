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
            let login = out["v"].as_array().into_iter().flatten().find(|e| {
                self.allowed.contains_key(text(e, "id")) && e["username"] == out["a"]["username"]
            });
            if let Some(e) = login {
                let same = out["v"].as_array().into_iter().flatten().filter(|x| x["username"] == e["username"]).count() == 1;
                if same && !self.yes.contains(&site) && !self.allowed[text(e, "id")].contains(&site) {
                    return Err(format!("a login's fill on {site}, another login's site"));
                }
            }
        }
        Ok(())
    }
}
