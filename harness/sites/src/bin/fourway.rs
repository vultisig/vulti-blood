//! The four-way comparison: `fourway [cases] [seed]`. Ends with 1 when a
//! difference is not one of the decided classes.

use std::collections::BTreeMap;
use vb_sites::{gen, odd_addresses, rust, Answer, Runners, FIELDS};
use vulti_core::sites;

/// Why the core answers a text otherwise than the apps do, by what is in the
/// text. A text can have several reasons; the first is counted. `None` is a
/// difference nobody decided.
fn why(field: &str, t: &str) -> Option<&'static str> {
    let stored = |s: &str| s.trim().trim_end_matches('.').len() < s.trim().len().saturating_sub(1);
    let www = |s: &str| s.get(..4).is_some_and(|w| w.eq_ignore_ascii_case("www."));
    match field {
        // Read whole, as a host the vault has.
        "shown" | "name" | "key" => {
            return Some(if field == "name" && sites::without_www(t).trim_start().starts_with('.') {
                "dots before the name"
            } else if stored(t) {
                "a stored host's trailing dots are dropped"
            } else if www(t) && sites::without_www(t) == t {
                "www. is part of the site"
            } else if t.trim() != t || t.trim().trim_end_matches('.').trim() != t.trim().trim_end_matches('.') {
                "spaces beside the host"
            } else if field == "name" && t.chars().any(|c| c.is_numeric() && !c.is_ascii()) {
                "digits of another script"
            } else if !t.is_ascii() {
                "a letter newer than one app's Unicode"
            } else {
                return None;
            });
        }
        "fold" => return (!t.is_ascii()).then_some("a letter newer than one app's Unicode"),
        "trim" | "lower" | "normalize_host" => return None,
        "from_text" => {
            // The core and Kotlin split alike: the reason is a word's own.
            return t.split([' ', '\t', '\n', '\u{B}', '\u{C}', '\r']).find_map(|w| why("typed_host", w));
        }
        _ => {}
    }
    let text = t.trim_matches(|c: char| sites::is_space(c) || c.is_whitespace());
    let end = |s: &str| s.find(['/', '?', '#']).unwrap_or(s.len());
    let mut rest = text;
    if let Some(i) = text.find("://") {
        if i > end(text) {
            return Some("a scheme only before the path");
        }
        rest = &text[i + 3..];
    }
    let authority = &rest[..end(rest)];
    if authority.contains('\\') && authority.contains('@') {
        return Some("a backslash before an @");
    }
    let host = authority.rsplit('@').next().unwrap();
    let whole = sites::trim(host);
    let port = whole.rfind(':').filter(|i| !whole.starts_with('[') || whole[..*i].contains(']'));
    let after = whole.split_once(']').map_or("", |(_, a)| a);
    let no_port = &whole[..port.unwrap_or(whole.len())];
    let bare = no_port.trim_end_matches('.');
    let named = host.trim_start();
    Some(if field.starts_with("to_store") && www(named) && sites::without_www(&sites::clean(t)).starts_with("www.") {
        "www. is part of the site"
    } else if host != whole {
        "spaces beside the host"
    } else if whole.starts_with('[') && !whole.contains(']') {
        "[ without ]"
    } else if whole.starts_with('[') && !after.is_empty() && !after.strip_prefix(':').is_some_and(|p| p.bytes().all(|b| b.is_ascii_digit())) {
        "text after ]"
    } else if !whole.starts_with('[') && whole.matches(':').count() > 1 {
        "several colons"
    } else if port.is_some_and(|i| !whole[i + 1..].bytes().all(|b| b.is_ascii_digit())) {
        "no port of digits after the colon"
    } else if bare.len() + 1 < no_port.len() {
        "more than one trailing dot"
    } else if port.is_some_and(|i| sites::trim(&whole[..i]) != &whole[..i]) || sites::trim(bare) != bare {
        "spaces beside the host"
    } else if whole.contains('\u{212a}') {
        "the Kelvin sign"
    } else if t.trim() != sites::trim(t) || sites::trim(t).len() < t.len() && !t.trim_matches(|c: char| c.is_ascii()).is_empty() {
        "white space only one app knows"
    } else if field == "query" && !bare.contains('.') && bare != text {
        "a bare name inside an address"
    } else if field == "query" && !t.is_ascii() {
        "a letter newer than one app's Unicode, or a last sigma"
    } else {
        return None;
    })
}

/// Two queries find the same logins: a bare name, or a host by its site.
fn found_by(q: &Answer) -> Answer {
    q.clone().map(|q| q.map(|q| sites::normalize_host(&q).unwrap_or(q)))
}

#[derive(Default)]
struct Class {
    n: u64,
    example: String,
}

fn main() {
    let mut args = std::env::args().skip(1).map(|a| a.parse::<u64>().unwrap());
    let cases = args.next().unwrap_or(1_000_000);
    let seed = args.next().unwrap_or(1);
    let runners = Runners::new(false);
    let mut bad = 0;
    let mut r = vb_kit::Rng::new(seed);
    let chars: Vec<String> = ('\0'..=char::MAX).map(|c| format!("a{c}b")).collect();
    let random = (0..cases)
        .map(|_| if r.chance(1, 20) { gen::shared(&mut r) } else { gen::address(&mut r) })
        .collect();
    for (name, texts) in [("odd addresses", odd_addresses()), ("random", random), ("every character", chars)] {
        bad += compare(name, &runners, &texts);
    }
    println!("undecided differences: {bad}");
    std::process::exit((bad > 0) as i32);
}

