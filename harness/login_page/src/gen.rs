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

/// The addresses of login_page.rs's own tests of what HARDENING.md lists.
const HARDENED: &[&str] = &[
    "http://127.1/x",
    "http://127.0.0.1/x",
    "http://2130706433/x",
    "http://0x7F.1/x",
    "http://0177.0.0.01/x",
    "http://10.0.258/x",
    "http://10.0.1.2/x",
    "http://1.2.3.4./x",
    "http://1.2.3.4/x",
    "http://256.1.1.1/x",
    "http://1.2.3.4.5/x",
    "http://1.2.3.256/x",
    "http://4294967296/x",
    "http://99999999999999999999/x",
    "http://08.1/x",
    "http://a.com.1/x",
    "http://a.0x1/x",
    "https://[::1]/",
    "https://10.1/",
    "http://1.2.3.com/x",
    "http://0x7f.a/x",
    "http://1.2.0xg/x",
    "https://1::2:80/x",
    "https://[1::2]:80/x",
    "https://2001:DB8::1:8443/x",
    "https://[2001:db8::1]:8443/x",
    "https://1::2/x",
    "https://[1::2]/x",
    "https://::1/x",
    "https://[::1]/x",
    "https://[1.2.3.4]/x",
    "https://1.2.3.4/x",
    "https://[1.2.3.4]:8443/x",
    "https://1.2.3.4:8443/x",
    "https://[/x",
    "https://[]/x",
    "https://[a.com]/x",
    "https://1::2::3/x",
    "https://user:pass@a.example/x",
    "https://a.example/x",
    "https://user:p%40ss@a.example/x",
    "https://user:p@ss@a.example/x",
    "https://user%3Apass@a.example:81/x",
    "https://a.example:81/x",
    "https://good.example@evil.example/x",
    "https://evil.example/x",
    "https://good.example:443@evil.example/x",
    "https://@a.example/x",
    "https://jo:pw@[::1]/x",
    "https://good.example%40evil.example/x",
    "https://good.example\\@evil.example/x",
    "https://good.example/\\@evil.example/x",
    "https:\\\\evil.example/x",
    "https://good.example\u{ff20}evil.example/x",
    "https://good.example\u{2044}@evil.example/x",
    "https://good.example%2Fx@/x",
    "https://jo:pw@/x",
    "https://a.com/",
    "https://accounts.google.com/v3/signin/identifier",
    "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
    "https://login.microsoftonline.com/72f988bf-86f1-41af-91ab-2d7cd011db47/oauth2/v2.0/authorize",
    "https://contoso.b2clogin.com/contoso.onmicrosoft.com/b2c_1a_signup_signin/oauth2/v2.0/authorize",
    "https://www.amazon.com/ap/signin",
    "https://signin.aws.amazon.com/console",
    "https://d-9067a1b2c3.awsapps.com/start/",
    "https://acme.okta.com/app/acme_portal_1/exk1fcia6d6EMsf331d8/sso/saml",
    "https://appleid.apple.com/sign-in",
    "https://github.com/login",
    "https://www.facebook.com/login/device-based/regular/login/",
    "https://id.atlassian.com/login",
    "https://sso.example.org/realms/main/protocol/openid-connect/auth",
    "https://sso.example.org/adfs/ls/",
    "https://sso.example.org/cas/login",
    "https://sso.example.org/idp/profile/SAML2/Redirect/SSO",
    "https://forum.example.org/index.php?action=login2",
    "https://forum.example.org/ucp.php?mode=login",
    "https://forum.example.org/member.php?do=login",
    "https://site.example.org/index.php?option=com_users&view=login",
    "https://shop.example.org/index.php?controller=authentication",
    "https://shop.example.org/index.php?route=account/login",
    "https://crm.example.org/index.php?module=Users&action=Login",
    "https://app.example.org/index.php?p=user/login&type=b2b",
    "https://app.example.org/?page=UserLogin&step=1&tab=2fa",
    "https://app.example.org/?page=1024&section=personalbanking",
    "https://app.example.org/?view=forgotpassword&a=sign-in",
    "https://app.example.org/?login",
    "https://medium.com/@someone/a-post-from-2024-12-24",
];

