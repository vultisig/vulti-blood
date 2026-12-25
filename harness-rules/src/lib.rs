//! The apps' small rules (wave 2b), before and after they became the core's:
//! cases, one a line, that the Kotlin and the Swift runners answer. A text is
//! hex; a list is joined by ",", and "-" when empty. Every generator is
//! weighted to the edges of its rule.

use vb_kit::Rng;

pub fn hx(s: &str) -> String {
    s.bytes().map(|b| format!("{b:02x}")).collect()
}
fn list(items: Vec<String>) -> String {
    if items.is_empty() {
        "-".into()
    } else {
        items.join(",")
    }
}
fn some(r: &mut Rng, most: u64, mut one: impl FnMut(&mut Rng) -> String) -> String {
    let n = r.below(most + 1);
    list((0..n).map(|_| one(r)).collect())
}

/// Spaces and letters at whose edges the apps' own rules differed or might.
const ODD: &[&str] = &[
    " ", "\t", "\n", "\r\n", "\u{a0}", "\u{85}", "\u{200b}", "\u{3000}", "\u{feff}", "\u{1f}", "\0", "é", "e\u{301}", "ß", "İ",
    "ﬁ", "𝐀", "𝟜", "٤", "²", "Ⅷ", "一", "Ａ", "👩‍👩‍👧", "🇳🇿", "x\u{301}\u{302}\u{303}",
];
fn odd(r: &mut Rng) -> &'static str {
    r.pick(ODD)
}
/// `s`, now and then with something odd in it or at an end.
fn dirty(r: &mut Rng, s: &str) -> String {
    match r.below(10) {
        0 => format!("{}{s}", odd(r)),
        1 => format!("{s}{}", odd(r)),
        2 => {
            let at = r.below(s.chars().count() as u64 + 1) as usize;
            let mut c: Vec<String> = s.chars().map(String::from).collect();
            c.insert(at, odd(r).into());
            c.concat()
        }
        3 => format!("{}{}", odd(r), odd(r)),
        _ => s.into(),
    }
}

pub mod limit {
    use super::*;
    fn n(r: &mut Rng) -> f64 {
        match r.below(12) {
            0 => 0.0,
            1 => 1.0,
            2 => 1.0 - 1e-16,
            3 => 5.0,
            4 => 30.0,
            5 => -3.5,
            6 if r.chance(1, 20) => f64::NAN,
            7 if r.chance(1, 20) => 1e300,
            _ => r.f32_unit() as f64 * 31.0,
        }
    }
    pub fn case(r: &mut Rng) -> String {
        let b = |x: f64| format!("{:x}", x.to_bits());
        let mut now = r.below(1_000_000) as f64 + r.f32_unit() as f64;
        let stored = if r.chance(1, 5) {
            "-".into()
        } else {
            let near = |r: &mut Rng| now + (r.f32_unit() as f64 - 0.9) * 2000.0;
            let mut s = vec![b(n(r)), b(n(r)), b(near(r))];
            if r.chance(1, 2) {
                s.push(b(near(r)));
            }
            s.join(":")
        };
        let ops = (0..=r.below(12)).map(|_| {
            now += *r.pick(&[0.0, 0.0, 1.0, 59.5, 119.999, 120.0, 599.9999, 600.0, 3000.0, -500.0, -1e6]);
            format!("{}:{}", b(now), r.pick(&["c", "c", "m", "m", "f", "l"]))
        });
        format!("T\t{stored}\t{}", list(ops.collect()))
    }
}

pub mod join {
    use super::*;
    fn name(r: &mut Rng) -> String {
        let s = r.pick(&["Mac", "Pixel 9", "Other device", "", " ", "Jo's iPhone", "New device"]);
        let s = dirty(r, s);
        if r.chance(1, 6) {
            let n = r.range(60, 68) as usize;
            let mut c: Vec<String> = vec!["a".into(); n];
            c[r.below(n as u64) as usize] = odd(r).into();
            c[n - 5] = odd(r).into();
            return c.concat();
        }
        s
    }
    pub fn steps(r: &mut Rng) -> String {
        let ids = |r: &mut Rng, most| -> Vec<u64> { (1..=3).filter(|_| r.chance(most, 4)).collect() };
        let named = |r: &mut Rng, ids: Vec<u64>| {
            list(ids.iter().map(|i| format!("{i}:{}", hx(r.pick(&["Mac", "Pixel", "Other device", "é", ""])))).collect())
        };
        let (a, b) = (ids(r, 2), ids(r, 1));
        let (joined, known) = (named(r, a), named(r, b));
        let newcomer = if r.chance(1, 2) { "-".into() } else { r.range(1, 5).to_string() };
        let members = if r.chance(1, 2) { vec![] } else { ids(r, 3) };
        let members = list(members.iter().map(u64::to_string).collect());
        let received = if r.chance(1, 2) { "-".into() } else { format!("{}:{}", r.below(6), r.below(6)) };
        format!("J\t{joined}\t{known}\t{newcomer}\t{}\t{members}\t{}\t{received}", r.below(2), r.range(1, 5))
    }
    pub fn wire(r: &mut Rng) -> String {
        let mut keys = vec!["1", "2", "3", "0", "4", "01", "+1", " 1", "", "١", "１", "x", "257", "-1"];
        let n = r.below(5) as usize;
        let mut out = vec![];
        for i in 0..n {
            let k = if r.chance(3, 4) { (i % 3).min(keys.len() - 1) } else { r.below(keys.len() as u64) as usize };
            let k = keys.remove(k);
            out.push(format!("{}:{}:{}", hx(k), if r.chance(1, 12) { "n" } else { "s" }, hx(&name(r))));
        }
        format!("N\t{}", list(out))
    }
}