fn compare(name: &str, runners: &Runners, texts: &[String]) -> u64 {
    let [kt, sw, n] = runners.ask(texts, FIELDS.len());
    println!("\n## {name}: {} texts", texts.len());
    let mut bad = 0;
    let mut classes: BTreeMap<(usize, &str, String), Class> = BTreeMap::new();
    let mut totals = [[0u64; 6]; FIELDS.len()];
    let mut browser: BTreeMap<&str, Class> = BTreeMap::new();
    for (i, t) in texts.iter().enumerate() {
        let r = rust(t);
        let node = &n[i][0];
        for f in 0..FIELDS.len() {
            let (k, s, r) = (&kt[i][f], &sw[i][f], &r[f]);
            let read;
            let (k, s, r) = if FIELDS[f] == "query" {
                read = (found_by(k), found_by(s), found_by(r));
                (&read.0, &read.1, &read.2)
            } else {
                (k, s, r)
            };
            let apps_agree = k.is_err() || s.is_err() || k == s;
            if r.is_err() {
                totals[f][if apps_agree { 0 } else { 5 }] += 1;
                continue;
            }
            let (is_k, is_s) = (k.is_ok() && r == k, s.is_ok() && r == s);
            let (slot, how) = match (apps_agree, is_k || is_s) {
                (true, true) => (0, ""),
                (true, false) => (1, "neither app"),
                (false, true) if is_k => (2, "as Kotlin"),
                (false, true) => (3, "as Swift"),
                (false, false) => (4, "neither app"),
            };
            totals[f][slot] += 1;
            if slot == 0 {
                continue;
            }
            let both = if apps_agree { "apps agree, " } else { "apps differ, " };
            let class = why(FIELDS[f], t);
            // Whatever the class: a site neither app gives is the browser's.
            // A number alone is a name a person types (docs/SPEC.md 6.7).
            let site = |a: &Answer| a.clone().ok().flatten().and_then(|h| sites::normalize_host(&h).ok());
            let ours = site(r);
            let safe = !matches!(FIELDS[f], "lookup" | "typed_host")
                || ours.is_none()
                || ours == site(&kt[i][2])
                || ours == site(&sw[i][2])
                || ours == site(node)
                || class == Some("spaces beside the host")
                || t.find(['/', '?', '#']).is_some_and(|i| class == Some("a scheme only before the path") && ours == sites::lookup(&t[..i]))
                || node.is_err()
                || ours.as_ref().is_some_and(|h| !h.contains('.') && site(node).is_some_and(|n| n.parse::<std::net::Ipv4Addr>().is_ok()));
            if class.is_none() || !safe {
                bad += 1;
                if bad <= 40 {
                    println!("UNDECIDED {} {t:?}: Kotlin {k:?} Swift {s:?} core {r:?} browser {node:?}", FIELDS[f]);
                }
            }
            let c = classes.entry((f, class.unwrap_or("?"), format!("{both}core {how}"))).or_default();
            c.n += 1;
            if c.example.is_empty() || (t.len() < 24 && t.len() + 60 < c.example.len()) {
                c.example = format!("{t:?}: K {} S {} core {}", show(k), show(s), show(r));
            }
        }
        // Beside the browser, for what is typed.
        if let Ok(host) = node {
            let page = host.as_deref().and_then(|h| sites::normalize_host(h).ok());
            let ours = r[2].clone().unwrap();
            let c = match (&ours, &page, host) {
                (Some(a), Some(b), _) if a == b => "same site",
                (Some(a), Some(b), _) if !a.contains('.') && b.parse::<std::net::Ipv4Addr>().is_ok() => "a number alone: a name typed, an address to the browser",
                (Some(_), Some(_), _) => "ANOTHER SITE",
                (Some(_), None, None) => "browser refuses, core reads a host",
                (Some(_), None, Some(_)) => "browser's host is no site to the core, core reads one",
                (None, Some(_), _) => "core refuses, browser opens",
                (None, None, _) => "neither",
            };
            bad += (c == "ANOTHER SITE") as u64;
            let e = browser.entry(c).or_default();
            e.n += 1;
            if c == "ANOTHER SITE" && e.n <= 12 || e.example.is_empty() {
                e.example += &format!(" {t:?} core {ours:?} browser {host:?};");
            }
        }
    }
    println!("| function | same as the apps | apps agree, core differs | apps differ: as Kotlin | as Swift | as neither | apps differ, left |");
    println!("|---|---|---|---|---|---|---|");
    for (f, t) in FIELDS.iter().zip(totals) {
        println!("| {f} | {} | {} | {} | {} | {} | {} |", t[0], t[1], t[2], t[3], t[4], t[5]);
    }
    println!("\nclasses:");
    for ((f, class, how), c) in &classes {
        println!("{} | {class} | {how} | {} | {}", FIELDS[*f], c.n, c.example);
    }
    println!("\nbeside a browser:");
    for (c, e) in &browser {
        println!("{c} | {} |{}", e.n, e.example);
    }
    bad
}

fn show(a: &Answer) -> String {
    match a {
        Err(()) => "-".into(),
        Ok(None) => "none".into(),
        Ok(Some(s)) => format!("{s:?}"),
    }
}