/// Paths and queries with a token, or with what looks like one.
const TOKENS: &[&str] = &[
    "/x;jsessionid=1A2B?a=b",
    "/x?a=b",
    "/a;v=1/b;jsessionid=1A2B.node1/",
    "/a/b/",
    "/x%3Bjsessionid=1A2B",
    "/x",
    "/x%3bjsessionid=1A2B/y",
    "/x/y",
    "/;jsessionid=1A2B",
    "/",
    "/app/(S(4kq2j5vqszqytt45ivxsrn45))/login.aspx",
    "/app/login.aspx",
    "/(X(1)S(4kq2j5vqszqytt45ivxsrn45)F(ab12))/login.aspx",
    "/login.aspx",
    "/reset/9f8e7d6c5b4a39281706f5e4d3c2b1a0",
    "/reset/",
    "/reset/9f8e7d6c5b4a39281706f5e4d3c2b1a0/new?a=b",
    "/reset/?a=b",
    "/magic/eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0In0.dozjgNryP4J3jVmNHl0w5N",
    "/magic/",
    "/l/Zm9v-YmFyMTIz_NDU2Nzg5-MGFiY2Rl",
    "/l/",
    "/l/1234567890123456789012",
    "/l/a1b2c3d4%2Bg5h6i7j8%2Fk9l0m1",
    "/i?flow=9f8e7d6c5b4a39281706f5e4d3c2b1a0",
    "/i",
    "/i?p=X7K2M9QA&action=login",
    "/i?action=login",
    "/i?a=dGhpcyBpcyBh&m=123456",
    "/i?flow=550e8400-e29b-41d4-a716-446655440000",
    "/i?step=XK4F-9QRT-M2PL",
    "/i?type=qwjzkxvbnmrt&view=",
    "/%", "/%%", "/%3", "/%3b", "/%3B%3b;", ";a", "/;/;/", "/(S(a))", "/(S())", "/(S(a)", "/((a))", "/(1(a))",
    "/(S(a));x/y", "/(S(a))b/y", "/a1b2c3d4e5f6g7h8i9j0k", "/a1b2c3d4e5f6g7h8i9j0k1", "/a1b2c3d4e5f6g7h8i9j0k1/",
    "/72f988bf-86f1-41af-91ab-2d7cd011db47/x", "/72f988bf-86f1-41af-91ab-2d7cd011db4g/x",
    "/72f988bf-86f1-41af-91ab-2d7cd011db477/x", "/72F988BF086F1041AF091AB02D7CD011DB47/x",
    "/a%20b%20c%20d%20e%20f%20g%20h1", "/%a1%b2%c3%d4%e5%f6%a7%b8", "/aaaaaaaaaaaaaaaaaaaaa%4", "/1a2b3c4d5e6f7a8b9c0d%%1",
    // Exactly half of 22, a letter less, and a mixed run with an odd case
    // around it.
    "/abcdefghij-a1b2c3d4e5f", "/abcdefghijk-a1b2c3d4e5", "/AbCd-EfGh-IjKl-MnOp-q1r", "/AbCd-EfGh-IjKl-MnOp-qr1",
    "/(S()", "/(S(", "/(S)",
    "/how-to-sign-in-with-a-passkey-in-2024", "/AbCdEfGhIjKlMnOpQrStUv", "/ABCDEFGHIJKLMNOPQRSTUVWX",
];

/// Values of a page key at the edges of `page_name`.
const PAGE_NAMES: &[&str] = &[
    "login", "abcdefghij", "abcdefghijk", "loginabcdefghijklmno", "loginabcdefghijklmnop", "LOGINABCDEFG", "a_b.c/d",
    "a_b.c/d-e", "a__b--c..d", "_", "____", "1234", "12345", "a1234", "a12345", "b2b", "1a2b", "1a2bc", "2fa_2fa",
    "ABCDe", "ABCDEf", "ABCDEF", "x9", "a%20b", "personalbanking", "forgotpassword", "AnmeldungKunde",
];

/// `n` bytes of labels of 63 characters at most.
fn long_host(n: usize) -> String {
    (0..n).map(|i| if i % 64 == 63 { '.' } else { 'a' }).collect()
}