pub mod roster {
    use super::*;
    fn pin(r: &mut Rng) -> String {
        let len = if r.chance(5, 6) { 2017 } else { *r.pick(&[0, 1, 64, 65, 66, 2016, 2018]) };
        let first = if r.chance(9, 10) { 4 } else { *r.pick(&[0, 2, 5]) };
        format!("{}.{}.{len}.{first}", r.below(3), r.below(3))
    }
    pub fn case(r: &mut Rng) -> String {
        let ids: Vec<u64> = (1..=3).filter(|_| r.chance(4, 5)).collect();
        let pins: Vec<String> = ids.iter().map(|_| pin(r)).collect();
        let at = |(i, p): (&u64, &String)| format!("{i}:{p}");
        let roster = list(ids.iter().zip(&pins).map(at).collect());
        let p = if !pins.is_empty() && r.chance(1, 3) { r.pick(&pins).clone() } else { pin(r) };
        format!("R\t{roster}\t{}\t{p}", r.range(1, 5))
    }
}

pub mod item {
    use super::*;
    const KEYS: &[&str] = &["number", "cardholder", "expiry", "cvv", "photos", "type", "ssid", "password", "future", "", "é", "public_key"];
    fn fields(r: &mut Rng) -> String {
        let mut keys = KEYS.to_vec();
        some(r, 5, |r| {
            let k = keys.remove(r.below(keys.len() as u64) as usize);
            let v = r.pick(&["", "", " ", "4111 1111 1111 1111", "API key", "Password", "Home"]);
            format!("{}:{}", hx(k), hx(&dirty(r, v)))
        })
    }
    pub fn case(r: &mut Rng) -> String {
        let kind = *r.pick(&["card", "identity", "wifi", "note", "note", "ssh", "secret", "later", ""]);
        let title = |r: &mut Rng| {
            let t = *r.pick(&["", "", " ", "Visa", "Card", "Item", "Work card"]);
            hx(&dirty(r, t))
        };
        let folder = *r.pick(&["", "Taxes", "/a/ b /", "..", "a/../b", "a//b", " "]);
        let folder = hx(&dirty(r, folder));
        let number: String = (0..r.below(22)).map(|_| if r.chance(1, 12) { odd(r).into() } else { r.below(10).to_string() }).collect();
        let (t, t2) = (title(r), title(r));
        let notes = r.pick(&["", " ", "\n", "x"]);
        format!("I\t{}\t{t}\t{folder}\t{}\t{}\t{}\t{}\t{t2}", hx(kind), hx(notes), hx(&number), fields(r), fields(r))
    }
}

