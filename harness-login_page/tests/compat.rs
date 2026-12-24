//! Released versions and the hardened one on the same vault
//! (blood/login_page/HARDENING.md): what is stored stays readable, and what
//! a hardened device writes reads the same everywhere.

use std::collections::HashMap;
use vb_login_page::reference::login_page::{self as new, Source};
use vb_login_page::{gen, released::login_page as old};

/// Addresses with the site of their login.
fn addresses() -> Vec<(String, String)> {
    gen::cases()
        .into_iter()
        .chain(gen::random_cases(11, 200_000))
        .filter_map(|c| {
            // `open` has the host first.
            let (a, s) = if c.op == "open" { (1, 0) } else { (0, 1) };
            Some((String::from_utf8(c.args[a].clone()).ok()?, String::from_utf8(c.args[s].clone()).ok()?))
        })
        .collect()
}

#[test]
fn what_is_stored_now_reads_the_same_everywhere() {
    let mut stored = 0;
    for (a, site) in addresses() {
        let Some(kept) = new::normalize_login_url(&a, &site) else {
            continue;
        };
        stored += 1;
        let same = Some(kept.as_str());
        // Saving again changes nothing, here or on a released version.
        assert_eq!(new::normalize_login_url(&kept, &site).as_deref(), same, "{a}");
        assert_eq!(old::normalize_login_url(&kept, &site).as_deref(), same, "{a}");
        // Both open it, and the same page.
        assert_eq!(new::open_url("a.com", same).as_deref(), same, "{a}");
        assert_eq!(old::open_url("a.com", same).as_deref(), same, "{a}");
        let host = &kept[..kept.len() - page(&kept).len()];
        assert!(kept.len() <= 2048 && !kept.contains('#') && !host.contains('@'), "{a}");
    }
    println!("{stored} stored");
    assert!(stored > 20_000);
}

/// What a released version stored opens the page it opened, unless its host
/// is one browsers refuse or read otherwise.
#[test]
fn what_released_versions_stored_still_opens() {
    let mut count: HashMap<&str, usize> = HashMap::new();
    for (a, site) in addresses() {
        let Some(kept) = old::normalize_login_url(&a, &site) else {
            continue;
        };
        let was = old::open_url("a.com", Some(&kept));
        let is = new::open_url("a.com", Some(&kept));
        let what = if is == was {
            "opens the same"
        } else if kept.len() > 2048 {
            // It opened the site instead.
            assert_eq!(was.as_deref(), Some("https://a.com/"));
            "too long before, opens now"
        } else {
            let host = old::parse(&kept).map(|p| p.host).unwrap_or_default();
            let last = host.rsplit('.').next().unwrap();
            let odd = host.is_empty() || host.contains([':', '[']) || last.starts_with(|c: char| c.is_ascii_digit());
            assert!(odd, "{kept}: {was:?}, now {is:?}");
            if new::parse(&kept, Source::Stored).is_some() {
                // The same page: only the way the host is written differs.
                assert_eq!(page(is.as_deref().unwrap()), page(&kept), "{kept}");
                "opens with its host as browsers read it"
            } else {
                assert_eq!(is.as_deref(), Some("https://a.com/"));
                "no host to a browser, opens the site"
            }
        };
        *count.entry(what).or_default() += 1;
        // An edit keeps the page, without a token, or drops it.
        let edited = new::normalize_login_url(&kept, &site);
        let what = match &edited {
            Some(e) if *e == kept => "an edit keeps it",
            Some(_) => "an edit cleans it",
            None if new::parse(&kept, Source::Stored).is_none() => "an edit drops it: no host to a browser",
            // Its host as browsers read it (`127.1`) may be longer.
            None if is.as_ref().is_some_and(|u| u.len() > 2048) => "an edit drops it: too long",
            None => {
                // What is left without its token is the site itself.
                let bare = new::normalize_login_url(&kept, "").unwrap_or_else(|| panic!("{kept} of {site:?}"));
                assert_eq!(page(&bare), "/", "{kept}");
                "an edit drops it: the site alone"
            }
        };
        *count.entry(what).or_default() += 1;
    }
    println!("{count:#?}");
    assert!(count["opens the same"] > 20_000);
}

/// What follows the host and port.
fn page(url: &str) -> &str {
    let after = &url[url.find("://").unwrap() + 3..];
    &after[after.find('/').unwrap()..]
}
