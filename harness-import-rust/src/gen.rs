//! Exports weighted to what the other harness has few of: the odd addresses of
//! harness-sites, as URL or as title, headers with a name twice, usernames that
//! only look the same, letters with three cases, and quotes in odd places.

use vb_kit::Rng;
use vb_password_import::{gen::FORMATS, Case, Login};
use vb_sites::gen::address;

const ALIKE: &[&[&str]] = &[
    &["josé", "jose\u{301}", "JOSÉ", "JOSE\u{301}"],
    &["Ǆ", "ǅ", "ǆ"],
    &["ΝΙΚΟΣ", "νικος", "νικοσ", "Νικος"],
    &["İ", "i\u{307}", "I", "ı", "i"],
    &["\u{212A}ate", "Kate", "kate"],
    &["ẞ", "ß", "ss", "SS"],
    &["me", " me", "me\u{200B}", "m\u{200B}e", "ME\u{FEFF}"],
    &["Å", "\u{212B}", "A\u{30A}", "å"],
    &["ﬁn", "fin", "FIN"],
    &["user@Example.com", "USER@example.com", "user@example.com."],
    &["", " ", "\u{85}"],
];
const PASSWORDS: &[&str] = &["pw", "pw", "pw", "pW", "", "", "caf\u{E9}", "cafe\u{301}", " pw", "pw\n", "a\0b", "p\"w", "\"", ","];
const TEXTS: &[&str] = &["", "", "", "n", " n", "n\u{85}", "two\nlines", "Bank", "\u{2028}", "a: b", "\"q\""];
const CODES: &[&str] = &[
    "", "", "GEZDGNBVGY3TQOJQ", "gezd-gnbv gy3t qojq", "GEZDGNBVGY3TQOJ1", "otpauth://totp/B:me?secret=GEZDGNBV",
    "OTPAUTH://totp/B?secret=GEZDGNBV&digits=8", "otpauth://hotp/B?secret=GEZDGNBV", "x!\nGEZDGNBV\rGEZDGNBVGY3TQOJQ",
    "otpauth://totp/%ff?secret=GEZDGNBV", "otpauth://totp/B?secret=GEZDGNBV&period=0", "otpauth://totp/B?secret=GEZDGNBV&algorithm=MD5",
    "\u{FF2F}TPAUTH://totp/B?secret=GEZDGNBV", "a", "ab", "=",
];

fn cell(r: &mut Rng, v: &str, always: bool) -> String {
    if !(always || v.contains([',', '"', '\n', '\r'])) {
        return match r.below(40) {
            // Quotes where none belong, and one that is never closed.
            0 if !v.is_empty() => format!("x\"{v}\"y"),
            1 => format!("{v}\"\""),
            2 => format!("\"{v}"),
            _ => v.into(),
        };
    }
    format!("\"{}\"", v.replace('"', "\"\""))
}

fn value(r: &mut Rng, column: &str, alike: &[&str]) -> String {
    let c = column.trim().to_ascii_lowercase();
    match c.as_str() {
        "url" | "website" | "login_uri" | "web site" | "login url" => match r.below(4) {
            0 => r.pick(&["https://a.com/login", "a.com", "https://www.a.com/x?token=1", "http://b.a.com", ""]).to_string(),
            _ => address(r),
        },
        "title" | "name" => match r.below(3) {
            0 => address(r),
            _ => r.pick(TEXTS).to_string(),
        },
        "username" | "user name" | "login" | "login_username" | "email" | "username2" | "username3" => r.pick(alike).to_string(),
        "password" | "login_password" | "pwd" => r.pick(PASSWORDS).to_string(),
        "otpauth" | "otp" | "totp" | "login_totp" | "otpsecret" | "otpurl" => r.pick(CODES).to_string(),
        _ => r.pick(TEXTS).to_string(),
    }
}

fn case(r: &mut Rng, i: usize) -> Case {
    let (format, header, all) = *r.pick(FORMATS);
    let mut columns: Vec<String> = if header.is_empty() {
        "folder,title,username,password,url,notes,shared".split(',').map(String::from).collect()
    } else {
        header.split(',').map(String::from).collect()
    };
    if !header.is_empty() {
        // A name twice, or a second name for the same thing, anywhere.
        for _ in 0..r.below(3) {
            let again = match r.below(2) {
                0 => r.pick(&columns).clone(),
                _ => r.pick(&["url", "website", "login", "email", "username", "pwd", "password", "note", "extra", "otp", "username2", "username3"]).to_string(),
            };
            let at = r.below(columns.len() as u64 + 1) as usize;
            columns.insert(at, again);
        }
    }
    let alike = *r.pick(ALIKE);
    let mut rows: Vec<Vec<String>> = vec![];
    for _ in 0..r.below(8) {
        if !rows.is_empty() && r.chance(1, 3) {
            // The same login but for one thing.
            let mut again = r.pick(&rows).clone();
            let at = r.below(columns.len() as u64) as usize;
            again[at] = value(r, &columns[at], alike);
            rows.push(again);
        } else {
            rows.push(columns.iter().map(|c| value(r, c, alike)).collect());
        }
    }
    let vault = |r: &mut Rng| -> Vec<Login> {
        let of = |row: &[String], names: &[&str]| {
            let at = columns.iter().position(|c| names.contains(&c.to_ascii_lowercase().as_str()));
            at.map_or(String::new(), |i| row[i].clone())
        };
        (0..r.below(4))
            .filter_map(|_| {
                let row = if rows.is_empty() { return None } else { r.pick(&rows).clone() };
                Some(Login {
                    host: if r.chance(1, 2) { address(r) } else { of(&row, &["url", "website", "login_uri"]) },
                    username: if r.chance(1, 2) { r.pick(alike).to_string() } else { of(&row, &["username", "login"]) },
                    password: of(&row, &["password", "login_password", "pwd"]),
                    notes: of(&row, &["notes", "note", "extra"]),
                    secret: r.chance(1, 4).then(|| r.pick(CODES).to_string()),
                    file: r.chance(1, 12),
                    deleted: r.chance(1, 12),
                })
            })
            .collect()
    };
    let (existing, later) = (vault(r), vault(r));
    if header.is_empty() {
        for row in &mut rows {
            for _ in 0..r.below(4) {
                row.push(r.pick(&["TFC:Keeper", "$oneTimeCode", "PIN", "", "tfc:\u{212A}eeper"]).to_string());
                let of = if r.chance(1, 2) { CODES } else { TEXTS };
                row.push(r.pick(of).to_string());
            }
        }
    } else {
        rows.insert(0, columns.clone());
    }
    let quoted = all ^ r.chance(1, 5);
    let mut text = r.pick(&["", "", "", "\u{FEFF}", "\u{FEFF}\u{FEFF}"]).to_string();
    for row in &rows {
        let row: Vec<String> = row.iter().map(|v| cell(r, v, quoted)).collect();
        text += &row.join(",");
        text += r.pick(&["\n", "\n", "\n", "\r\n", "\r\n", "\r", "\n\n"]);
    }
    Case { name: format!("odd {i} {format}"), data: text.into_bytes(), existing, later }
}

pub fn odd(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed ^ 0x0DD);
    (0..n).map(|i| case(&mut r, i)).collect()
}