pub mod card {
    use super::*;
    fn number(r: &mut Rng) -> String {
        let n = r.range(11, 21) as usize;
        let mut d: Vec<u32> = (0..n).map(|_| r.below(10) as u32).collect();
        if r.chance(4, 5) {
            let sum: u32 = d.iter().rev().enumerate().map(|(i, v)| if i % 2 == 1 { v * 2 / 10 + v * 2 % 10 } else { *v }).sum();
            d[n - 1] = (d[n - 1] + 10 - sum % 10) % 10;
        }
        let gap = *r.pick(&[" ", " ", "", "-", " - ", "    ", ".", "\u{a0}"]);
        let every = r.range(3, 7) as usize;
        let digit = |(i, v): (usize, &u32)| format!("{}{v}", if i > 0 && i % every == 0 { gap } else { "" });
        d.iter().enumerate().map(digit).collect()
    }
    fn date(r: &mut Rng) -> String {
        let y = if r.chance(1, 3) { r.range(1990, 2110) } else { r.below(100) };
        let sep = r.pick(&["/", "/", "-", " / ", "/ ", "."]);
        format!("{:02}{sep}{y:02}", r.below(14))
    }
    fn line(r: &mut Rng) -> String {
        let name = ["JANE", "Q", "SMITH", "O'BRIEN", "J.", "ANNE-MARIE", "ZOË", "ZOE\u{308}", "Jane", "BANK", "VISA", "ÉLODIE", "李", "ⅧⅧ", "ⒶⒷ", "ǅO", "ʰA", "-", "."];
        let s = match r.below(8) {
            0 | 1 => number(r),
            2 => date(r),
            3 => format!("{}{}{}", r.pick(&["VALID THRU ", "EXP ", "VALID FROM ", "valid thru", "expiry", "UNTIL"]), date(r), r.pick(&["", " ", "1"])),
            4 | 5 => (0..r.range(1, 6)).map(|_| *r.pick(&name)).collect::<Vec<_>>().join(r.pick(&[" ", " ", "  ", "\u{a0}"])),
            6 => format!("{} {}", number(r), date(r)),
            _ => r.pick(&["MY BANK", "VALID", "THRU", "VISA", "CVV 123", "", "MONTH/YEAR"]).to_string(),
        };
        if r.chance(1, 3) { dirty(r, &s) } else { s }
    }
    pub fn case(r: &mut Rng) -> String {
        format!("S\t{}", some(r, 7, |r| hx(&line(r))))
    }
}

pub mod codes {
    use super::*;
    const ISSUERS: &[&str] = &["GitHub", "github", "github.com", "Login.GitHub.com", "Acme Bank", "", "https://bank.co.uk/x", "Émile", "E\u{301}mile", "a:b", "x.", ".", "İbank", "北京", "a/b", "me@x.com"];
    const USERS: &[&str] = &["jo", "Jo", "jo@x.com", "", "ß", "é", "e\u{301}"];
    const SECRETS: &[&str] = &["JBSWY3DPEHPK3PXP", "jbswy3dpehpk3pxp", "GEZDGNBVGY3TQOJQ", "MZXW6YTBOI"];
    fn quoted(s: &str) -> String {
        s.bytes().map(|b| format!("%{b:02X}")).collect()
    }
    fn scan(r: &mut Rng) -> String {
        let link = format!("otpauth://totp/{}?secret={}&issuer={}", quoted(r.pick(USERS)), r.pick(SECRETS), quoted(r.pick(ISSUERS)));
        let s = match r.below(12) {
            0 => "OTPAUTH-MIGRATION://offline?data=AAAA".into(),
            1 => "otpauth-migration://offline?data=CjEKCkhello%2BGh4SFEV4YW1wbGU6YWxpY2VAZ29vZ2xlLmNvbRoHRXhhbXBsZSABKAEwAhABGAEgACjr4JKK%2B%2F%2F%2F%2F%2F8B".into(),
            2 => link.replace("otpauth", "OTPauth"),
            3 => r.pick(&["hello", "", "otpauth://", "otpauth://totp/x", "https://x.com"]).to_string(),
            _ => link,
        };
        if r.chance(1, 4) { dirty(r, &s) } else { s }
    }
    pub fn case(r: &mut Rng) -> String {
        let scans = some(r, 5, |r| hx(&scan(r)));
        let mut id = 0;
        let entries = some(r, 5, |r| {
            id += 1;
            let host = r.pick(&["github.com", "acmebank.com", "bank.co.uk", "x.com", "aws.amazon.com", ""]);
            let (i, a, s) = if r.chance(1, 4) { (*r.pick(ISSUERS), *r.pick(USERS), *r.pick(SECRETS)) } else { ("", "", "") };
            format!("e{id}:{}:{}:{}:{}:{}:{}", hx(host), hx(r.pick(USERS)), hx(i), hx(a), hx(s), u8::from(r.chance(1, 8)))
        });
        let mut at = 0;
        let choice = some(r, 5, |r| {
            at += 1;
            format!("{}:{}", at - 1, r.pick(&["", "e1", "e2", "e3", "gone"]))
        });
        format!("K\t{scans}\t{entries}\t{choice}")
    }
}

/// The rules: a case's first letter, its name, its generator.
pub type Rule = (char, &'static str, fn(&mut Rng) -> String);
pub const RULES: [Rule; 7] = [
    ('T', "limits", limit::case),
    ('J', "join steps", join::steps),
    ('N', "names", join::wire),
    ('R', "roster", roster::case),
    ('I', "items", item::case),
    ('S', "card scan", card::case),
    ('K', "codes", codes::case),
];
