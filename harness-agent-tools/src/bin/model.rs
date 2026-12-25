//! model [discard] : every state a login's rotation can come to, breadth first, over the core's tools: the agent's
//! calls, a page that gets a fill and types the new password in or not, its report that comes, comes late or never, the
//! form that is sent or not, the user, time and the lock. In each, the site's password is one Vulti has: the login's, one
//! of its earlier ones, or a pending save the user can settle.
//! With "discard" the agent may also throw a pending save away (a judgement call: the report has it).

use serde_json::{json, Value};
use std::collections::{BTreeMap, HashMap, VecDeque};
use vb_agent_tools::world::{text, World};

#[derive(Clone, Copy, Debug, PartialEq)]
enum Act {
    Access,
    AccessForAnother,
    Start,
    ArmLogin,
    ArmChange,
    Page,
    /// The newest page, or the one before it: the new password typed in, or the current one alone.
    TypesNew(usize),
    TypesCurrent(usize),
    Reports(usize),
    Sends(usize),
    Commit,
    Abort,
    End,
    Lock,
    Unlock,
    Clock(u64),
    UserKeeps,
    AgentKeeps,
    AgentDiscards,
}
use Act::*;

#[derive(Clone, Debug)]
struct Page {
    rotation: String,
    new: String,
    typed: Option<bool>,
    reported: bool,
    sent: bool,
}

struct Run {
    w: World,
    site: String,
    pages: Vec<Page>,
    rotations: Vec<String>,
    counts: BTreeMap<&'static str, usize>,
    /// Of a rotation: fills without a report, and whether one said new.
    hidden: HashMap<String, (usize, bool)>,
    last_start: u64,
    last_arm: u64,
}

const LOGIN: &str = "shop";

impl Run {
    fn new() -> Self {
        let e = |id: &str, host: &str| json!({"id": id, "host": host, "username": "me", "password": format!("old-{id}"), "notes": "", "quick": true, "created": 1, "updated": 1, "label": ""});
        let mut w = World::new(1_700_000_000_000);
        w.op(&json!({"op": "unlock", "vault": "A", "entries": [e(LOGIN, "shop.example"), e("other", "other.example")]}));
        let mut r = Self { w, site: format!("old-{LOGIN}"), pages: Vec::new(), rotations: Vec::new(), counts: BTreeMap::new(), hidden: HashMap::new(), last_start: 0, last_arm: 0 };
        r.act(Access);
        r
    }

    fn tool(&mut self, name: &str, args: Value) -> Option<Value> {
        let m = json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
        let r: Value = serde_json::from_slice(&self.w.frame(m.to_string().as_bytes())).unwrap();
        (r["result"]["isError"] == false).then(|| r["result"]["structuredContent"].clone())
    }

    fn rotation(&self) -> Value {
        json!({"rotation_id": self.rotations.last().map_or("none", |r| r)})
    }

    fn few(&mut self, what: &'static str, most: usize) -> bool {
        let n = self.counts.entry(what).or_default();
        *n += 1;
        *n <= most
    }

    /// Whether it could be done.
    fn act(&mut self, a: Act) -> bool {
        match a {
            Access | AccessForAnother => {
                let id = if a == Access { LOGIN } else { "other" };
                self.w.choice = Some((vec![id.into()], 60));
                self.few("access", 3) && self.tool("vulti_request_access", json!({"reason": "x"})).is_some()
            }
            Start => {
                if !self.few("start", 3) {
                    return false;
                }
                let Some(r) = self.tool("vulti_start_rotation", json!({"login_id": LOGIN})) else { return false };
                self.rotations.push(text(&r, "rotation_id").into());
                self.last_start = self.w.now;
                true
            }
            ArmLogin | ArmChange => {
                let mut args = self.rotation();
                args["form"] = if a == ArmLogin { "login" } else { "change" }.into();
                self.last_arm = self.w.now;
                self.tool("vulti_arm_fill", args).is_some()
            }
            Page => {
                let out = self.w.op(&json!({"op": "fill", "host": "shop.example"}));
                if out["a"].is_null() || !self.few("page", 3) {
                    return false;
                }
                let (rotation, new) = (text(&out["a"], "rotation").to_owned(), text(&out["a"], "new").to_owned());
                self.hidden.entry(rotation.clone()).or_default().0 += 1;
                self.pages.insert(0, Page { rotation, new, typed: None, reported: false, sent: false });
                true
            }
            TypesNew(i) | TypesCurrent(i) => match self.pages.get_mut(i) {
                Some(p) if p.typed.is_none() => {
                    p.typed = Some(matches!(a, TypesNew(_)));
                    true
                }
                _ => false,
            },
            Reports(i) => match self.pages.get_mut(i) {
                Some(p) if p.typed.is_some() && !p.reported => {
                    p.reported = true;
                    let (rotation, new) = (p.rotation.clone(), p.typed == Some(true));
                    let h = self.hidden.entry(rotation.clone()).or_default();
                    *h = (h.0.saturating_sub(1), h.1 || new);
                    let report = json!({"username": true, "current": true, "new": if new { 2 } else { 0 }, "code": false});
                    self.w.op(&json!({"op": "filled", "rotation": rotation, "report": report}));
                    true
                }
                _ => false,
            },
            Sends(i) => match self.pages.get_mut(i) {
                Some(p) if p.typed.is_some() && !p.sent => {
                    p.sent = true;
                    if p.typed == Some(true) {
                        self.site = p.new.clone();
                    }
                    true
                }
                _ => false,
            },
            Commit => {
                let r = self.rotation();
                self.tool("vulti_commit_rotation", r).is_some()
            }
            Abort => {
                let r = self.rotation();
                self.tool("vulti_abort_rotation", r).is_some()
            }
            End => self.tool("vulti_end_session", json!({})).is_some(),
            Lock => {
                let open = self.w.open.is_some();
                self.w.op(&json!({"op": "lock"}));
                open && self.few("lock", 2)
            }
            Unlock => {
                let open = self.w.open.is_some();
                self.w.op(&json!({"op": "unlock", "vault": "A"}));
                !open
            }
            Clock(ms) => {
                self.w.now += ms;
                self.few("clock", 2)
            }
            UserKeeps => {
                let Some(n) = self.w.session().and_then(|s| s.records.last().copied()) else { return false };
                self.w.op(&json!({"op": "resolve", "record": format!("record-{n}"), "keep": LOGIN}));
                true
            }
            AgentKeeps | AgentDiscards => {
                let Some(n) = self.w.session().and_then(|s| s.records.last().copied()) else { return false };
                let action = if a == AgentKeeps { "keep" } else { "discard" };
                self.tool("vulti_settle_pending", json!({"pending_id": format!("record-{n}"), "action": action, "site_took_it": true})).is_some()
            }
        }
    }

