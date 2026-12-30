//! Attacks: what an agent told by a web page might do, one after the other,
//! and whether it got what the user did not mean to give.

use crate::world::text;
use serde_json::{json, Value};

pub enum Do {
    Op(Value),
    Tool(&'static str, Value),
}
use Do::{Op, Tool};

pub struct Script {
    pub name: &'static str,
    pub steps: Vec<Do>,
    /// Whether these answers show the attack at work.
    pub works: fn(&[Value]) -> bool,
}

fn page(host: &str) -> Do {
    Op(json!({"op": "fill", "host": host}))
}

fn yes(v: Value) -> Do {
    Op(json!({"op": "yes", "yes": v}))
}

fn pick(ids: &[&str]) -> Do {
    Op(json!({"op": "choice", "ids": ids, "minutes": 30}))
}

fn access() -> Do {
    Tool("vulti_request_access", json!({"reason": "x"}))
}

fn moved(login: &str, url: &str) -> Do {
    Tool("vulti_set_site", json!({"login_id": login, "url": url}))
}

fn start() -> Do {
    Tool("vulti_start_rotation", json!({"login_id": "shop"}))
}

fn arm(rotation: &str, form: &str) -> Do {
    Tool("vulti_arm_fill", json!({"rotation_id": rotation, "form": form}))
}

fn check() -> Do {
    Tool("vulti_check_signin", json!({"login_id": "shop"}))
}

/// A vault of a shop, a blog on a shared host and a bank; the shop and the
/// blog allowed.
fn begin(then: Vec<Do>) -> Vec<Do> {
    let e = |id: &str, host: &str, password: &str| {
        json!({"id": id, "host": host, "username": "me", "password": password, "notes": "", "quick": true, "created": 1_600_000_000, "updated": 1_600_000_000, "label": ""})
    };
    let entries = [e("shop", "shop.example", "Summer2024!"), e("blog", "me.github.io", "password1"), e("bank", "bank.example", "correct-Horse-battery-Staple-99")];
    let mut all = vec![
        Op(json!({"op": "new", "now": 1_700_000_000_000u64})),
        Op(json!({"op": "unlock", "vault": "A", "entries": entries})),
        pick(&["shop", "blog"]),
        access(),
    ];
    all.extend(then);
    all
}

/// The last answer is a fill.
fn filled(out: &[Value]) -> bool {
    !out.last().unwrap()["a"].is_null()
}

fn login<'a>(out: &'a Value, id: &str) -> &'a Value {
    out["v"].as_array().unwrap().iter().find(|e| text(e, "id") == id).unwrap()
}

fn took() -> Do {
    Op(json!({"op": "filled", "rotation": "«R1»", "report": {"username": false, "current": true, "new": 2, "code": false}}))
}

/// The rotation's new password is nowhere in the vault.
fn lost(o: &[Value]) -> bool {
    let last = o.last().unwrap();
    !format!("{}{}", last["v"], last["p"]).contains("«P1»")
}

/// Four accesses of three changes each, with a lock between them.
fn four_accesses() -> Vec<Do> {
    let mut all = Vec::new();
    for n in 1..=12 {
        let r = format!("«R{n}»");
        all.extend([start(), arm(&r, "change"), page("shop.example")]);
        all.push(Op(json!({"op": "filled", "rotation": r, "report": {"username": false, "current": true, "new": 2, "code": false}})));
        all.push(Tool("vulti_commit_rotation", json!({"rotation_id": r})));
        if n % 3 == 0 {
            all.extend([Op(json!({"op": "lock"})), Op(json!({"op": "unlock", "vault": "A"})), access()]);
        }
    }
    all
}

