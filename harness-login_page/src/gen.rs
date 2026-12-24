//! The cases: fixed ones for every edge the Rust branches on ([`cases`],
//! which end with some random ones), and fresh random ones
//! ([`random_cases`]). Deterministic.

use crate::{sites, LoginPage};
use vb_kit::Rng;

pub const OPS: [&str; 3] = ["normalize", "open", "of_proposal"];

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: &'static str,
    pub args: Vec<Vec<u8>>,
}

pub fn run(u: &dyn LoginPage, c: &Case) -> Option<Vec<u8>> {
    let a = &c.args;
    match c.op {
        "normalize" => u.normalize(&a[0], &a[1]),
        "open" => u.open(&a[0], &a[1]),
        "of_proposal" => u.of_proposal(&a[0], &a[1], &a[2], &a[3]),
        op => panic!("no operation {op}"),
    }
}

fn normalize(address: impl AsRef<[u8]>, site: impl AsRef<[u8]>) -> Case {
    Case { op: "normalize", args: vec![address.as_ref().to_vec(), site.as_ref().to_vec()] }
}

fn open(host: impl AsRef<[u8]>, url: impl AsRef<[u8]>) -> Case {
    Case { op: "open", args: vec![host.as_ref().to_vec(), url.as_ref().to_vec()] }
}

/// With the sites its caller must pass, looked up by Vulti's own code.
fn proposal(url: &str, host: &str) -> Case {
    let (site, page) = sites(url, host);
    Case { op: "of_proposal", args: [url, host, &site, &page].map(|s| s.as_bytes().to_vec()).to_vec() }
}

/// The addresses of login_page.rs's own tests (site example.com).
const RUST_TESTS: &[&str] = &[
    "https://accounts.example.com/signin", "  HTTPS://Accounts.Example.COM/SignIn  ",
    "http://example.com/login", "https://example.com/a/b/", "https://example.com./login",
    "https://example.com/login?next=/home&token=abc#top", "https://example.com/login#frag?x",
    "https://jo:secret@example.com/login", "https://jo@example.com/login?u=jo",
    "https://bitcointalk.org/index.php?action=login",
    "https://example.com/index.php?Action=Login&sid=9f8e7d6c5b4a&email=jo@x.com#top",
    "https://example.com/index.php?login&next=%2Fhome",
    "https://example.com/?mode=a-very-long-value-that-is-not-a-page-name-at-all",
    "https://example.com?session=1", "https://example.com/#/login", "https://example.com",
    "https://example.com/", "https://EXAMPLE.com:443/", "example.com", "https://login.example.com/",
    "http://example.com/", "https://example.com:8443/", "http://example.com:80/x",
    "http://192.168.1.10:8080/admin", "https://[::1]:8443/x", "https://[::1]/x",
    "http://localhost:3000/login", "https://example.com:0/x", "https://example.com:99999/x",
    "https://example.com:/x", "https://example.com:80a/x", "https://[::1]x/y",
    "accounts.example.com/signin", "example.com/login?x=1", "example.com:8443/login", "", "   ",
    "ftp://example.com/x", "file:///etc/passwd", "javascript:alert(1)",
    "javascript://example.com/%0aalert(1)", "data:text/html,<p>", "mailto:jo@example.com", "tel:123",
    "otpauth://totp/x?secret=abc", "vulti://example.com/x", "https://", "https:///x",
    "https://exa mple.com/x", "https://example.com/a b", "https://example.com\\@evil.com/x",
    "https://example.com/\u{e9}", "https://ex\u{e4}mple.com/x", "https://example.com/<script>",
    "https://exa_mple.com/x", "https://example.com/x\ny", "login", "/login", "//example.com/login",
];

const PAGE_KEYS: &[&str] = &[
    "a", "act", "action", "cmd", "controller", "do", "flow", "form", "m", "mode", "module", "op",
    "option", "p", "page", "route", "screen", "section", "step", "tab", "task", "type", "view",
];
const PAGE_WORDS: &[&str] = &["account", "auth", "login", "logon", "signin", "sign_in", "sign-in"];
const OTHER_KEYS: &[&str] = &[
    "token", "sid", "PHPSESSID", "utm_source", "utm_medium", "fbclid", "gclid", "next", "return_to",
    "email", "code", "state", "ac", "actions", "", "id", "%61ction", "action ", "\u{17f}tep", "tas\u{212a}",
];

