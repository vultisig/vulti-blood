//! A login's optional login page: the true sign-in address, kept beside
//! the site ([`vulti_core::vault::Entry::login_url`]).
//!
//! Only what the user gives is ever stored: typed, shared from a browser,
//! a CSV row's URL, or the address a browser hands over with a save. It is
//! cut down to scheme, host, path and the query parameters that only say
//! which page it is (`?action=login`) before it is stored, so no other
//! query, fragment or credentials in the address reach the vault, nor what
//! may be a token in the path or in those parameters. What cannot be told
//! from a page's name is kept: a token made only of short words, one under
//! 22 characters in the path, or a UUID there.

use vulti_core::health::change_password_url;
use vulti_core::quick::normalize_host;
use vulti_core::vault::Entry;
use std::net::{IpAddr, Ipv4Addr, Ipv6Addr};

/// Longest address looked at, and longest one stored.
const MAX_LEN: usize = 2048;

/// Who an address comes from.
#[derive(Clone, Copy, PartialEq)]
pub enum Source {
    /// The user, a browser, a file, or a locked device: to be stored.
    Given,
    /// The vault, to be opened. A released version may have stored it, and
    /// what it kept still opens.
    Stored,
}

pub struct Parts {
    https: bool,
    /// Lowercase, without a port ([`url_host`]).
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

/// Parts of the words sign-in pages are named by: a page name longer than
/// ten letters has one of them.
const PAGE_NAME_PARTS: &[&str] = &[
    "account", "admin", "anmeld", "auth", "autent", "bank", "conne", "customer", "ident", "kunde",
    "log", "member", "page", "pass", "portal", "regis", "sesion", "session", "sign", "user",
    "verif",
];

/// Where `part` first is in `s`, in any case. Like [`among`], it makes no
/// lowercase copy: what is dropped from an address may be a secret, and
/// nothing here leaves one behind in memory.
fn position(s: &str, part: &str) -> Option<usize> {
    s.as_bytes()
        .windows(part.len())
        .position(|w| w.eq_ignore_ascii_case(part.as_bytes()))
}

fn among(words: &[&str], s: &str) -> bool {
    words.iter().any(|w| w.eq_ignore_ascii_case(s))
}

/// More than four capitals among small letters: not how names are written.
fn odd_case(s: &str) -> bool {
    s.bytes().any(|b| b.is_ascii_lowercase())
        && s.bytes().filter(u8::is_ascii_uppercase).count() > 4
}

/// Whether `value` reads as a page's name or number (`login`, `UserLogin2`,
/// `account/login`, `com_users`, `b2b`, `1024`) and not as a token: at most
/// four words of letters between `_./-`, each ten letters at most, or 20
/// with a sign-in word in it; at most four digits, at the end of a word or
/// in one short word; at most four capitals unless all are.
fn page_name(value: &str) -> bool {
    let digits = value.bytes().filter(u8::is_ascii_digit).count();
    if value.is_empty() || value.len() > 32 || digits > 4 || odd_case(value) {
        return false;
    }
    let (mut words, mut mixed) = (0, 0);
    value.split(['_', '.', '/', '-']).all(|word| {
        words += !word.is_empty() as usize;
        let letters = word.trim_end_matches(|c: char| c.is_ascii_digit());
        if letters.bytes().all(|b| b.is_ascii_alphabetic()) {
            let named = || {
                PAGE_NAME_PARTS
                    .iter()
                    .any(|p| position(letters, p).is_some())
            };
            words <= 4 && (letters.len() <= 10 || letters.len() <= 20 && named())
        } else {
            mixed += 1;
            words <= 4
                && mixed == 1
                && word.len() <= 4
                && word.bytes().all(|b| b.is_ascii_alphanumeric())
        }
    })
}

/// Any short plain value: what released versions kept.
fn plain(value: &str) -> bool {
    !value.is_empty()
        && value.len() <= 32
        && value
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"_./-".contains(&b))
}

/// The parameters of `query` (after `?`, before `#`) that only pick a page:
/// a key in [`PAGE_KEYS`] with a page's name ([`page_name`]), or a word in
/// [`PAGE_WORDS`] alone. Anything else (a token, an email, a return
/// address) is dropped.
fn kept_query(query: &str, source: Source) -> String {
    let value = match source {
        Source::Given => page_name,
        Source::Stored => plain,
    };
    let kept: Vec<&str> = query
        .split('&')
        .filter(|kv| match kv.split_once('=') {
            Some((k, v)) => among(PAGE_KEYS, k) && value(v),
            None => among(PAGE_WORDS, kv),
        })
        .collect();
    if kept.is_empty() {
        String::new()
    } else {
        format!("?{}", kept.join("&"))
    }
}