/// Hosts read otherwise since c9d8299b, in the three ways the Rust changed:
/// a last number past 32 bits (or 64) is a number; a port after an IPv6
/// address with a dot after it (`change_password_url`); and dots at the end
/// of a login's own site (`site_of_login`).
const CHANGED_HOSTS: &[&str] = &[
    "a.0xfffffffff", "a.0x100000000", "a.0xffffffff", "a.0xffffffffffffffff", "a.0x10000000000000000",
    "a.0xfffffffffffffffffffffffff", "a.040000000000", "a.037777777777", "a.07777777777777777777777777",
    "a.08777777777777777777777777", "a.4294967295", "a.4294967296", "a.99999999999999999999999", "0xfffffffff",
    "0x100000000", "040000000000", "4294967296", "18446744073709551616", "1.0xffffff", "1.0x1000000",
    "1.2.0x10000", "1.2.3.0x100", "1.0x10000000000000001", "0x100000001.1", "1.2.3.4.0xfffffffff", "1.2.3.4.0", "0.0.0.0.0",
    "a.0xfffffffffg", "a.0xfffffffff.com", "a.0x", "1.0x", "a.0x0000000000000000000000001", "a.1fffffffff",
    "xn--a.0xfffffffff", "1::2:80.", "1::2:80..", "::1.", "[1::2]:80.", "1::2.:80", "1::2:80.:81", "a.com:8443.",
    "a.com.:8443.", "a.com:8443", "a.com:08443", "a.com:", "a.com:.", "a.com..", "a.com...", "a.com. .",
    "a.com.. ", " a.com.", "1.2.3.4..", "127.1..", "[::1]..", "..", ". .", "localhost..", "256.1.1.1..",
];

/// An IPv4 number's text, mostly around 2^8, 2^32 and 2^64, in any of the
/// three ways to write one.
fn number(r: &mut Rng) -> String {
    let big: u128 = 1 << *r.pick(&[8, 16, 24, 32, 32, 33, 36, 64, 64, 65, 100]);
    let n = if r.chance(1, 4) { r.below(256) as u128 } else { big - 2 + r.below(4) as u128 };
    let zeros = "0".repeat(*r.pick(&[0, 0, 0, 1, 20]));
    match r.below(5) {
        0 => format!("{n}"),
        1 => format!("0{zeros}{n:o}"),
        2 => format!("0x{zeros}{n:X}"),
        // Not a number after all.
        3 => format!("{}{n}{}", r.pick(&["0x", "0", ""]), r.pick(&["g", "-", "8", "x"])),
        _ => format!("0x{zeros}{n:x}"),
    }
}

fn changed_host(r: &mut Rng) -> String {
    let h = match r.below(6) {
        0 => r.pick(CHANGED_HOSTS).to_string(),
        1 => format!("{}:{}", ip6(r), r.pick(&["80", "8443", "443", "0", "ffff"])),
        2 => host(r),
        3 => format!("{}.{}", r.pick(&["a", "a.com", "xn--p1ai", "-"]), number(r)),
        _ => {
            let n = r.range(1, 6);
            (0..n).map(|_| if r.chance(1, 2) { number(r) } else { r.below(256).to_string() }).collect::<Vec<_>>().join(".")
        }
    };
    let port = if r.chance(1, 5) { *r.pick(PORTS) } else { "" };
    format!("{h}{port}{}", r.pick(&["", "", "", ".", "..", ". ", ". ."]))
}

/// A case with such a host in one of its inputs, undamaged.
pub fn changed_case(r: &mut Rng) -> Case {
    let h = changed_host(r);
    match r.below(4) {
        0 => normalize(format!("{}{h}{}", r.pick(&["https://", "http://", ""]), r.pick(&["", "/", "/x"])), &h),
        1 => open(&h, ""),
        2 => open(&h, format!("http://{}/x", changed_host(r))),
        // The login page on the login's own site as often as not.
        _ => {
            let page = if r.chance(2, 3) { h.trim_end_matches(['.', ' ']).to_string() } else { changed_host(r) };
            proposal(&format!("https://{page}/x"), &h)
        }
    }
}