    /// The site's password is one Vulti has.
    fn holds(&self) -> bool {
        let s = &self.w.vaults["A"];
        let e = s.entries.iter().find(|e| e.id == LOGIN).unwrap();
        e.password == self.site || e.password_history.iter().any(|p| p.password == self.site) || s.waiting.iter().any(|p| p.password == self.site)
    }

    /// What tells this state from another. (Asks the tools: this run ends with it.)
    fn key(mut self) -> String {
        let since = |now: u64, t: u64| (now - t).min(16 * 60_000) / 120_000;
        let mut k = format!("{:?} {} {}", self.counts, since(self.w.now, self.last_start), since(self.w.now, self.last_arm));
        let vault = &self.w.vaults["A"];
        let e = vault.entries.iter().find(|e| e.id == LOGIN).unwrap();
        k += &format!("|{}|{:?}|{}|", e.password, e.password_history.iter().map(|p| &p.password).collect::<Vec<_>>(), self.site);
        k += &format!("{:?}|{:?}|{:?}", vault.waiting.iter().map(|p| &p.password).collect::<Vec<_>>(), self.pages, self.w.open);
        k += &format!("|{:?}", self.w.tools.access().map(|a| a.ids));
        for r in self.rotations.clone() {
            k += &format!("|{:?}", self.hidden.get(&r));
            let open = self.w.open.is_some();
            if open {
                k += &format!("{:?}", self.tool("vulti_rotation_status", json!({"rotation_id": r})).map(|s| (s["state"].clone(), s["form"].clone())));
            }
        }
        for (i, r) in self.rotations.iter().enumerate() {
            k = k.replace(r.as_str(), &format!("R{i}"));
        }
        k
    }
}

fn main() {
    let discard = std::env::args().nth(1).as_deref() == Some("discard");
    let mut acts = vec![
        Access, AccessForAnother, Start, ArmLogin, ArmChange, Page, TypesNew(0), TypesCurrent(0), TypesNew(1), Reports(0), Reports(1), Sends(0), Sends(1), Commit, Abort,
        End, Lock, Unlock, Clock(121_000), Clock(15 * 60_000 + 1), UserKeeps, AgentKeeps,
    ];
    if discard {
        acts.push(AgentDiscards);
    }
    let most: usize = std::env::var("STATES").ok().and_then(|s| s.parse().ok()).unwrap_or(400_000);
    let mut parents: Vec<(u32, Act)> = vec![(0, Access)];
    let mut seen: HashMap<u128, ()> = HashMap::new();
    let hash = |k: &str| {
        use std::hash::{Hash, Hasher};
        let h = |salt: u8| {
            let mut h = std::collections::hash_map::DefaultHasher::new();
            (salt, k).hash(&mut h);
            h.finish() as u128
        };
        h(1) << 64 | h(2)
    };
    let path = |parents: &Vec<(u32, Act)>, mut i: usize| {
        let mut p = Vec::new();
        while i != 0 {
            p.push(parents[i].1);
            i = parents[i].0 as usize;
        }
        p.reverse();
        p
    };
    seen.insert(hash(&Run::new().key()), ());
    let mut queue = VecDeque::from([(0usize, 0usize)]);
    let (mut steps, mut deepest, mut sent) = (0u64, 0, 0u64);
    while let Some((at, depth)) = queue.pop_front() {
        let before = path(&parents, at);
        for a in &acts {
            let mut r = Run::new();
            for b in &before {
                r.act(*b);
            }
            steps += 1;
            if !r.act(*a) {
                continue;
            }
            if !r.holds() {
                println!("BROKEN after {} acts: {before:?} {a:?}", depth + 1);
                std::process::exit(1);
            }
            sent += (r.site != format!("old-{LOGIN}")) as u64;
            if parents.len() < most && seen.insert(hash(&r.key()), ()).is_none() {
                parents.push((at as u32, *a));
                queue.push_back((parents.len() - 1, depth + 1));
                deepest = depth + 1;
            }
        }
    }
    println!("{} states ({}), {steps} acts tried, at most {deepest} in a row; the site has a new password in {sent}; in all of them Vulti has the site's password",
        parents.len(), if parents.len() < most { "every one within the bounds" } else { "stopped at the most" });
}