/// `path` without what may be a token: the parameters of its parts
/// (`;jsessionid=...`), a session in a part of its own (ASP.NET's
/// `(S(...))`), and a part with a long random run in it ([`random`]) with
/// all that follows.
fn kept_path(path: &str) -> String {
    let mut kept = String::with_capacity(path.len());
    for part in path.split('/').skip(1) {
        let end = [";", "%3b"].iter().filter_map(|s| position(part, s)).min();
        let part = &part[..end.unwrap_or(part.len())];
        let b = part.as_bytes();
        if b.len() > 3
            && b[0] == b'('
            && b[1].is_ascii_alphabetic()
            && b[2] == b'('
            && b.ends_with(b")")
        {
            continue;
        }
        kept.push('/');
        if random(part) {
            break;
        }
        kept.push_str(part);
    }
    kept
}

/// Whether a part of a path looks random and has room for a 128-bit token:
/// 22 characters or more, where what mixes letters and digits, is a long
/// number or has an odd case is 22 characters or half of it, or there is
/// any and the part as a whole has an odd case. A UUID (a tenant's, in many
/// addresses) and a word with a number after it do not count.
fn random(part: &str) -> bool {
    let uuid = part.len() == 36
        && part.bytes().enumerate().all(|(i, b)| match i {
            8 | 13 | 18 | 23 => b == b'-',
            _ => b.is_ascii_hexdigit(),
        });
    if part.len() < 22 || uuid {
        return false;
    }
    let mut sum = 0;
    for (i, piece) in part.split('%').enumerate() {
        // The two digits of a percent-encoding are not part of a run.
        let piece = if i == 0 {
            piece
        } else {
            piece.get(2..).unwrap_or("")
        };
        for run in piece.split(|c: char| !c.is_ascii_alphanumeric()) {
            let letters = run.trim_end_matches(|c: char| c.is_ascii_digit());
            let word = letters.bytes().all(|b| b.is_ascii_alphabetic());
            if !word || run.len() - letters.len() > 4 || odd_case(letters) {
                sum += run.len();
            }
        }
    }
    sum >= 22 || sum * 2 >= part.len() || (sum > 0 && odd_case(part))
}

/// `host` as an address holds it: an IPv6 address in brackets, an IPv4 one
/// without, in its usual form. `None` for what is not a host name or an IP
/// address.
fn url_host(host: &str) -> Option<String> {
    normalize_host(host).ok()?;
    let bare = host
        .strip_prefix('[')
        .and_then(|h| h.strip_suffix(']'))
        .unwrap_or(host);
    Some(match bare.parse::<IpAddr>() {
        Ok(IpAddr::V6(_)) => format!("[{bare}]"),
        Ok(IpAddr::V4(ip)) => ip.to_string(),
        // A name never ends in a number: browsers read such a host as an
        // IPv4 address, or refuse it.
        Err(_) if ends_in_number(host) => ipv4(host)?.to_string(),
        Err(_) => host.to_owned(),
    })
}

fn ends_in_number(host: &str) -> bool {
    host.rsplit('.')
        .next()
        .is_some_and(|l| l.bytes().all(|b| b.is_ascii_digit()) || number(l).is_some())
}

/// An IPv4 address as browsers read one: up to four numbers, the last
/// filling what is left (`127.1`).
fn ipv4(host: &str) -> Option<Ipv4Addr> {
    let parts: Vec<u32> = host.split('.').map(number).collect::<Option<_>>()?;
    let (last, front) = parts.split_last()?;
    if front.len() > 3 || front.iter().any(|p| *p > 255) {
        return None;
    }
    let mut ip = u64::from(*last);
    if ip >= 1 << (8 * (4 - front.len())) {
        return None;
    }
    for (i, p) in front.iter().enumerate() {
        ip |= u64::from(*p) << (8 * (3 - i));
    }
    Some(Ipv4Addr::from(ip as u32))
}

/// A part of an IPv4 address: decimal, octal after `0`, hex after `0x`.
/// `s` is lowercase.
fn number(s: &str) -> Option<u32> {
    let (digits, radix) = match s.strip_prefix("0x") {
        Some("") => return Some(0),
        Some(hex) => (hex, 16),
        None if s.len() > 1 && s.starts_with('0') => (&s[1..], 8),
        None => (s, 10),
    };
    u32::from_str_radix(digits, radix).ok()
}

fn is_ipv6(s: &str) -> bool {
    s.parse::<Ipv6Addr>().is_ok()
}