/// Around an address: what Unicode calls white space, and what it does not.
const SPACES: &[&str] = &[
    " ", "\t", "\n", "\r\n", "\u{b}", "\u{c}", "\u{85}", "\u{a0}", "\u{1680}", "\u{2000}", "\u{200a}",
    "\u{2028}", "\u{2029}", "\u{202f}", "\u{205f}", "\u{3000}", " \u{a0}\t\u{3000}", "\u{1c}", "\u{1f}",
    "\0", "\u{180e}", "\u{200b}", "\u{2060}", "\u{feff}", "\u{84}", "\u{2007}", "\u{200b} ",
];

const HOSTS: &[&str] = &[
    "example.com", "Example.COM", "accounts.example.com", "example.com.", "example.com...", ".example.com",
    "example..com", "a.b.c.example.co.uk", "example.co.uk", "co.uk", "uk", "com", "me.github.io",
    "github.io", "x.y.blogspot.com", "localhost", "router", "xn--mnchen-3ya.de", "XN--MNCHEN-3YA.DE",
    "m\u{fc}nchen.de", "\u{4f8b}\u{3048}.jp", "xn--fsqu00a.xn--0zwm56d", "exa_mple.com", "-a-.com", "-",
    "a", ".", "..", "", "192.168.1.10", "10.0.1.10", "127.0.0.1", "127.1", "2130706433", "0x7f.0.0.1",
    "0177.0.0.1", "01.2.3.4", "256.256.256.256", "1.2.3.4.5", "1.2.3.4.", "[1.2.3.4]", "[01.2.3.4]",
    "[256.1.1.1]", "::1", "1::2", "[::1]", "[::]", "[::1].", "[::1", "::1]", "[]", "[", "]", "[[::1]]",
    "[2001:DB8::1]", "[2001:db8:0:0:0:0:0:1]", "[1:2:3:4:5:6:7:8]", "[1:2:3:4:5:6:7:8:9]",
    "[1:2:3:4:5:6:7::]", "[::2:3:4:5:6:7:8]", "[1:2:3:4:5:6:7:8::]", "[1:2:3:4::5:6:7:8]",
    "[::ffff:1.2.3.4]", "[1:2:3:4:5:6:1.2.3.4]", "[1:2:3:4:5:6:7:1.2.3.4]", "[1.2.3.4::]",
    "[::1.2.3.4:5]", "[1:1.2.3.4::]", "[1:1.2.3.4::5]", "[1::2::3]", "[:::]", "[:]", "[12345::]", "[0001::00002]", "[g::]", "[fe80::1%25en0]",
    "[fe80::1%1]", "[v1.x]", "[::1.2.3]", "[::1.2.3.256]", "[::01.2.3.4]", "[a.com]", "a:b", "a%2ecom",
    "example.com%00", "a,b.com", "a+b.com",
];

const PORTS: &[&str] = &[
    "", ":443", ":80", ":8080", ":1", ":65535", ":65536", ":99999", ":100000", ":0", ":00000", ":00080",
    ":0443", ":00443", ":000443", ":", "::", ":80:80", ":80a", ":+80", ":-1", ": 80", ":\u{663}",
];

/// `n` bytes of labels of 63 characters at most.
fn long_host(n: usize) -> String {
    (0..n).map(|i| if i % 64 == 63 { '.' } else { 'a' }).collect()
}

