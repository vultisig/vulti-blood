//! A login's optional login page: the true sign-in address, kept beside
//! the site ([`vulti_core::vault::Entry::login_url`]).
//!
//! Only what the user gives is ever stored: typed, shared from a browser,
//! a CSV row's URL, or the address a browser hands over with a save. It is
//! cut down to scheme, host, path and the query parameters that only say
//! which page it is (`?action=login`) before it is stored, so no token,
//! other query, fragment or credentials in the address reach the vault.

use vulti_core::health::change_password_url;
use vulti_core::quick::normalize_host;
use vulti_core::vault::Entry;

/// Longest address looked at.
const MAX_LEN: usize = 2048;

pub struct Parts {
    https: bool,
    /// Lowercase, without a port.
    pub host: String,
    /// Only a port that is not the scheme's own.
    port: Option<u16>,
    /// Starts with `/`.
    path: String,
    /// `?` and the kept parameters ([`kept_query`]), or empty.
    query: String,
}

/// Parameters that pick a page, not a person or a session: a sign-in page
/// such as `index.php?action=login` is only that page with them.
const PAGE_KEYS: &[&str] = &[
    "a",
    "act",
    "action",
    "cmd",
    "controller",
    "do",
    "flow",
    "form",
    "m",
    "mode",
    "module",
    "op",
    "option",
    "p",
    "page",
    "route",
    "screen",
    "section",
    "step",
    "tab",
    "task",
    "type",
    "view",
];
/// A parameter with no value that is kept (`index.php?login`).
const PAGE_WORDS: &[&str] = &[
    "account", "auth", "login", "logon", "signin", "sign_in", "sign-in",
];

/// The parameters of `query` (after `?`, before `#`) that only pick a page:
/// a key in [`PAGE_KEYS`] with a short plain value, or a word in
/// [`PAGE_WORDS`] alone. Anything else (a token, an email, a return
/// address) is dropped.
fn kept_query(query: &str) -> String {
    let plain = |v: &str| {
        !v.is_empty()
            && v.len() <= 32
            && v.bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"_./-".contains(&b))
    };
    let kept: Vec<&str> = query
        .split('&')
        .filter(|kv| match kv.split_once('=') {
            Some((k, v)) => PAGE_KEYS.contains(&k.to_ascii_lowercase().as_str()) && plain(v),
            None => PAGE_WORDS.contains(&kv.to_ascii_lowercase().as_str()),
        })
        .collect();
    if kept.is_empty() {
        String::new()
    } else {
        format!("?{}", kept.join("&"))
    }
}

pub fn parse(address: &str) -> Option<Parts> {
    let s = address.trim();
    // Printable ASCII only, as browsers hand addresses over (punycode,
    // percent-encoding). A backslash is read as a slash by browsers.
    if s.is_empty()
        || s.len() > MAX_LEN
        || !s.bytes().all(|b| b.is_ascii_graphic())
        || s.contains('\\')
    {
        return None;
    }
    let end = s.find(['/', '?', '#']).unwrap_or(s.len());
    let (https, rest, typed_bare) = match s.find("://").filter(|i| *i < end) {
        Some(i) => match s[..i].to_ascii_lowercase().as_str() {
            "https" => (true, &s[i + 3..], false),
            "http" => (false, &s[i + 3..], false),
            _ => return None,
        },
        // Typed without a scheme ("accounts.example.com/signin"): https.
        None => (true, s, true),
    };
    let end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
    let (authority, after) = rest.split_at(end);
    // Credentials in the address are dropped.
    let hostport = authority.rsplit('@').next()?;
    let (host, port) = if hostport.starts_with('[') {
        let close = hostport.find(']')?;
        (&hostport[..=close], &hostport[close + 1..])
    } else {
        match hostport.rfind(':') {
            Some(i) => (&hostport[..i], &hostport[i..]),
            None => (hostport, ""),
        }
    };
    let port = match port.strip_prefix(':') {
        Some(p) if !p.is_empty() && p.len() <= 5 && p.bytes().all(|b| b.is_ascii_digit()) => {
            Some(p.parse::<u16>().ok().filter(|p| *p != 0)?)
        }
        Some(_) => return None,
        None if port.is_empty() => None,
        None => return None,
    };
    let host = host.trim_end_matches('.').to_ascii_lowercase();
    normalize_host(&host).ok()?;
    // Without a scheme, "tel:123" or "mailto:x" must not read as a host.
    if typed_bare && !host.contains('.') && !host.starts_with('[') {
        return None;
    }
    let path = &after[..after.find(['?', '#']).unwrap_or(after.len())];
    let query = match after
        .find('?')
        .filter(|q| after.find('#').is_none_or(|f| *q < f))
    {
        Some(q) => kept_query(&after[q + 1..after.find('#').unwrap_or(after.len())]),
        None => String::new(),
    };
    if path.contains(['"', '<', '>', '^', '`', '{', '|', '}']) {
        return None;
    }
    let path = if path.is_empty() {
        "/".to_owned()
    } else {
        path.to_owned()
    };
    let port = port.filter(|p| *p != if https { 443 } else { 80 });
    Some(Parts {
        https,
        host,
        port,
        path,
        query,
    })
}

impl Parts {
    fn text(&self) -> String {
        let scheme = if self.https { "https" } else { "http" };
        match self.port {
            Some(p) => format!("{scheme}://{}:{p}{}{}", self.host, self.path, self.query),
            None => format!("{scheme}://{}{}{}", self.host, self.path, self.query),
        }
    }
}

/// The login page to store for an address the user gave, for a login whose
/// site is `site`. Keeps scheme, host (with a port that is not the scheme's
/// own), path, and the query parameters that only pick a page
/// (`?action=login`, [`kept_query`]). Any other query, the fragment and any
/// credentials are dropped.
/// Only `https` and `http` are taken; a typed address without a scheme is
/// read as `https`. `None` for anything else, and for `https://<site>/`
/// alone, which says nothing the site does not.
pub fn normalize_login_url(address: &str, site: &str) -> Option<String> {
    let p = parse(address)?;
    let site = site.trim().trim_end_matches('.').to_ascii_lowercase();
    if p.https && p.port.is_none() && p.path == "/" && p.query.is_empty() && p.host == site {
        return None;
    }
    Some(p.text())
}

/// What "Open site" and "Change password on site" open: the login page if
/// the login has one, otherwise `https://<host>/`. `None` without either.
pub fn open_url(host: &str, login_url: Option<&str>) -> Option<String> {
    login_url
        .and_then(parse)
        .map(|p| p.text())
        .or_else(|| change_password_url(host))
}

/// The login page a locked save may bring into the vault with a new login:
/// its own, normalised again, and only when it is on the login's own site
/// (the same registrable domain). A single locked device can so never point
/// a login at another site.
pub fn of_proposal(entry: &Entry) -> Option<String> {
    let p = parse(entry.login_url.as_deref()?)?;
    let site = normalize_host(&entry.host).ok()?;
    if normalize_host(&p.host).ok()? != site {
        return None;
    }
    normalize_login_url(&p.text(), &entry.host)
}
