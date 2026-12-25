//! A made-up vault in memory, and what the app does with it. Each side has one
//! of its own; the two must stay equal.

use vulti_core::agent_tools::Pending;
use vulti_core::sites::site_of_login;
use vulti_core::vault::Entry;
use zeroize::Zeroizing;

#[derive(Clone, PartialEq)]
pub struct Save {
    pub record: String,
    pub entry: Entry,
    pub retire: bool,
}

#[derive(Clone, PartialEq)]
pub struct Vault {
    pub name: String,
    pub session: u64,
    pub entries: Vec<Entry>,
    pub waiting: Vec<Save>,
    pub last: u64,
}

#[derive(Clone, Copy, PartialEq)]
pub enum Fault {
    Failed,
    Locked,
}

#[derive(Clone, Default)]
pub struct Book {
    pub vaults: Vec<Vault>,
    pub open: Option<usize>,
    pub sessions: u64,
    /// The changes of the vault in this op so far, and which one goes wrong.
    pub changes: usize,
    pub fault: Option<(usize, Fault)>,
}

impl PartialEq for Book {
    fn eq(&self, o: &Self) -> bool {
        self.vaults == o.vaults && self.open == o.open
    }
}

/// The logins a save is for.
fn matches(v: &Vault, p: &Entry) -> Vec<String> {
    let site = site_of_login(&p.host);
    let user = p.edit_of.as_ref().unwrap_or(&p.username);
    let there = v.entries.iter().filter(|e| {
        e.is_live() && e.item.is_none() && e.file.is_none() && e.passkey.is_none() && site.is_some() && site_of_login(&e.host) == site && e.username == *user
    });
    there.map(|e| e.id.clone()).collect()
}

impl Book {
    pub fn vault(&self) -> Option<&Vault> {
        self.open.map(|i| &self.vaults[i])
    }

    pub fn vault_mut(&mut self) -> Option<&mut Vault> {
        self.open.map(|i| &mut self.vaults[i])
    }

    pub fn unlock(&mut self, i: usize) {
        self.sessions += 1;
        self.vaults[i].session = self.sessions;
        self.open = Some(i);
    }

    pub fn pending(&self) -> Vec<Pending> {
        let Some(v) = self.vault() else { return Vec::new() };
        let all = v.waiting.iter().map(|s| Pending {
            record: s.record.clone(),
            host: s.entry.host.clone(),
            username: s.entry.username.clone(),
            password: Zeroizing::new(s.entry.password.clone()),
            edit: s.entry.edit_of.is_some(),
            saved_at: s.entry.updated_at,
            matches: matches(v, &s.entry),
            retire: s.retire,
            agent_change: s.entry.agent_change,
        });
        all.collect()
    }

    /// Whether the app cannot make this change.
    fn fault(&mut self) -> Result<(), Fault> {
        self.changes += 1;
        if self.open.is_none() {
            return Err(Fault::Locked);
        }
        match self.fault {
            Some((n, f)) if n == self.changes => Err(f),
            _ => Ok(()),
        }
    }

    pub fn save(&mut self, e: Entry) -> Result<(), Fault> {
        self.fault()?;
        self.put(e);
        Ok(())
    }

    pub fn put(&mut self, e: Entry) {
        let Some(v) = self.vault_mut() else { return };
        match v.entries.iter_mut().find(|x| x.id == e.id) {
            Some(there) => *there = e,
            None => v.entries.push(e),
        }
    }

    pub fn propose(&mut self, entry: Entry, retire: bool) {
        let Some(v) = self.vault_mut() else { return };
        v.last += 1;
        v.waiting.push(Save { record: format!("record-{}", v.last), entry, retire });
    }

    /// The app settles a save for the tools.
    pub fn resolve(&mut self, record: &str, keep: Option<&str>, now: u64) -> Result<(), Fault> {
        self.fault()?;
        if self.settle(record, keep, now) { Ok(()) } else { Err(Fault::Failed) }
    }

    pub fn settle(&mut self, record: &str, keep: Option<&str>, now: u64) -> bool {
        let Some(v) = self.vault_mut() else { return false };
        let Some(i) = v.waiting.iter().position(|s| s.record == record) else { return false };
        let p = v.waiting.remove(i).entry;
        if let Some(e) = keep.and_then(|id| v.entries.iter_mut().find(|e| e.id == id)) {
            let old = e.clone();
            e.password = p.password.clone();
            if p.edit_of.is_some() {
                e.username = p.username.clone();
                e.host = p.host.clone();
            }
            e.updated_at = (now / 1000).max(old.updated_at + 1);
            e.carry_password_history(&old, now / 1000);
        }
        true
    }
}