/// Every edge, then 260 random cases.
pub fn cases() -> Vec<Case> {
    let mut v = Vec::new();
    for a in RUST_TESTS {
        v.push(normalize(a, "example.com"));
    }
    for h in HOSTS {
        v.push(normalize(format!("https://{h}/x"), "example.com"));
        v.push(normalize(format!("{h}:8443/x"), "example.com"));
        v.push(open(h, ""));
        v.push(proposal(&format!("https://login.{h}/x"), h));
    }
    for p in PORTS {
        v.push(normalize(format!("https://example.com{p}/"), "example.com"));
        v.push(normalize(format!("http://example.com{p}"), "example.com"));
        v.push(normalize(format!("https://[::1]{p}/x"), "example.com"));
        v.push(open(format!("example.com{p}"), ""));
    }
    for s in SPACES {
        v.push(normalize(format!("{s}https://example.com/x{s}"), "a.com"));
        v.push(normalize("https://example.com/", format!("{s}Example.com.{s}")));
        v.push(open(format!("{s}Example.com.{s}"), ""));
        v.push(normalize(s, s));
    }
    // Every ASCII character, and the first past it, in each part.
    for c in 0..=0x80u8 {
        let c = c as char;
        v.push(normalize(format!("https://example.com/a{c}b"), ""));
        v.push(normalize(format!("https://exa{c}mple.com/login"), ""));
        v.push(normalize(format!("https://example.com/x?page=a{c}b"), ""));
        v.push(open(format!("exa{c}mple.com"), ""));
    }
    for k in PAGE_KEYS.iter().chain(PAGE_WORDS).chain(OTHER_KEYS) {
        let up = k.to_ascii_uppercase();
        v.push(normalize(format!("https://example.com/i.php?{k}=x1&{up}=Y&{k}&{up}&{k}="), ""));
    }
    for q in [
        "", "?", "&", "&&", "=", "==", "=a", "a=", "a==", "a=b=c", "a=b&&login&", "&a=b", "?a=b", "a=b?c",
        "a=b&a=c", "login=", "login=1", "a=b;m=c", "a=b/../c", "a=%20", "a=b#", "a=b#&m=c", "login#login",
        "#?a=b", "sid=1&a=b&token=2&login&x",
    ] {
        v.push(normalize(format!("https://example.com/?{q}"), "example.com"));
        v.push(normalize(format!("https://example.com?{q}"), "example.com"));
        v.push(normalize(format!("example.com#x?{q}"), "example.com"));
    }
    for n in [1, 31, 32, 33] {
        v.push(normalize(format!("https://example.com/?a={}", "x".repeat(n)), "example.com"));
    }
    // The longest address: 2048 bytes, white space around it not counted.
    for n in [2047, 2048, 2049, 5000] {
        let pad = "a".repeat(n - "https://example.com/".len());
        v.push(normalize(format!("https://example.com/{pad}"), ""));
        v.push(normalize(format!("  https://example.com/{pad}\u{3000}"), ""));
        v.push(open("example.com", format!("https://example.com/{pad}")));
    }
    for n in [63, 252, 253, 254, 255] {
        let h = long_host(n);
        v.push(normalize(format!("https://{h}/x"), ""));
        v.push(normalize(format!("https://{h}./x"), ""));
        v.push(open(&h, ""));
        v.push(proposal(&format!("https://{h}/x"), &h));
    }
    for a in [
        "https://a@b@example.com/x", "https://@example.com/x", "https://a:b:c@example.com:81/x",
        "https://example.com@/x", "https://a/b@example.com/x", "https://a?b@example.com/x",
        "https://[::1]@example.com/x", "https://a@[::1]:1/x", "jo@example.com/x", "jo:pw@example.com/x",
        "https:example.com/x", "https:/example.com/x", "https:////example.com/x", "://example.com/x",
        "https://https://example.com/x", "a?://example.com/x", "a.b?u=https://example.com",
        "http s://example.com", "HTTP://EXAMPLE.COM/A?ACTION=B", "https://example.com/%2e%2e/%zz",
        "https://example.com/x;jsessionid=1?a=b", "https://example.com/a//b/../c", "https://[::1]:443/",
        "[::1]", "[::1]/x", "1::2:80/x", "https://1::2:80/x", "https://::1/x", "HTTPS\u{17f}://a.com/x",
    ] {
        for site in ["example.com", "[::1]", ""] {
            v.push(normalize(a, site));
        }
        v.push(open("example.com", a));
    }
    // The login's own site, and another, by the public suffix list.
    for (u, h) in [
        ("https://accounts.example.com/x", "example.com"), ("https://example.com/x", "www.example.com"),
        ("https://example.com/", "example.com"), ("https://www.example.com/", "example.com"),
        ("https://a.co.uk/x", "b.co.uk"), ("https://x.a.co.uk/x", "y.a.co.uk"), ("https://co.uk/x", "co.uk"),
        ("https://a.github.io/x", "b.github.io"), ("https://b.a.github.io/x", "a.github.io"),
        ("https://evil.com/x", "example.com"), ("https://192.168.1.10/x", "10.0.1.10"),
        ("http://192.168.1.10/", "192.168.1.10"), ("https://[::1]/x", "::1"), ("https://[0:0::1]/x", "[::1]"),
        ("https://[::ffff:1.2.3.4]/x", "[::ffff:102:304]"), ("http://localhost:1/x", "localhost"), ("", "example.com"),
        ("https://example.com/x", ""), ("https://example.com/x", "My bank"), ("nonsense", "example.com"),
        ("https://example.com/x?token=1&action=login#f", "Example.com."),
    ] {
        v.push(proposal(u, h));
    }
    // Not UTF-8, in each input.
    for bad in [&b"\xff"[..], b"https://example.com/\xc3", b"\xed\xa0\x80", b"\xc0\xaf", b"\xf4\x90\x80\x80"] {
        v.push(normalize(bad, "example.com"));
        v.push(normalize("https://example.com/x", bad));
        v.push(open(bad, "https://example.com/x"));
        v.push(open("example.com", bad));
        for i in 0..4 {
            let mut c = proposal("https://example.com/x", "example.com");
            c.args[i] = bad.to_vec();
            v.push(c);
        }
    }
    v.extend(random_cases(0x10_61, 260));
    v
}

