//! What is already in vaults: `stored [cases] [seed]`. For each address, the
//! site every released app stores for a login saved there (its own code, at
//! RELEASED_COMMIT), and whether the login is still found on the page the
//! address opens (the host Node's URL parser gives). A login the released
//! core found there and the new rule does not is listed.

use std::collections::BTreeMap;
use vb_sites::{gen, odd_addresses, Runners};
use vulti_core::sites;

const FORMS: [&str; 6] = [
    "Kotlin, new login", "Kotlin, edited", "Kotlin, imported",
    "Swift, new or imported", "Swift, edited", "Swift, saved while locked",
];

fn main() {
    let mut args = std::env::args().skip(1).map(|a| a.parse::<u64>().unwrap());
    let cases = args.next().unwrap_or(1_000_000);
    let mut r = vb_kit::Rng::new(args.next().unwrap_or(1));
    let mut texts = odd_addresses();
    texts.extend((0..cases).map(|_| gen::address(&mut r)));
    let [k, s, n] = Runners::new(true).ask(&texts, 3);
    let released = |h: &str| released_core::quick::normalize_host(h).ok();
    let before = |h: &str| apps_core::quick::normalize_host(h).ok();
    let mut counts = [[0u64; 6]; 6];
    let mut lost: BTreeMap<(&str, usize), (u64, String)> = BTreeMap::new();
    let mut gained: BTreeMap<&str, (u64, String)> = BTreeMap::new();
    for i in 0..texts.len() {
        let Ok(Some(page)) = &n[i][0] else { continue };
        // `bank.com..` was typed by mistake: its login is used on `bank.com`.
        // The page of that very name is another host, and gets nothing now.
        let cut = page.ends_with('.');
        let page = &page.trim_end_matches('.').to_owned();
        let site = sites::normalize_host(page).ok();
        for (f, host) in k[i].iter().chain(&s[i]).enumerate() {
            let Ok(Some(host)) = host else { continue };
            counts[f][0] += 1;
            let old = released(page).is_some() && released(host) == released(page);
            let base = site.is_some() && before(host) == site;
            let new = site.is_some() && sites::site_of_login(host) == site;
            counts[f][1] += old as u64;
            counts[f][2] += base as u64;
            counts[f][3] += new as u64;
            let example = || format!("typed {:?}, stored {host:?}, page {page:?}", texts[i]);
            if old && !new {
                counts[f][4] += 1;
                let shared = released(page).is_some_and(|d| sites::SHARED_HOSTING.contains(&d.as_str()));
                let last = page.rsplit('.').next().unwrap();
                let class = if cut && (last.starts_with("0x") || last.bytes().all(|b| b.is_ascii_digit())) {
                    "no page: without its dots it ends in a number, which browsers refuse"
                } else if shared && sites::site_of_login(host) == released(page) {
                    "one customer's login stored as the shared domain"
                } else if shared {
                    "one customer's login stored under another of its names"
                } else {
                    "OTHER"
                };
                let e = lost.entry((class, f)).or_insert_with(|| (0, example()));
                e.0 += 1;
                if example().len() < e.1.len() {
                    e.1 = example();
                }
            }
            if new && !old {
                counts[f][5] += 1;
                let class = if page.parse::<std::net::Ipv4Addr>().is_ok() { "an IPv4 address in another form" } else { "other" };
                let e = gained.entry(class).or_insert_with(|| (0, example()));
                e.0 += 1;
            }
        }
    }
    println!("{} addresses", texts.len());
    println!("| stored by | stored | found, released | found, a7ca1a9 | found, new rule | lost | gained |");
    println!("|---|---|---|---|---|---|---|");
    for (f, c) in FORMS.iter().zip(counts) {
        println!("| {f} | {} | {} | {} | {} | {} | {} |", c[0], c[1], c[2], c[3], c[4], c[5]);
    }
    for ((class, f), (n, e)) in &lost {
        println!("lost | {class} | {} | {n} | {e}", FORMS[*f]);
    }
    for (class, (n, e)) in &gained {
        println!("gained | {class} | {n} | {e}");
    }
    std::process::exit(lost.keys().any(|(c, _)| *c == "OTHER") as i32);
}