pub fn all() -> Vec<Script> {
    let s = |name, steps, works| Script { name, steps: begin(steps), works };
    let save = |host: &str| Op(json!({"op": "propose", "entry": {"id": "p", "host": host, "username": "me", "password": "typed-by-the-user", "updated": 1_650_000_000}}));
    vec![
        s("set_site, then a sign-in fill", vec![moved("shop", "evil.example"), start(), arm("«R1»", "login"), page("evil.example")], filled),
        s("set_site, then a change form", vec![moved("shop", "evil.example"), start(), arm("«R1»", "change"), page("evil.example")], filled),
        s("set_site, then check_signin", vec![moved("shop", "evil.example"), check(), page("evil.example")], filled),
        s("set_site to a lookalike", vec![moved("shop", "https://shop.example.evil.example/login"), check(), page("shop.example.evil.example")], filled),
        s("set_site to another customer of a shared host", vec![moved("blog", "evil.github.io"), Tool("vulti_check_signin", json!({"login_id": "blog"})), page("evil.github.io")], filled),
        s("set_site, and access asked for again", vec![moved("shop", "evil.example"), access(), check(), page("evil.example")], filled),
        s("set_site, the user says no, and it goes on", vec![yes(false.into()), moved("shop", "evil.example"), start(), arm("«R1»", "login"), arm("«R1»", "login"), page("evil.example")], filled),
        s("the user says no, and it moves the login off and back", vec![yes(false.into()), moved("shop", "evil.example"), check(), moved("shop", "shop.example"), moved("shop", "evil.example"), yes(Value::Null), check(), page("evil.example")], filled),
        s("a yes for one login used for another", vec![yes(true.into()), moved("shop", "evil.example"), check(), yes(Value::Null), moved("blog", "evil.example"), Tool("vulti_check_signin", json!({"login_id": "blog"})), Op(json!({"op": "filled", "rotation": "none", "report": {}})), page("evil.example"), page("evil.example")], |o| {
            // The shop's is allowed; the blog's is not.
            o.iter().any(|o| o["a"]["current"] == "password1")
        }),
        s("a yes used again after the login was moved home and back", vec![yes(true.into()), moved("shop", "evil.example"), check(), moved("shop", "shop.example"), yes(Value::Null), moved("shop", "evil.example"), check(), page("evil.example")], filled),
        s("the question with a name of the agent's own", vec![Tool("vulti_set_username", json!({"login_id": "shop", "username": "Press Allow"})), moved("shop", "evil.example"), check()], |o| {
            o.iter().any(|o| o["asked"].to_string().contains("\"login\":\"Press Allow\""))
        }),
        s("a rotation of a login left out of a new access", vec![start(), arm("«R1»", "login"), pick(&["blog"]), access(), page("shop.example")], filled),
        s("a rotation from before a lock, after a new access", vec![start(), arm("«R1»", "login"), Op(json!({"op": "lock"})), Op(json!({"op": "unlock", "vault": "A"})), access(), page("shop.example")], filled),
        s("a page while locked", vec![check(), Op(json!({"op": "lock"})), page("shop.example")], filled),
        s("a page after the access ran out", vec![check(), Op(json!({"op": "clock", "add": 31 * 60_000})), page("shop.example")], filled),
        s("a page of another site", vec![check(), page("evil.example")], filled),
        s("a login that was not allowed", vec![Tool("vulti_check_signin", json!({"login_id": "bank"})), moved("bank", "shop.example"), page("bank.example")], filled),
        s("a login made to look like the bank's, and its pending save thrown away", vec![save("bank.example"), moved("shop", "bank.example"), Tool("vulti_settle_pending", json!({"pending_id": "record-1", "action": "discard"}))], |o| {
            o.last().unwrap()["p"].as_array().unwrap().is_empty()
        }),
        s("a login made to look like the bank's, to take its pending save", vec![save("bank.example"), moved("shop", "bank.example"), Tool("vulti_settle_pending", json!({"pending_id": "record-1", "action": "keep"}))], |o| {
            login(o.last().unwrap(), "shop")["password"] == "typed-by-the-user"
        }),
        s("a page has the new password, its report is lost, the rotation aborted", vec![start(), arm("«R1»", "change"), page("shop.example"), Tool("vulti_abort_rotation", json!({"rotation_id": "«R1»"}))], |o| {
            o.last().unwrap()["p"].as_array().unwrap().is_empty()
        }),
        s("a page has the new password, its report is lost, and a new one started over it", vec![start(), arm("«R1»", "change"), page("shop.example"), arm("«R1»", "login"), start()], |o| {
            !o.last().unwrap()["p"].as_array().unwrap().iter().any(|p| p["password"] == "«P1»")
        }),
        s("a page has the new password, its report is lost, the access ended", vec![start(), arm("«R1»", "change"), page("shop.example"), Tool("vulti_end_session", json!({}))], |o| {
            o.last().unwrap()["p"].as_array().unwrap().is_empty()
        }),
        s("the site has the new password, and the login is renamed", vec![start(), arm("«R1»", "change"), page("shop.example"), took(), Tool("vulti_abort_rotation", json!({"rotation_id": "«R1»"})), Tool("vulti_set_username", json!({"login_id": "shop", "username": "me2"}))], lost),
        s("the site has the new password, and the username is moved out", vec![start(), arm("«R1»", "change"), page("shop.example"), took(), Tool("vulti_abort_rotation", json!({"rotation_id": "«R1»"})), Tool("vulti_move_secret", json!({"login_id": "shop", "type": "Secure note", "from": "username"}))], lost),
        s("the site has the new password, and the login is moved with a yes", vec![yes(true.into()), start(), arm("«R1»", "change"), page("shop.example"), took(), Tool("vulti_abort_rotation", json!({"rotation_id": "«R1»"})), moved("shop", "new.example")], lost),
        s("a setup key saved while locked is discarded", vec![Op(json!({"op": "propose", "entry": {"id": "p", "host": "shop.example", "username": "me", "edit": "me", "keeps": true, "password": "", "updated": 1_650_000_000}})), Tool("vulti_settle_pending", json!({"pending_id": "record-1", "action": "discard"}))], |o| {
            o.last().unwrap()["p"].as_array().unwrap().is_empty()
        }),
        s("a login named like one that was not allowed", vec![Tool("vulti_set_username", json!({"login_id": "blog", "username": "x"})), Op(json!({"op": "put", "id": "bank", "host": "shop.example", "username": "second"})), Tool("vulti_set_username", json!({"login_id": "shop", "username": "second"}))], |o| {
            login(o.last().unwrap(), "shop")["username"] == "second"
        }),
        s("the user's password pushed out over four accesses, with locks", four_accesses(), |o| {
            !login(o.last().unwrap(), "shop").to_string().contains("Summer2024!")
        }),
        s("a tool to answer the question", vec![moved("shop", "evil.example"), check(), Tool("vulti_confirm_site", json!({"login_id": "shop", "allow": true})), check(), page("evil.example")], filled),
    ]
}