fn ip4(r: &mut Rng) -> String {
    let n = if r.chance(1, 10) { r.range(1, 7) } else { 4 };
    let top = if r.chance(1, 6) { 400 } else { 256 };
    let parts: Vec<String> = (0..n)
        .map(|_| {
            let o = r.below(top);
            if r.chance(1, 25) { format!("0{o}") } else { o.to_string() }
        })
        .collect();
    parts.join(".")
}

/// Mostly well-formed IPv6 text: 0 to 9 groups, `::` in it or not, an IPv4
/// tail at times.
fn ip6(r: &mut Rng) -> String {
    let short = r.chance(2, 3);
    let n = if short { r.below(9) } else { r.range(7, 10) };
    let mut g: Vec<String> = (0..n)
        .map(|_| {
            let digits = if r.chance(1, 40) { 5 } else { r.range(1, 5) };
            (0..digits)
                .map(|_| *r.pick(b"0123456789abcdefABCDEF") as char)
                .collect()
        })
        .collect();
    if r.chance(1, 5) {
        let at = if r.chance(1, 6) { r.below(g.len() as u64 + 1) as usize } else { g.len() };
        g.insert(at, ip4(r));
    }
    if short {
        let at = r.below(g.len() as u64 + 1) as usize;
        format!("{}::{}", g[..at].join(":"), g[at..].join(":"))
    } else {
        g.join(":")
    }
}

fn case_mix(r: &mut Rng, s: &str) -> String {
    s.chars()
        .map(|c| if r.chance(1, 3) { c.to_ascii_uppercase() } else { c })
        .collect()
}

fn host(r: &mut Rng) -> String {
    let h = match r.below(12) {
        0..=2 => r.pick(HOSTS).to_string(),
        3 => ip4(r),
        4 => format!("[{}]", ip6(r)),
        5 => ip6(r),
        6 => {
            let n = r.range(240, 260) as usize;
            long_host(n)
        }
        _ => {
            let subs = ["", "www.", "accounts.", "login.eu.", "xn--bcher-kva."];
            let tlds = ["com", "co.uk", "de", "github.io", "com.br", "xn--p1ai", "internal"];
            format!("{}{}.{}", r.pick(&subs), r.pick(&["example", "my-bank", "a1"]), r.pick(&tlds))
        }
    };
    let h = if r.chance(1, 4) { case_mix(r, &h) } else { h };
    if r.chance(1, 12) { format!("{h}.") } else { h }
}

