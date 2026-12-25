//! fuzz INPUTS SEED : messages of every kind at the tools, over a vault with an access: no panic, a reply that is JSON or
//! nothing, and no password in it.

use serde_json::{json, Value};
use vb_agent_tools::{gen::Session, rules::Rules, world::World, Rng};

const TOOLS: [&str; 21] = [
    "vulti_request_access", "vulti_list_logins", "vulti_start_rotation", "vulti_arm_fill", "vulti_rotation_status", "vulti_commit_rotation", "vulti_abort_rotation",
    "vulti_set_second_factor", "vulti_set_label", "vulti_note", "vulti_retire", "vulti_check_signin", "vulti_list_pending", "vulti_settle_pending", "vulti_set_site",
    "vulti_set_username", "vulti_convert", "vulti_move_secret", "vulti_add_secret", "vulti_end_session", "vulti_none",
];
const KEYS: [&str; 28] = [
    "login_id", "rotation_id", "entry_id", "pending_id", "reason", "form", "kind", "length", "symbols", "password_index", "pending", "action", "site_took_it", "url", "username",
    "type", "title", "from", "part", "retire", "text", "add", "replace", "was", "label", "second_factor", "second_factor_detail", "limit",
];

fn text(r: &mut Rng) -> String {
    let words = ["login", "change", "words", "characters", "keep", "discard", "notes", "username", "password", "Private key", "Secure note", "Code", "sms", "none", "record-1", "record-2",
        "https://a.example/x?y=1#z", "https://user:pw@[::1]:99999/", "shop.example", "//", "xn--", "..", "🦊", "\u{202e}abc", "\0", "\u{feff}", "İ", "ß", "a\u{301}", "\\u0000", " ", "\n", "JBSWY3DP",
        "otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&digits=99999999999", "=", "%", "%zz", "\"", "]]>"];
    let mut s = String::new();
    for _ in 0..r.below(4) {
        s += words[r.below(words.len())];
    }
    match r.below(40) {
        0 => s = s.repeat(1 + r.below(3000)),
        1 => s.extend((0..r.below(40)).filter_map(|_| char::from_u32(r.next() as u32 % 0x110000))),
        _ => {}
    }
    s
}

fn value(r: &mut Rng, depth: usize) -> Value {
    match r.below(if depth > 3 { 8 } else { 10 }) {
        0 => Value::Null,
        1 => r.one_in(2).into(),
        2 => (r.next() as i64).into(),
        3 => ([0i64, 1, -1, 4, 64, 65, i32::MAX as i64, i64::MIN][r.below(8)]).into(),
        4 => json!(f64::from_bits(r.next())),
        5..=7 => text(r).into(),
        8 => (0..r.below(4)).map(|_| value(r, depth + 1)).collect(),
        _ => Value::Object((0..r.below(4)).map(|_| (text(r), value(r, depth + 1))).collect()),
    }
}

/// What ids there are, for a message to name one.
fn ids(w: &mut World, out: &Value) -> Vec<String> {
    let mut ids: Vec<String> = w.session().into_iter().flat_map(|s| s.entries.iter().map(|e| e.id.clone()).collect::<Vec<_>>()).collect();
    let _ = out;
    ids.truncate(12);
    ids
}

