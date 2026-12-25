//! threeway RUNNERS SESSIONS SEED [swift|kotlin|both|core] : random sessions over the core and the apps' own code.
//! core: the core alone, held to the rules of `rules.rs`.

use serde_json::Value;
use std::collections::BTreeMap;
use vb_agent_tools::{gen::Session, rules::Rules, side::Side};

fn differ(at: &str, a: &Value, b: &Value, out: &mut Vec<String>) {
    match (a, b) {
        (Value::Object(x), Value::Object(y)) => {
            for k in x.keys().chain(y.keys().filter(|k| !x.contains_key(*k))) {
                differ(&format!("{at}.{k}"), x.get(k).unwrap_or(&Value::Null), y.get(k).unwrap_or(&Value::Null), out);
            }
        }
        (Value::Array(x), Value::Array(y)) if x.len() == y.len() => {
            x.iter().zip(y).for_each(|(a, b)| differ(&format!("{at}[]"), a, b, out));
        }
        _ if a == b => {}
        _ => out.push(format!("{at}: {a} / {b}").chars().take(400).collect()),
    }
}

/// A difference that was decided (reports/alignment/agent-tools.md), by name.
fn decided(side: &str, tool: &str, body: &str, want: &Value, got: &Value, d: &[String]) -> Option<&'static str> {
    let said = |v: &Value| v["a"]["result"]["content"][0]["text"].as_str().unwrap_or("").to_owned();
    let w = said(want);
    let times = |d: &String| d.starts_with(".v[].updated: ") || d.starts_with(".v[].retired: ") && !d.contains(" 0");
    if side == "kotlin" && d.iter().all(times) {
        return Some("when a retired login changed: one change, not two in a second");
    }
    let only = |at: &str| d.iter().all(|d| d.starts_with(at) || side == "kotlin" && times(d));
    if side == "swift" && only(".a.result.serverInfo.version") {
        return Some("the runner's version");
    }
    if side == "kotlin" && only(".a.result.instructions") {
        return Some("instructions: the Mac's sentence on discarded rotations");
    }
    if side == "swift" && tool == "vulti_move_secret" && w.starts_with("type is one of") {
        return Some("move_secret: a wrong type is refused before the access is looked at");
    }
    if side == "swift" && tool == "vulti_move_secret" && d.iter().all(|d| d.contains("moved_characters")) {
        return Some("lengths are counted in UTF-16 units");
    }
    if side == "swift" && tool == "vulti_move_secret" && only(".v[].totp[]") {
        return Some("move_secret to a code: its issuer is the login's host as it is, www. too");
    }
    if side == "kotlin" && tool == "vulti_retire" && w.starts_with("Only an entry you made") {
        return Some("retire: what vulti_add_secret made is not retired by its id, as the tool says");
    }
    // Two rotations armed on one site.
    if side == "swift" && tool == "fill" && want["a"].is_object() && got["a"].is_object() && want["a"]["rotation"] != got["a"]["rotation"] {
        return Some("of two armed on one site and started at the same instant, the first is filled, not any");
    }
    if side == "swift" && tool == "vulti_list_pending" && d.iter().all(|d| d.contains("].source: \"rotation ") && d.contains("/ \"rotation ")) {
        return Some("list_pending: of two rotations with one pending save the first started is named, not any");
    }
    if tool == "vulti_set_site" {
        if ["bank.com..", "SHOP.example."].iter().any(|u| body.contains(u)) {
            return Some("set_site: the core's rule for a typed address (dots at the end)");
        }
        if side == "swift" && only(".v[].alts") {
            return Some("set_site: an alternate site that is the new site's own leaves the list");
        }
    }
    None
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let (runners, sessions, seed) = (&a[1], a[2].parse::<u64>().unwrap(), a[3].parse::<u64>().unwrap());
    let which = a.get(4).map_or("both", |s| s);
    let mut core = Side::core();
    let mut others = Vec::new();
    if which == "swift" || which == "both" {
        others.push(("swift", Side::swift(runners)));
    }
    if which == "kotlin" || which == "both" {
        others.push(("kotlin", Side::kotlin(runners)));
    }
    let mut kinds: BTreeMap<String, (u64, String)> = BTreeMap::new();
    let mut rules: BTreeMap<String, u64> = BTreeMap::new();
    let mut broken: BTreeMap<String, u64> = BTreeMap::new();
    let (mut fills, mut confirmed) = (0, 0);
    let mut ops = 0u64;
    let mut stopped = vec![0u64; others.len()];
    for n in 0..sessions {
        let mut s = Session::new(seed.wrapping_mul(1_000_003).wrapping_add(n));
        let mut first = s.start();
        first.reverse();
        // Some long enough to fill a history.
        let length = first.len() + 10 + s.rng.below(50) + if s.rng.one_in(10) { 100 } else { 0 };
        let mut live = vec![true; others.len()];
        let mut rules_kept = Rules::default();
        let mut log: Vec<String> = Vec::new();
        for _ in 0..length {
            let (op, body) = first.pop().unwrap_or_else(|| s.next());
            ops += 1;
            let want = core.op(&op, body.as_deref());
            let called = body.as_deref().and_then(|b| b.split("\"name\":\"").nth(1)).and_then(|t| t.split('"').next()).unwrap_or("");
            if let Err(e) = rules_kept.see(&op, called, &core.raw, &want) {
                if std::env::var("SHOW").is_ok() {
                    println!("{e}\n    {}\n    {op}", log.join("\n    "));
                }
                *broken.entry(e).or_default() += 1u64;
            }
            log.push(body.as_deref().map_or(op.to_string(), str::to_owned));
            if std::env::var("SHOW").is_ok() {
                log.push(format!("  -> {} asked {}", want["a"], want["asked"]).chars().take(700).collect());
            }
            for (i, (name, side)) in others.iter_mut().enumerate() {
                if !live[i] {
                    continue;
                }
                let got = side.op(&op, body.as_deref());
                if std::env::var("SHOW").is_ok() {
                    log.push(format!("  {name} -> {}", got["a"]).chars().take(400).collect());
                }
                let mut d = Vec::new();
                differ("", &want, &got, &mut d);
                if !d.is_empty() {
                    let tool = body.as_deref().and_then(|b| b.split("\"name\":\"").nth(1)).and_then(|t| t.split('"').next()).unwrap_or(op["op"].as_str().unwrap());
                    if let Some(rule) = decided(name, tool, body.as_deref().unwrap_or(""), &want, &got, &d) {
                        *rules.entry(format!("{name}: {rule}")).or_default() += 1;
                        // What was only said differently does not end the session.
                        let when = rule.starts_with("when ");
                        // Another rotation filled: the two go on differently.
                        live[i] = when || tool != "fill" && want["v"] == got["v"] && want["p"] == got["p"] && want["g"] == got["g"];
                        continue;
                    }
                    live[i] = false;
                    stopped[i] += 1;
                    let key = format!("{name} {tool} {}", d[0]);
                    let show = std::env::var("SHOW").is_ok();
                    let e = kinds.entry(key).or_insert_with(|| (0, if show { log.join("\n    ") } else { String::new() }));
                    e.0 += 1;
                }
            }
            if !live.is_empty() && !live.iter().any(|l| *l) {
                break;
            }
        }
        fills += rules_kept.fills;
        confirmed += rules_kept.confirmed;
    }
    println!("{sessions} sessions, {ops} ops; stopped at a difference: {stopped:?}");
    println!("rules (no password in a reply; no fill but on a site the user gave the login or allowed): {fills} fills, {confirmed} questions said yes to, broken {broken:?}");
    for (rule, n) in &rules {
        println!("decided {n:6} {rule}");
    }
    let mut kinds: Vec<_> = kinds.into_iter().collect();
    kinds.sort_by_key(|(_, (n, _))| std::cmp::Reverse(*n));
    for (k, (n, log)) in kinds.iter().take(60) {
        println!("{n:6} {k}{}{log}", if log.is_empty() { "" } else { "\n    " });
    }
    std::process::exit((!kinds.is_empty() || !broken.is_empty() && cfg!(not(feature = "base"))) as i32);
}