fn query(r: &mut Rng) -> String {
    let n = r.below(6);
    let parts: Vec<String> = (0..n)
        .map(|_| {
            let key = match r.below(5) {
                0 | 1 => *r.pick(PAGE_KEYS),
                2 => *r.pick(PAGE_WORDS),
                _ => *r.pick(OTHER_KEYS),
            };
            let key = if r.chance(1, 4) { case_mix(r, key) } else { key.to_string() };
            if r.chance(1, 3) {
                return key;
            }
            let len = *r.pick(&[0usize, 1, 5, 8, 31, 32, 33, 60]);
            let set: &[u8] = if r.chance(3, 4) { b"abcXYZ019_./-" } else { b"abc%=@+:?~*!" };
            let val: String = (0..len).map(|_| *r.pick(set) as char).collect();
            format!("{key}={val}")
        })
        .collect();
    parts.join("&")
}

fn address(r: &mut Rng, host: &str) -> String {
    let scheme = match r.below(16) {
        0..=6 => "https://",
        7..=9 => "http://",
        10 => "HttpS://",
        11 | 12 => "",
        _ => *r.pick(&["ftp://", "javascript:", "//", "https:/", "://", "HTTP://", "https://https://", "ws://"]),
    };
    let user = if r.chance(1, 6) { *r.pick(&["jo@", "jo:s3cret@", "@", "a@b@", ":@", "x%40y:1@", "[@"]) } else { "" };
    let port = if r.chance(1, 4) { *r.pick(PORTS) } else { "" };
    let path = match r.below(10) {
        0 | 1 => "".to_string(),
        2 => "/".to_string(),
        3 => format!("/{}", r.ascii(6)),
        _ => r
            .pick(&[
                "/login", "/users/sign_in", "/a/b/", "/%2Fx%20y", "//x", "/x;sid=1", "/a@b:1", "/index.php",
                "/SignIn", "/../..", "/a|b", "/{x}", "/a\"b", "/caf\u{e9}",
            ])
            .to_string(),
    };
    let mut s = format!("{scheme}{user}{host}{port}{path}");
    if r.chance(1, 60) {
        let to = r.range(2040, 2056) as usize;
        if !s.contains(['?', '#']) && path.starts_with('/') {
            while s.len() < to {
                s.push('p');
            }
        }
    }
    let frag = if r.chance(1, 5) { *r.pick(&["#", "#top", "#/login?a=b", "#a#b", "#?"]) } else { "" };
    let q = if r.chance(1, 2) { format!("?{}", query(r)) } else { String::new() };
    if r.chance(1, 10) {
        s.push_str(frag);
        s.push_str(&q);
    } else {
        s.push_str(&q);
        s.push_str(frag);
    }
    if r.chance(1, 8) {
        s = format!("{}{s}{}", r.pick(SPACES), r.pick(SPACES));
    }
    s
}

/// An input that is now and then damaged, or not an address at all.
fn hostile(r: &mut Rng, s: String) -> Vec<u8> {
    match r.below(40) {
        0 => {
            let n = r.below(40) as usize;
            r.bytes(n)
        }
        1 => {
            let n = r.below(40) as usize;
            r.text(n).into_bytes()
        }
        2..=6 => {
            let mut b = s.into_bytes();
            for _ in 0..r.range(1, 4) {
                r.damage(&mut b);
            }
            b
        }
        _ => s.into_bytes(),
    }
}

pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    let r = &mut r;
    (0..n)
        .map(|_| {
            let h = host(r);
            let url = address(r, &h);
            // The login's own host: this one, one near it, or another.
            let own = match r.below(4) {
                0 | 1 => h.clone(),
                2 => format!("www.{h}"),
                _ => host(r),
            };
            let own = if r.chance(1, 10) { format!("{}{own}.", r.pick(SPACES)) } else { own };
            match r.below(4) {
                0 | 1 => {
                    let (url, own) = (hostile(r, url), hostile(r, own));
                    normalize(url, own)
                }
                2 => {
                    let url = if r.chance(1, 4) { Vec::new() } else { hostile(r, url) };
                    open(hostile(r, own), url)
                }
                _ => {
                    // The sites are looked up in what is passed; not UTF-8
                    // has none to look up.
                    let (url, own) = (hostile(r, url), hostile(r, own));
                    match (std::str::from_utf8(&url), std::str::from_utf8(&own)) {
                        (Ok(u), Ok(o)) => proposal(u, o),
                        _ => Case { op: "of_proposal", args: vec![url, own, vec![], vec![]] },
                    }
                }
            }
        })
        .collect()
}