/// Every edge, then 260 random cases, then what changed since c9d8299b.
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
    // What HARDENING.md lists.
    for a in HARDENED {
        v.push(normalize(a, "a.com"));
        v.push(open("a.com", a));
    }
    for t in TOKENS {
        let url = format!("https://example.com{t}");
        v.push(normalize(&url, "example.com"));
        v.push(open("example.com", &url));
        v.push(proposal(&url, "example.com"));
    }
    for n in PAGE_NAMES {
        v.push(normalize(format!("https://example.com/i?page={n}&login"), ""));
        v.push(open("a.com", format!("https://example.com/i?page={n}&login")));
    }
    for (u, h) in [
        ("https://Login.Bank.CO.UK./in", "bank.co.uk"),
        ("https://bank.com/in", "WWW.Bank.com."),
        ("https://XN--MNCHEN-3YA.de/in", "xn--mnchen-3ya.de"),
        ("https://10.0.0.1/in", "10.0.0.1"),
        ("https://[0:0::1]/in", "::1"),
        ("https://evil.co.uk/in", "bank.co.uk"),
        ("https://evil.github.io/in", "bank.github.io"),
        ("https://bank.com.evil.com/in", "bank.com"),
        ("https://bank.com@evil.com/in", "bank.com"),
        ("https://xn--bnk-7cd.com/in", "bank.com"),
        ("https://b\u{430}nk.com/in", "bank.com"),
        ("https://bank.com/in", "b\u{430}nk.com"),
        ("https://mnchen-3ya.de/in", "xn--mnchen-3ya.de"),
        ("https://192.168.1.10/in", "10.0.1.10"),
        ("https://1.10/in", "10.0.1.10"),
        ("https://10.0.0.01/in", "5.5.0.01"),
        ("https://10.0.0.1/in", "0.1"),
        ("https://[::ffff:10.0.0.1]/in", "10.0.0.1"),
        ("https://bank.com/in", ""),
    ] {
        v.push(proposal(u, h));
    }
    for (u, s) in [("https://[::1]/", "::1"), ("https://10.1/", "10.0.0.1"), ("https://10.0.0.1/", "10.1")] {
        v.push(normalize(u, s));
    }
    for h in ["::1", "fe80::1:80", "[::1]:8443", "[", "a..com", "a.com:b", ".com:0", "256.1.1.1", "127.1"] {
        v.push(open(h, ""));
        v.push(open(h, "mailto:jo@example.com"));
    }
    // A control character, or a space that is not one, inside an address.
    for c in (0..=0x20u8).chain([0x7f]).map(char::from).chain(['\u{85}', '\u{a0}', '\u{202e}', '\u{ff20}']) {
        v.push(normalize(format!("ht{c}tps://evil.example/x"), ""));
        v.push(normalize(format!("https://jo:p{c}w@evil.example/x"), ""));
        v.push(open("a.com", format!("https://good.example{c}.evil.example/x")));
    }
    // Around the longest address, with and without its scheme.
    for n in 2036..=2060 {
        let bare = format!("example.com/{}", "a".repeat(n - 12));
        v.push(normalize(&bare, ""));
        v.push(open("a.com", &bare));
        v.push(open("a.com", format!("https://{bare}")));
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
    v.extend(mixed_cases(0x10_61, 260));
    for h in CHANGED_HOSTS {
        v.push(normalize(format!("https://{h}/x"), "example.com"));
        v.push(normalize(format!("https://{h}/"), h));
        v.push(open(h, ""));
        v.push(proposal(&format!("https://{}/x", h.trim_end_matches(['.', ' '])), h));
    }
    let mut r = Rng::new(0x3f6b);
    v.extend((0..200).map(|_| changed_case(&mut r)));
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

/// What a random token looks like, 8 to 44 characters.
fn token(r: &mut Rng) -> String {
    let set: &[u8] = b"0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_";
    let set = &set[..*r.pick(&[10usize, 16, 36, 62, 64])];
    let n = r.range(8, 45) as usize;
    (0..n).map(|_| *r.pick(set) as char).collect()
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
            if r.chance(1, 4) {
                return format!("{key}={}", r.pick(PAGE_NAMES));
            }
            if r.chance(1, 4) {
                return format!("{key}={}", token(r));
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
    let path = match r.below(14) {
        10 | 11 => format!("{}/login", r.pick(TOKENS).split('?').next().unwrap()),
        12 => format!("/l/{}{}", token(r), r.pick(&["", "/x", ";a=1", "%3Bx/y"])),
        13 => format!("/{}%{}/{}", token(r), r.ascii(3), token(r)),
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

/// `n` cases: seven of any kind, then one with a host read otherwise since
/// c9d8299b, and so on.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed ^ 0xC4A9_6ED0);
    let mut v = mixed_cases(seed, n);
    for c in v.iter_mut().skip(7).step_by(8) {
        *c = changed_case(&mut r);
    }
    v
}

fn mixed_cases(seed: u64, n: usize) -> Vec<Case> {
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
