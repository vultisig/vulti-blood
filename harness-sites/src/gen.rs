//! Texts a person might type, a file hold or a page hand over, weighted to
//! what tells address readers apart.

use vb_kit::Rng;

const DOMAINS: &[&str] = &[
    "bank.com", "bank.co.uk", "gov.uk", "co.uk", "com", "github.io", "alice.github.io",
    "google.com", "xn--bcher-kva.example", "bücher.example", "faß.de", "b\u{430}nk.com",
    "ＢＡＮＫ.com", "bank。com", "ba\u{ad}nk.com", "\u{212a}iosk.com", "ΣΑΣ.gr", "İbank.com",
    "localhost", "intranet", "nas.local", "163.com", "163", "a_b.com", "b%61nk.com",
    "com.bank.app", "tax return", "xn--55qx5d.cn", "evil.gob.mx", "city.kawasaki.jp",
    "s3.amazonaws.com", "blob.core.windows.net", "bank.com.evil.net", "-a-.com",
];
const SHARED: &[&str] = &[
    "amazonaws.com", "atlassian.net", "auth0.com", "glitch.me", "okta.com", "sharepoint.com",
    "squarespace.com", "tumblr.com", "weebly.com", "windows.net", "wordpress.com", "zendesk.com",
];
const IPS: &[&str] = &[
    "10.0.0.1", "10.0.0.01", "127.1", "0x7f.1", "2130706433", "1.2.3.4.5", "256.1.1.1", "[::1]",
    "::1", "[2001:db8::10]", "2001:DB8::10", "fe80::1%eth0", "[fe80::1%25eth0]", "[::ffff:1.2.3.4]",
    "::ffff:102:304", "[1.2.3.4]", "[::1", "::1]", "nas.01", "a.0xfffffffff", "１.2.3.4", "0", "1::2::3",
];
const SCHEMES: &[&str] = &[
    "https://", "http://", "HTTPS://", "ftp://", "android://", "://", "//", "https:/", "https:",
    "mailto:", "https://http://", "chrome-extension://",
];
const USERS: &[&str] = &[
    "me@", "me:pw@", "jo@evil.com@", "evil.com\\@", "x:80@", "@", "evil.com%2f@", "é@", ":@",
];
const PORTS: &[&str] = &[
    ":443", ":8443", ":", ":abc", ":80a", ":99999", ":80:90", "::", ":-1", ":\u{0661}", ":\u{BD}", " :80",
    ": 80", ":443.",
];
const PATHS: &[&str] = &[
    "/", "/login?x=1#y", "?next=https://evil.com/", "/r?u=http://evil.com", "#https://evil.com",
    "\\", "\\login", "/\u{301}x", "?", "#", " /x", "/a@b.com", "/a:80", "\t", "\n/x",
];
const SPACES: &[&str] = &[
    " ", "\t", "\n", "\r\n", "\u{A0}", "\u{200B}", "\u{FEFF}", "\u{85}", "\u{1C}", "\u{3000}",
    "\u{200D}", "\0", "\u{180E}",
];
const ODD: &[char] = &[
    '.', '.', '.', ':', ':', '/', '@', '?', '#', '[', ']', '\\', '%', '-', '_', ' ', 'w', 'W', 'a', 'Z',
    '0', '1', '9', 'x', 'é', 'ß', 'Σ', 'ς', 'İ', 'ı', '\u{212A}', '\u{301}', '\u{200B}', '\u{200D}', '\u{FEFF}',
    '\u{AD}', '\u{85}', '\u{A0}', '\u{1F}', '\0', '。', 'Ａ', '１', '\u{661}', 'Ж', 'д', '中', 'א', '\u{10400}', '😀',
];

/// A label of ordinary letters, digits and hyphens.
fn label(r: &mut Rng) -> String {
    let n = r.range(1, 9);
    (0..n)
        .map(|_| *r.pick(b"abcdefghijklmnopqrstuvwxyz0123456789-ABCWZ") as char)
        .collect()
}

/// A host: most of them well formed.
pub fn host(r: &mut Rng) -> String {
    let mut h = match r.below(20) {
        0..=6 => r.pick(DOMAINS).to_string(),
        7..=9 => r.pick(SHARED).to_string(),
        10..=12 => return r.pick(IPS).to_string(),
        13 => format!("{}.{}.{}.{}", r.below(300), r.below(300), r.below(300), r.below(300)),
        14 => {
            let n = r.range(1, 6);
            (0..n).map(|_| r.pick(&["0", "01", "0x1f", "256", "65536", "08", "0x", "127", "1a", ""]).to_string())
                .collect::<Vec<_>>().join(".")
        }
        15 => (0..r.range(2, 9)).map(|_| format!("{:x}", r.below(65536))).collect::<Vec<_>>().join(":"),
        _ => format!("{}.{}", label(r), r.pick(&["com", "net", "de", "co.uk", "com.au", "io", "example", "xn--p1ai"])),
    };
    for _ in 0..r.below(3) {
        h = format!("{}.{h}", label(r));
    }
    if r.chance(1, 4) {
        h = format!("{}{h}", r.pick(&["www.", "WWW.", "Www.", "www..", "www", "www.www."]));
    }
    h
}

/// An address round a host.
pub fn address(r: &mut Rng) -> String {
    if r.chance(1, 12) {
        let n = r.range(0, 14);
        return (0..n).map(|_| *r.pick(ODD)).collect();
    }
    let mut s = String::new();
    let some = |r: &mut Rng, of: &[&str], num, den| {
        if r.chance(num, den) { r.pick(of).to_string() } else { String::new() }
    };
    s += &some(r, SPACES, 1, 10);
    s += &(if r.chance(1, 3) { "https://".to_string() } else { some(r, SCHEMES, 1, 4) });
    s += &some(r, SPACES, 1, 40);
    s += &some(r, USERS, 1, 10);
    s += &host(r);
    s += r.pick(&["", "", "", "", "", "", ".", "..", "..."]);
    s += &some(r, PORTS, 1, 5);
    s += &some(r, PATHS, 1, 3);
    s += &some(r, SPACES, 1, 10);
    if r.chance(1, 15) && !s.is_empty() {
        // One odd character somewhere in it.
        let mut c: Vec<char> = s.chars().collect();
        c.insert(r.below(c.len() as u64 + 1) as usize, *r.pick(ODD));
        s = c.into_iter().collect();
    }
    s
}

/// Text with addresses in it, as shared.
pub fn shared(r: &mut Rng) -> String {
    let n = r.range(1, 4);
    (0..n)
        .map(|_| if r.chance(1, 2) { address(r) } else { r.pick(&["Sign in", "Shop", "x", ""]).to_string() })
        .collect::<Vec<_>>()
        .join(r.pick(&[" ", "\n", "\t", "\u{A0}", "", " - ", "\u{B}"]))
}