fn message(r: &mut Rng, ids: &[String], rotations: &[String]) -> Vec<u8> {
    let mut args = serde_json::Map::new();
    for _ in 0..r.below(6) {
        args.insert(KEYS[r.below(KEYS.len())].into(), value(r, 1));
    }
    if !ids.is_empty() && !r.one_in(4) {
        args.insert("login_id".into(), ids[r.below(ids.len())].clone().into());
    }
    if !rotations.is_empty() && !r.one_in(4) {
        args.insert("rotation_id".into(), rotations[r.below(rotations.len())].clone().into());
    }
    let mut m = json!({"jsonrpc": "2.0", "id": value(r, 2), "method": "tools/call", "params": {"name": TOOLS[r.below(TOOLS.len())], "arguments": args}});
    match r.below(20) {
        0 => m["method"] = value(r, 2),
        1 => m["params"] = value(r, 0),
        2 => m["params"]["name"] = value(r, 2),
        3 => m["params"]["arguments"] = value(r, 0),
        4 => m = value(r, 0),
        _ => {}
    }
    let mut b = m.to_string().into_bytes();
    if r.one_in(5) {
        for _ in 0..1 + r.below(4) {
            let i = r.below(b.len());
            match r.below(6) {
                0 => b[i] = r.next() as u8,
                1 => drop(b.remove(i)),
                2 => b.insert(i, b"{}[]\",:\\0-e."[r.below(12)]),
                3 => b.truncate(i.max(1)),
                4 => b.splice(i..i, b"[".repeat(1 + r.below(200))).for_each(drop),
                _ => b.splice(i..i, b"\\ud800".iter().copied()).for_each(drop),
            }
            if b.is_empty() {
                break;
            }
        }
    }
    b
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let (inputs, seed) = (a[1].parse::<u64>().unwrap(), a[2].parse::<u64>().unwrap());
    let mut r = Rng(seed);
    let (mut done, mut refused, mut did, mut silent, mut broken_json) = (0u64, 0u64, 0u64, 0u64, 0u64);
    while done < inputs {
        // A session with an access, and some of its random ops between.
        let mut s = Session::new(r.next());
        let mut w = World::new(0);
        let mut rules = Rules::default();
        let mut rotations: Vec<String> = Vec::new();
        for (op, body) in s.start() {
            let op = body.map_or(op, |b| json!({"op": "frame", "body": b.bytes().map(|b| format!("{b:02x}")).collect::<String>()}));
            let out = w.op(&op);
            rules.named(out["a"].as_str().unwrap_or(""));
            rules.see(&op, "vulti_request_access", out["a"].as_str().unwrap_or(""), &out).unwrap();
        }
        for _ in 0..60 {
            let ids = ids(&mut w, &Value::Null);
            let m = message(&mut r, &ids, &rotations);
            let reply = w.frame(&m);
            rules.named(&String::from_utf8_lossy(&reply));
            done += 1;
            if reply.is_empty() {
                silent += 1;
            } else {
                let reply: Value = serde_json::from_slice(&reply).unwrap_or_else(|e| {
                    // The id goes back byte for byte: it may be a number this reader has no room for.
                    assert!(e.to_string().starts_with("number out of range"), "{e}: no JSON for {}", String::from_utf8_lossy(&m));
                    Value::Null
                });
                if reply["error"]["code"] == -32700 {
                    broken_json += 1;
                }
                refused += (reply["result"]["isError"] == true) as u64;
                did += (reply["result"]["isError"] == false) as u64;
                if let Some(id) = reply["result"]["structuredContent"]["rotation_id"].as_str() {
                    rotations.push(id.into());
                }
            }
            // What came of it, and no password said. (The agent's own words may come back.)
            let host = text(&mut r);
            let page = w.op(&json!({"op": "fill", "host": host}));
            if !page["a"].is_null() {
                rules.see(&json!({"op": "fill", "host": host}), "", "", &page).unwrap();
            }
            let secrets: Vec<String> = w.session().into_iter().flat_map(|s| s.entries.iter().chain(&s.waiting).map(|e| e.password.clone()).collect::<Vec<_>>()).collect();
            let said = String::from_utf8_lossy(&reply).into_owned();
            let sent = String::from_utf8_lossy(&m).into_owned();
            for p in secrets.iter().filter(|p| p.len() > 6) {
                assert!(!said.contains(p.as_str()) || sent.contains(p.as_str()), "a password of {} bytes in a reply", p.len());
            }
            if r.one_in(30) {
                w.op(&json!({"op": "filled", "rotation": rotations.last(), "report": {"username": true, "current": true, "new": r.below(3), "code": false}}));
            }
            if r.one_in(100) {
                w.op(&json!({"op": "lock"}));
                w.op(&json!({"op": "unlock", "vault": "A"}));
            }
        }
    }
    println!("{done} messages: {did} done, {refused} refused, {broken_json} no JSON, {silent} with no reply; no panic, no password in a reply");
}