pub fn parse(address: &str, source: Source) -> Option<Parts> {
    let s = address.trim();
    let max_len = match source {
        Source::Given => MAX_LEN,
        // Released versions counted an address typed without a scheme
        // before they added it.
        Source::Stored => MAX_LEN + "https://".len(),
    };
    // Printable ASCII only, as browsers hand addresses over (punycode,
    // percent-encoding). A backslash is read as a slash by browsers.
    if s.is_empty()
        || s.len() > max_len
        || !s.bytes().all(|b| b.is_ascii_graphic())
        || s.contains('\\')
    {
        return None;
    }
    let end = s.find(['/', '?', '#']).unwrap_or(s.len());
    let (https, rest, typed_bare) = match s.find("://").filter(|i| *i < end) {
        Some(i) if s[..i].eq_ignore_ascii_case("https") => (true, &s[i + 3..], false),
        Some(i) if s[..i].eq_ignore_ascii_case("http") => (false, &s[i + 3..], false),
        Some(_) => return None,
        // Typed without a scheme ("accounts.example.com/signin"): https.
        None => (true, s, true),
    };
    let end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
    let (authority, after) = rest.split_at(end);
    // Without a scheme, "mailto:jo@example.com" is not a host with
    // credentials, and "jo@example.com" is an email address.
    if typed_bare && authority.contains('@') {
        return None;
    }
    // Credentials in the address are dropped.
    let hostport = authority.rsplit('@').next()?;
    let (host, port) = if hostport.starts_with('[') {
        let close = hostport.find(']')?;
        (&hostport[..=close], &hostport[close + 1..])
    } else {
        match hostport.rfind(':') {
            // An IPv6 address without its brackets: the last part is a port
            // when what is before it is a whole address, as every version
            // has read it.
            Some(i) if !is_ipv6(&hostport[..i]) && is_ipv6(hostport) => (hostport, ""),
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
    // Nor must "tel:123" or "login" read as a host.
    if typed_bare && !host.contains('.') && !host.starts_with('[') {
        return None;
    }
    let host = url_host(&host)?;
    let path = &after[..after.find(['?', '#']).unwrap_or(after.len())];
    let query = match after
        .find('?')
        .filter(|q| after.find('#').is_none_or(|f| *q < f))
    {
        Some(q) => kept_query(
            &after[q + 1..after.find('#').unwrap_or(after.len())],
            source,
        ),
        None => String::new(),
    };
    if path.contains(['"', '<', '>', '^', '`', '{', '|', '}']) {
        return None;
    }
    let mut path = match source {
        Source::Given => kept_path(path),
        Source::Stored => path.to_owned(),
    };
    if path.is_empty() {
        path.push('/');
    }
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
/// own), path without session parameters and tokens ([`kept_path`]), and
/// the query parameters that only pick a page (`?action=login`,
/// [`kept_query`]). Any other query, the fragment and any credentials are
/// dropped.
/// Only `https` and `http` are taken; a typed address without a scheme is
/// read as `https`. `None` for anything else, and for `https://<site>/`
/// alone, which says nothing the site does not.
pub fn normalize_login_url(address: &str, site: &str) -> Option<String> {
    let p = parse(address, Source::Given)?;
    let site = site.trim().trim_end_matches('.').to_ascii_lowercase();
    if p.https
        && p.port.is_none()
        && p.path == "/"
        && p.query.is_empty()
        && url_host(&site).as_ref() == Some(&p.host)
    {
        return None;
    }
    Some(p.text()).filter(|t| t.len() <= MAX_LEN)
}

/// What "Open site" and "Change password on site" open: the login page if
/// the login has one, otherwise `https://<host>/`. `None` without either.
/// A page a released version stored opens as it did, with anything newer
/// versions would not store; it is cleaned when the login is next edited.
pub fn open_url(host: &str, login_url: Option<&str>) -> Option<String> {
    login_url
        .and_then(|u| parse(u, Source::Stored))
        .map(|p| p.text())
        .or_else(|| site_url(host))
}

/// `https://<host>/`, only when that is an address. `host` is a site as an
/// entry has it, so it may have a port, and an IPv6 address may lack its
/// brackets.
fn site_url(host: &str) -> Option<String> {
    let h = host.trim();
    let url = if is_ipv6(h) {
        format!("https://[{h}]/")
    } else {
        change_password_url(h)?
    };
    parse(&url, Source::Stored).map(|p| p.text())
}

/// The login page a locked save may bring into the vault with a new login:
/// its own, normalised again, and only when it is on the login's own site
/// (the same registrable domain). A single locked device can so never point
/// a login at another site.
pub fn of_proposal(entry: &Entry) -> Option<String> {
    let p = parse(entry.login_url.as_deref()?, Source::Given)?;
    let site = normalize_host(&entry.host).ok()?;
    if normalize_host(&p.host).ok()? != site {
        return None;
    }
    normalize_login_url(&p.text(), &entry.host)
}
