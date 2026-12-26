//! The cases: the inputs on which the two apps once parted, those on which the
//! core's site rule parts from the apps' old one, realistic exports of every
//! format, hostile files, and the random generators (odd.rs has one more).

use crate::{Case, Login};
use vb_kit::Rng;

pub const OTP: &str = "otpauth://totp/Bank:alice?secret=GEZDGNBVGY3TQOJQ&issuer=Bank";

pub fn login(host: &str, username: &str, password: &str) -> Login {
    Login { host: host.into(), username: username.into(), password: password.into(), ..Login::default() }
}

fn case(name: &str, data: impl Into<Vec<u8>>) -> Case {
    Case { name: name.into(), data: data.into(), ..Case::default() }
}

/// The inputs on which the two apps answered differently before they were
/// made to agree.
pub fn witnesses() -> Vec<Case> {
    let h = "url,username,password,notes,otpauth\n";
    let w = |n: &str, rows: &str| case(&format!("difference {n}"), format!("{h}{rows}"));
    let raw = |n: &str, d: &str| case(&format!("difference {n}"), d);
    vec![
        raw("1 keeper password spaces", "Work,Bank,alice,  spaced  ,https://bank.example,,\n"),
        w("2 password ends in line separator", "https://a.com,me,\"pw\u{2028}\",,\n"),
        w("2 password ends in next line", "https://a.com,me,pw\u{85},,\n"),
        w("2 password ends in vertical tab and form feed", "https://a.com,me,\"\u{B}pw\u{C}\",,\n"),
        w("3 password composed and decomposed", "https://a.com,me,caf\u{E9},,\nhttps://a.com,me,cafe\u{301},,\n"),
        w("3 password angstrom sign", "https://a.com,me,\u{212B},,\nhttps://a.com,me,\u{C5},,\n"),
        w("3 username composed and decomposed", "https://a.com,jos\u{E9},pw,,\nhttps://a.com,jose\u{301},pw,,\n"),
        w("4 username final sigma", "https://a.com,ΝΙΚΟΣ,pw,,\nhttps://a.com,νικος,pw,,\n"),
        w("4 host final sigma", "https://ΟΔΟΣ/x,me,pw,,\n"),
        w("5 username newer capital", "https://a.com,\u{A7C0},pw,,\nhttps://a.com,\u{A7C1},pw,,\n"),
        raw("6 header ends in a line break", "url,username,\"password\n\",notes\nhttps://a.com,me,pw,n\n"),
        raw("6 header zero width space", "url,username,password\u{200B},notes\nhttps://a.com,me,pw,n\n"),
        raw("7 two byte-order marks", "\u{FEFF}\u{FEFF}url,username,password\nhttps://a.com,me,pw\n"),
        w("8 username zero width space", "https://a.com,\u{200B}me,pw,,\n"),
        w("8 username next line", "https://a.com,me\u{85},pw,,\n"),
        w("8 notes unit separator", "https://a.com,me,pw,\u{1F}n\u{1C},\n"),
        w("8 url zero width space", "https://a.com\u{200B},me,pw,,\n"),
        w("9 codes split by line separator", "https://a.com,me,pw,,\"GEZDGNBVGY3TQOJQ\u{2028}not a key!\"\n"),
        w("9 codes split by vertical tab", "https://a.com,me,pw,,\"not a key!\u{B}GEZDGNBVGY3TQOJQ\"\n"),
        w("10 mark after the slash", "https://a.com/\u{301}x,me,pw,,\n"),
        w("10 mark after the scheme", "https://\u{301}a.com/x,me,pw,,\n"),
        w("10 mark after the at sign", "https://u@\u{301}a.com/x,me,pw,,\n"),
        w("10 mark after the colon", "https://a.com:\u{301}80,me,pw,,\n"),
        w("11 port one half", "https://a.com:\u{BD},me,pw,,\n"),
        w("11 port mathematical digits", "https://a.com:\u{1D7D8},me,pw,,\n"),
        raw("12 title space with a mark", "title,url,username,password\nmy \u{301}bank,,me,pw\n"),
        raw("13 keeper dot with a mark", "F,Bank,,,bank.\u{301}example,note\n"),
        raw("13 keeper title a line break", "F,\"\n\",,pw,,note\n"),
        raw("13 keeper password a line break", "F,Bank,,\"\n\",,note\n"),
        raw("14 keeper code field dotless i", "F,Bank,me,pw,bank.example,,,$oneT\u{131}meCode,GEZDGNBVGY3TQOJQ\n"),
        raw("14 keeper code field dotted I", "F,Bank,me,pw,bank.example,,,$oneT\u{130}meCode,GEZDGNBVGY3TQOJQ\n"),
        w("15 login page", "https://www.bank.example/login?next=1,me,pw,,\n"),
        Case {
            later: vec![login("a.com", "me", "cafe\u{301}")],
            ..w("16 notIn composed and decomposed", "https://a.com,me,caf\u{E9},,\n")
        },
    ]
}

/// (name, header, whether every cell is quoted by that app).
pub const FORMATS: &[(&str, &str, bool)] = &[
    ("chrome", "name,url,username,password,note", false),
    ("firefox", "url,username,password,httpRealm,formActionOrigin,guid,timeCreated,timeLastUsed,timePasswordChanged", true),
    ("safari", "Title,URL,Username,Password,Notes,OTPAuth", false),
    ("1password", "Title,Url,Username,Password,OTPAuth,Favorite,Archived,Tags,Notes", false),
    ("bitwarden", "folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp", false),
    ("lastpass", "url,username,password,totp,extra,name,grouping,fav", false),
    ("dashlane", "username,username2,username3,title,password,note,url,category,otpUrl", false),
    ("dashlane old", "username,username2,username3,title,password,note,url,category,otpSecret", false),
    ("roboform", "Name,Url,MatchUrl,Login,Pwd,Note,Folder,RfFieldsV2", false),
    ("keepassxc", "Group,Title,Username,Password,URL,Notes,TOTP,Icon,Last Modified,Created", true),
    ("nordpass", "name,url,username,password,note,cardholdername,cardnumber,cvc,folder,full_name,phone_number,email", false),
    ("web site", "Web Site,User Name,Password,Comments", false),
    ("keeper", "", false),
];

const SITES: &[&str] = &[
    "https://www.bank.example/login", "https://github.com/", "github.com", "http://accounts.example.co.uk:8080/signin?next=1#top",
    "https://user:pw@mail.example.com/inbox", "https://192.168.1.10:8443/", "http://[::1]:8080/x", "http://localhost:3000",
    "android://hash==@com.example.app/", "https://WWW.Example.COM", "www.com", "https://login.example.com", "https://a.b.example.com/x",
    "", "", "bank.example", "https://xn--mnchen-3ya.de/", "https://münchen.de/", "ftp://files.example.org", "https://alice.github.io",
    "example.com:80:90", "://", ":", "https://", "a b", "https://example.com?x=1", "https://example.com#y", "https://shop.example.com.:443",
];
const TITLES: &[&str] = &["Bank", "GitHub", "github.com", "Wi-Fi at home", "", "", "My Mail", "example.com", "www.shop.example", "Router admin", "Ünï"];
const USERS: &[&str] = &["alice", "Alice", "ALICE", "bob@example.com", "Bob@Example.com", "", " me ", "me", "+44 7700 900123", "josé", "JOSÉ"];
const PASSWORDS: &[&str] = &[
    "hunter2", "p,w\"1", "  spaced  ", "", "", "pw", "pw", "correct horse battery staple", "line\nbreak", "\"quoted\"", "\"", ",", "pässwörd🔑",
    "\r\npw\r\n", "=cmd()", "tab\tin", "'", " ",
];
const NOTES: &[&str] = &["", "", "", "a note", "line one\nline two", " padded ", "with, comma and \"quotes\"", "\n\nx\r\ny\n", "PIN 1234"];
const CODES: &[&str] = &[
    "", "", "", "", OTP, "otpauth://totp/Mail:bob?secret=JBSWY3DPEHPK3PXP&digits=8&period=60&algorithm=SHA256", "GEZDGNBVGY3TQOJQ",
    "gezd gnbv gy3t qojq", "JBSWY3DPEHPK3PXP====", "otpauth://hotp/x?secret=GEZDGNBVGY3TQOJQ&counter=1", "not a key!", "OTPAUTH://TOTP/x?secret=GEZDGNBVGY3TQOJQ",
    "otpauth://totp/x", "JBSWY3DPEHPK3PXP\nGEZDGNBVGY3TQOJQ", "junk1!\r\nGEZDGNBVGY3TQOJQ\n\n  otpauth://totp/a?secret=JBSWY3DPEHPK3PXP  ",
    "steam://ABCDEF", "123456", "otpauth://totp/A%20B:c%40d?secret=GEZDGNBVGY3TQOJQ&issuer=A%20B",
];
const FIELDS: &[&str] = &["Account Number", "TFC:Keeper", "$oneTimeCode", "tfc:keeper", "$ONETIMECODE", "", "PIN", " TFC:Keeper ", "$text:x"];
/// Characters the two references part on, and others like them.
const ODD: &[&str] = &[
    "\u{85}", "\u{2028}", "\u{2029}", "\u{B}", "\u{C}", "\u{1C}", "\u{1F}", "\u{200B}", "\u{FEFF}", "\u{301}", "\u{A0}", "\u{3000}", "\u{202F}", "\u{180E}",
    "\0", "Σ", "Σ", "ΟΔΟΣ", "ς", "İ", "ı", "\u{212A}", "ſ", "ß", "½", "²", "٣", "\u{1D7D8}", "é", "e\u{301}", "\u{212B}", "Å", "🔑", "\u{10FFFF}", "\t", " ", "\r", "\n",
    "\"", ",", ":", "/", "@", ".", "://", "www.", "\u{200D}", "Ǆ", "Α", "-", "_", "1",
];

fn quote(v: &str, always: bool) -> String {
    if always || v.contains([',', '"', '\n', '\r']) {
        format!("\"{}\"", v.replace('"', "\"\""))
    } else {
        v.into()
    }
}

/// A value for a column, by its name.
fn value(r: &mut Rng, column: &str) -> String {
    let c = column.trim().trim_matches('\u{FEFF}').to_lowercase();
    match c.as_str() {
        "url" | "website" | "login_uri" | "web site" | "login url" => {
            if r.chance(1, 4) {
                format!("https://site{}.example/login", r.below(40))
            } else {
                r.pick(SITES).to_string()
            }
        }
        "username" | "user name" | "login" | "login_username" | "email" => r.pick(USERS).to_string(),
        "password" | "login_password" | "pwd" => {
            if r.chance(1, 4) {
                let n = r.range(1, 24) as usize;
                r.ascii(n)
            } else {
                r.pick(PASSWORDS).to_string()
            }
        }
        "title" | "name" => r.pick(TITLES).to_string(),
        "notes" | "note" | "comments" | "extra" => r.pick(NOTES).to_string(),
        "otpauth" | "otp" | "totp" | "login_totp" | "otpsecret" | "otpurl" => r.pick(CODES).to_string(),
        "username2" | "username3" => r.pick(&["", "", "07000", "alice@alt.example", " x "]).to_string(),
        _ => r.pick(&["", "0", "1", "Finance", "{\"a\":1}", "1700000000000"]).to_string(),
    }
}

fn keeper_row(r: &mut Rng) -> Vec<String> {
    let mut v = vec![
        r.pick(&["Personal", "", "Social"]).to_string(),
        r.pick(TITLES).to_string(),
        r.pick(USERS).to_string(),
        value(r, "password"),
        value(r, "url"),
        r.pick(NOTES).to_string(),
    ];
    if r.chance(4, 5) {
        v.push(String::new());
        for _ in 0..r.below(4) {
            let f = r.pick(FIELDS).to_string();
            let code = f.to_lowercase().contains("keeper") || f.to_lowercase().contains("code");
            v.push(f);
            v.push(if code { r.pick(CODES).to_string() } else { r.pick(&["12345", "", " v "]).to_string() });
        }
        if r.chance(1, 8) {
            v.push("odd one out".into());
        }
    }
    v
}

struct Style {
    all: bool,
    eol: &'static str,
    bom: bool,
    last_eol: bool,
}

fn write(rows: &[Vec<String>], s: &Style) -> String {
    let mut t = String::from(if s.bom { "\u{FEFF}" } else { "" });
    for (i, row) in rows.iter().enumerate() {
        t += &row.iter().map(|v| quote(v, s.all)).collect::<Vec<_>>().join(",");
        if s.last_eol || i + 1 < rows.len() {
            t += s.eol;
        }
    }
    t
}

/// A plain export of `n` logins in one format.
fn export(r: &mut Rng, header: &str, n: usize) -> Vec<Vec<String>> {
    if header.is_empty() {
        return (0..n).map(|_| keeper_row(r)).collect();
    }
    let columns: Vec<String> = header.split(',').map(String::from).collect();
    let mut rows = vec![columns.clone()];
    for _ in 0..n {
        rows.push(columns.iter().map(|c| value(r, c)).collect());
    }
    rows
}

fn vault(r: &mut Rng, rows: &[Vec<String>]) -> Vec<Login> {
    let mut v = vec![];
    let cell = |r: &mut Rng| {
        if rows.is_empty() { return String::new() }
        let row = &rows[r.below(rows.len() as u64) as usize];
        if row.is_empty() { String::new() } else { row[r.below(row.len() as u64) as usize].clone() }
    };
    for _ in 0..r.below(6) {
        let near = r.chance(1, 3);
        v.push(Login {
            host: r.pick(&["bank.example", "github.com", "example.com", "login.example.com", "example.co.uk", "", "localhost", "site3.example"]).to_string(),
            username: if near { cell(r) } else { r.pick(USERS).trim().to_string() },
            password: if near { cell(r) } else { r.pick(PASSWORDS).to_string() },
            notes: r.pick(NOTES).trim().to_string(),
            secret: r.chance(1, 5).then(|| "GEZDGNBVGY3TQOJQ".to_string()),
            file: r.chance(1, 12),
            deleted: r.chance(1, 12),
        });
    }
    v
}

/// One random case. `odd`: may hold the characters of [`ODD`].
pub fn random(r: &mut Rng, i: usize, odd: bool) -> Case {
    let (format, header, all) = *r.pick(FORMATS);
    let n = if r.chance(1, 40) { 60 } else { r.below(9) as usize };
    let mut rows = export(r, header, n);
    let mut how = String::new();
    if !header.is_empty() {
        if r.chance(1, 4) {
            how += " reordered";
            let w = rows[0].len() as u64;
            let (a, b) = (r.below(w) as usize, r.below(w) as usize);
            rows.iter_mut().for_each(|x| x.swap(a, b));
        }
        if r.chance(1, 5) {
            how += " missing";
            let a = r.below(rows[0].len() as u64) as usize;
            rows.iter_mut().for_each(|x| {
                x.remove(a);
            });
        }
        if r.chance(1, 6) {
            how += " another";
            let name = r.pick(&["password", "url", "Username", "login", "email", "extra", "otp", "username2", "", "unknown"]).to_string();
            for (k, x) in rows.iter_mut().enumerate() {
                let v = if k == 0 { name.clone() } else { value(r, &name) };
                x.push(v);
            }
        }
        if r.chance(1, 4) {
            how += " case";
            for h in rows[0].iter_mut() {
                *h = match r.below(4) {
                    0 => h.to_uppercase(),
                    1 => h.to_lowercase(),
                    2 => format!(" {h}\t"),
                    _ => h.clone(),
                };
            }
        }
    }
    // Rows of the wrong width, empty rows, the same row again.
    if r.chance(1, 3) && !rows.is_empty() {
        how += " ragged";
        for _ in 0..1 + r.below(3) {
            let at = r.below(rows.len() as u64) as usize;
            match r.below(4) {
                0 => rows[at].push(String::new()),
                1 => {
                    let w = r.below(rows[at].len() as u64 + 1) as usize;
                    rows[at].truncate(w);
                }
                2 => {
                    let again = rows[at].clone();
                    rows.push(again);
                }
                _ => rows.insert(at + 1, vec![String::new(); r.below(4) as usize]),
            }
        }
    }
    if r.chance(1, 60) && rows.len() > 1 && !rows[1].is_empty() {
        how += " long";
        let at = r.below(rows[1].len() as u64) as usize;
        let len = 1000 * r.range(1, 40) as usize;
        rows[1][at] = r.ascii(len);
    }
    if odd && !rows.is_empty() {
        how += " odd";
        for _ in 0..1 + r.below(6) {
            let at = r.below(rows.len() as u64) as usize;
            if rows[at].is_empty() {
                continue;
            }
            let c = r.below(rows[at].len() as u64) as usize;
            let v = &mut rows[at][c];
            for _ in 0..1 + r.below(3) {
                let places: Vec<usize> = v.char_indices().map(|(i, _)| i).chain([v.len()]).collect();
                let p = match r.below(3) {
                    0 => 0,
                    1 => v.len(),
                    _ => *r.pick(&places),
                };
                v.insert_str(p, r.pick(ODD));
            }
        }
    }
    let style = Style {
        all: all ^ r.chance(1, 6),
        eol: r.pick(&["\n", "\n", "\r\n", "\r\n", "\r"]),
        bom: r.chance(1, 5),
        last_eol: r.chance(4, 5),
    };
    let mut data = write(&rows, &style).into_bytes();
    if r.chance(1, 12) {
        how += " damaged";
        r.damage(&mut data);
    } else if r.chance(1, 60) {
        how += " utf-16";
        let mark = r.chance(1, 2);
        data = String::from_utf8(data).unwrap().encode_utf16().flat_map(|u| u.to_le_bytes()).collect();
        if mark {
            data.splice(0..0, [0xFF, 0xFE]);
        }
    }
    let existing = vault(r, &rows);
    let later = vault(r, &rows);
    Case { name: format!("random {i} {format}{how}"), data, existing, later }
}

pub fn randoms(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    (0..n)
        .map(|i| {
            let odd = r.chance(1, 4);
            random(&mut r, i, odd)
        })
        .collect()
}

/// What breaks lower-casing: sigma and what may stand round it, letters
/// whose other case is several letters or in another block, marks,
/// characters that do not show, and pairs of surrogates.
const CASING: &[&str] = &[
    "Σ", "Σ", "Σ", "Σ", "σ", "ς", "Α", "α", "Ο", "İ", "I", "ı", "i", "i\u{307}", "ß", "ẞ", "SS", "ss", "ŉ", "ǰ", "ΐ", "ΰ", "ﬁ", "ﬀ", "ﬅ", "ſ", "s", "S",
    "\u{212A}", "K", "k", "\u{212B}", "Å", "å", "A\u{30A}", "Ω", "\u{2126}", "ω", "Ǆ", "ǅ", "ǆ", "ᾈ", "ᾀ", "ᾼ", "\u{345}", "\u{301}", "\u{307}", "\u{308}",
    "É", "é", "E\u{301}", "e\u{301}", "Ж", "ж", "Ա", "ա", "\u{587}", "\u{10A0}", "\u{2D00}", "\u{1C90}", "\u{10D0}", "\u{13A0}", "\u{AB70}", "Ⓐ", "Ａ", "ａ",
    "\u{A7C0}", "\u{1C89}", "\u{10400}", "\u{10428}", "\u{1E900}", "𝐀", "🔑", "\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}", "\u{AD}", "\u{180E}",
    "_", "-", ".", "'", ":", "/", "@", " ", "1", "\u{B7}", "\u{2019}", "\u{660}", "א", "中", "a", "A", "b", "B",
];

fn casing(r: &mut Rng, most: u64) -> String {
    let mut s = String::new();
    for _ in 0..1 + r.below(most) {
        s += r.pick(CASING);
    }
    s
}

/// The same text as another export may have it.
fn recased(r: &mut Rng, s: &str) -> String {
    match r.below(5) {
        0 => s.to_uppercase(),
        1 => s.to_lowercase(),
        2 => s.chars().flat_map(char::to_lowercase).collect(),
        3 => s.replace('ς', "σ").replace('Σ', "σ"),
        _ => s.into(),
    }
}

/// `n` files whose sites, usernames, titles, column and field names are of
/// [`CASING`], with rows and a vault that hold the same again in other
/// cases. One in forty has an unpaired surrogate, as its three bytes.
pub fn casings(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed ^ 0xCA5E);
    let r = &mut r;
    (0..n)
        .map(|i| {
            let keeper = r.chance(1, 4);
            let mut rows: Vec<Vec<String>> = vec![];
            for _ in 0..1 + r.below(6) {
                if !rows.is_empty() && r.chance(1, 2) {
                    let from = r.below(rows.len() as u64) as usize;
                    let mut again = rows[from].clone();
                    for c in [0, 1, 2, 4] {
                        if r.chance(1, 2) {
                            again[c] = recased(r, &again[c]);
                        }
                    }
                    rows.push(again);
                    continue;
                }
                let url = match r.below(5) {
                    0 => casing(r, 8),
                    1 => format!("https://{}/{}", casing(r, 8), casing(r, 2)),
                    2 => format!("www.{}.{}", casing(r, 4), casing(r, 3)),
                    3 => format!("{}.example.com", casing(r, 4)),
                    _ => String::new(),
                };
                let title = if r.chance(1, 2) { casing(r, 6) } else { "Bank".into() };
                let password = if r.chance(1, 4) { casing(r, 3) } else { r.pick(&["pw", ""]).to_string() };
                let notes = if r.chance(1, 4) { casing(r, 3) } else { String::new() };
                rows.push(vec![title, url, casing(r, 6), password, notes]);
            }
            let (existing, later) = {
                let mut some = || {
                    let mut v = vec![];
                    for _ in 0..r.below(4) {
                        let row = rows[r.below(rows.len() as u64) as usize].clone();
                        let host = row[1].trim_start_matches("https://").split('/').next().unwrap().to_string();
                        v.push(Login { notes: row[4].clone(), ..login(&recased(r, &host), &recased(r, &row[2]), &row[3]) });
                    }
                    v
                };
                (some(), some())
            };
            if keeper {
                for x in &mut rows {
                    let field = r.pick(&["TFC:Keeper", "$oneTimeCode", "TFC:\u{212A}eeper", "$oneT\u{130}meCode", "$oneT\u{131}meCode", "Σ"]).to_string();
                    let field = recased(r, &field);
                    *x = vec!["F".into(), x[0].clone(), x[2].clone(), x[3].clone(), x[1].clone(), x[4].clone(), String::new(), field, "GEZDGNBVGY3TQOJQ".into()];
                }
            } else {
                let mut header: Vec<String> = ["title", "url", "username", "password", "notes"].map(String::from).to_vec();
                for h in &mut header {
                    if !r.chance(1, 6) {
                        continue;
                    }
                    *h = match r.below(4) {
                        0 => h.to_uppercase(),
                        1 => h.replace('i', "\u{130}").replace('s', "\u{17F}"),
                        2 => format!("\u{FEFF}{h}\u{200B}"),
                        _ => format!("{h}\u{200D}"),
                    };
                }
                rows.insert(0, header);
            }
            let style = Style { all: r.chance(1, 2), eol: r.pick(&["\n", "\r\n", "\r"]), bom: r.chance(1, 5), last_eol: true };
            let mut data = write(&rows, &style).into_bytes();
            if r.chance(1, 40) {
                let text = String::from_utf8(data.clone()).unwrap();
                let at: Vec<usize> = text.char_indices().map(|c| c.0).collect();
                let at = *r.pick(&at);
                data.splice(at..at, *r.pick(&[[0xED, 0xA0, 0x80], [0xED, 0xBF, 0xBF]]));
            }
            Case { name: format!("casing {i}{}", if keeper { " keeper" } else { "" }), data, existing, later }
        })
        .collect()
}

/// `n` everyday logins as Apple Passwords writes them, all different; one
/// in five with a code, one in ten with a note.
pub fn everyday(n: usize) -> Vec<u8> {
    let mut r = Rng::new(5000);
    let mut t = String::from("Title,URL,Username,Password,Notes,OTPAuth\r\n");
    for i in 0..n {
        let password = format!("{}{i}", r.ascii(14).replace(' ', "x"));
        let row = [
            format!("Site {}", i / 2),
            format!("https://www.site{}.example/login", i / 2),
            format!("user{i}@example.com"),
            password,
            if i % 10 == 0 { "Recovery codes are in the safe,\nsecond shelf".into() } else { String::new() },
            if i % 5 == 0 { format!("otpauth://totp/Site{i}:user{i}?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=Site{i}") } else { String::new() },
        ];
        t += &row.iter().map(|v| quote(v, false)).collect::<Vec<_>>().join(",");
        t += "\r\n";
    }
    t.into_bytes()
}

/// Inputs for each branch, and the files of both apps' own tests.
fn edges() -> Vec<Case> {
    let mut v = vec![];
    let mut add = |n: &str, d: &str| v.push(case(&format!("edge {n}"), d));
    for (n, d) in [
        ("empty file", ""),
        ("byte-order mark alone", "\u{FEFF}"),
        ("line ends alone", "\r\n\n\r"),
        ("header alone", "url,password\n"),
        ("no columns", "a,b\n1,2\n"),
        ("one NUL", "\0"),
        ("only empty rows", "url,username,password\n,,\n,,\n"),
        ("only empty quoted rows", "url,username,password\n\"\"\n\"\",\"\",\"\"\n"),
        ("no last line end", "url,password\na.com,1"),
        ("ends in a comma", "url,password\na.com,"),
        ("ends in a quote", "url,password\na.com,\"1"),
        ("ends in a doubled quote", "url,password\na.com,\"1\"\""),
        ("text after a quote", "url,password\na.com,\"1\"2\"3\"\n"),
        ("quote inside a cell", "url,password\na.com,1\"2,3\"4\n"),
        ("cr alone", "url,password\ra.com,1\rb.com,2"),
        ("lf then cr", "url,password\n\ra.com,1\n\r"),
        ("cr in quotes", "url,password\na.com,\"\r1\r\n\"\n"),
        ("trailing commas", "url,password,,\na.com,1,,\n"),
        ("short rows", "url,username,password,notes\na.com\nb.com,x\n"),
        ("password column past the row", "url,username,password\na.com,me\n"),
        ("columns twice", "url,url,password,password\na.com,b.com,1,2\n"),
        ("two user columns", "email,username,url,password\ne,u,a.com,1\n"),
        ("title and name", "name,title,url,password\nN,T,,1\n"),
        ("header in capitals", "URL,USERNAME,PASSWORD,NOTES\na.com,me,pw,n\n"),
        ("header in the second row", ",\nurl,password\na.com,1\n"),
        ("semicolons", "url;username;password\na.com;me;pw\n"),
        ("tabs", "url\tusername\tpassword\na.com\tme\tpw\n"),
        ("nul in cells", "url,username,password\na.com,a\0b,c\na.com,a,b\0c\n"),
        ("only a code", "url,otpauth\n,GEZDGNBVGY3TQOJQ\n,GEZDGNBVGY3TQOJQ\n,JBSWY3DPEHPK3PXP\n"),
        ("only a bad code", "url,otpauth\n,not a key!\n"),
        ("only a username", "url,username\n,me\n"),
        ("notes told apart", "title,url,password,notes\nDoor,,,1\nDoor,,,2\nDoor,,,1\n"),
        ("title is a site", "title,url,password\nhttps://a.com/x,,1\na.com:443,,2\nb c,,3\n"),
        ("title is not a site", "title,url,password\n/,,1\n#x,,2\n@,,3\n"),
        ("site gone on the second clean", "title,url,password\nT,::,1\nT,a:b:80,2\nT,x://y://z,3\n"),
        ("www", "url,password\nwww.com,1\nwww.a.com,2\nWWW.www.a.com,3\nwww.,4\nwwwa.com,5\n"),
        ("roots", "url,username,password\nhttps://login.dup.com/x,me,pw\nhttps://www.sub.com,a,1\nhttps://app.sub.com,a,1\nhttps://other.com,me,pw\n"),
        ("addresses", "url,password\nhttps://10.0.1.10,1\nhttps://192.168.1.10,1\nhttp://[::1]:80/,1\nhttp://[0:0:0:0:0:0:0:1]/,1\n"),
        ("arabic port", "url,password\na.com:٣,1\na.com:\u{FF18},1\n"),
        ("apple's own test", "\u{FEFF}Title,URL,Username,Password,Notes,OTPAuth\r\nBank,https://www.Bank.example/login,alice,\"p,w\"\"1\",\"line one\nline two\",\r\nMail,https://mail.example,bob,  spaced  ,,otpauth://totp/Mail:bob?secret=GEZDGNBVGY3TQOJQ\r\nWi-Fi at home,,,hunter2,,\r\nDup,https://mail.example/inbox,BOB,  spaced  ,,\r\n,,,,,\r\nKnown,https://hidden.example,h,hidden-pw,,\r\n"),
        ("the desktop's own test", "name,url,username,password,note,otpauth\nDup,https://dup.com/,ME,pw,,\nBank,https://www.Bank.com:443/login, me ,  spaced  ,n,otpauth://totp/Bank:me?secret=JBSWY3DPEHPK3PXP&issuer=Bank\nBank again,https://www.bank.com, me , spaced ,,\nBank,https://www.bank.com,me,  spaced  ,,\nRouter admin,,,,,\nServer notes,,,,keep this,\n"),
        ("keeper", "Personal,Bank,alice,s3cret,https://bank.example,my note,,TFC:Keeper,otpauth://totp/Bank:alice?secret=GEZDGNBVGY3TQOJQ,Account Number,12345\nSocial,Example,bob,pw,https://example.com,,\n"),
        ("keeper five columns", "a,Bank,c,d,e\n"),
        ("keeper one short row", "F,Bank,me,pw,a.com,n\nF,Bank,me,pw,a.com\n"),
        ("keeper no title", "F,,me,pw,a.com,n\n"),
        ("keeper title alone", "F,Bank,me,,nowhere,n\n"),
        ("keeper by its site", "F,Bank,me,,a.com,n\n"),
        ("keeper by its second row", "F,,,,,\nF,Bank,me,pw,a.com,n\n"),
        ("keeper two codes", "F,Bank,me,pw,a.com,n,,TFC:Keeper,GEZDGNBVGY3TQOJQ,$oneTimeCode,JBSWY3DPEHPK3PXP\n"),
        ("keeper empty code then code", "F,Bank,me,pw,a.com,n,,TFC:Keeper,,$oneTimeCode,JBSWY3DPEHPK3PXP\n"),
        ("keeper half a pair", "F,Bank,me,pw,a.com,n,,PIN\n"),
        ("keeper header that is a row", "username,Bank,me,pw,a.com,n\n"),
        ("greek after characters that do not show", "url,username,password\nhttps://\u{130}\u{FEFF}_\u{200D}\u{200D}Σ/,Α_Σ,1\nhttps://A\u{AD}Σ,A\u{200D}Σ,2\n"),
        ("port after brackets", "url,password\nhttp://[2001:db8::1]:8443/x,1\n[::1]:,2\n[::1]:x,3\n[::1,4\n2001:db8::1:443,5\ng::1:443,6\n"),
        ("spaces kept", "url,password,notes,username2\na.com, p , n , u \nb.com,\"\r\n p\n\",\" \u{200B}\",\na.com, p , n ,\n,,x ,\n,, x,\n"),
        ("no passwords", "url,username,passwort\na.com,me,1\nb.com,you,2\n"),
        ("greek", "url,username,password\nhttps://ΑΣ.GR,ΑΣ ΑΣ,1\nhttps://ΑΣ-GR,Σ,2\nhttps://ΑΣ.,AΣ1,3\n"),
    ] {
        add(n, d);
    }
    let mut c = |n: &str, d: Vec<u8>| v.push(case(&format!("edge {n}"), d));
    c("not utf-8", b"url,password\na.com,\xff\n".to_vec());
    c("overlong", b"url,password\na.com,\xc0\x80\n".to_vec());
    c("a surrogate", b"url,password\na.com,\xed\xa0\x80\n".to_vec());
    c("past the last character", b"url,password\na.com,\xf4\x90\x80\x80\n".to_vec());
    c("cut character", b"url,password\na.com,\xe2\x82".to_vec());
    let wide = |s: &str| s.encode_utf16().flat_map(|u| u.to_le_bytes()).collect::<Vec<u8>>();
    c("utf-16 without a mark", wide("url,password\na.com,1\n"));
    c("utf-16 with a mark", wide("\u{FEFF}url,password\na.com,1\n"));
    c("a cell of 100,000", format!("url,password,notes\na.com,{},{}\n", "p".repeat(100_000), "n\n".repeat(50_000)).into_bytes());
    let mut dup = login("dup.com", "me", "pw");
    for c in &mut v {
        c.existing = vec![dup.clone(), login("hidden.example", "h", "hidden-pw")];
        c.later = vec![login("a.com", "me", "pw"), login("bank.example", "ALICE", "s3cret")];
    }
    let data = "url,username,password,notes,otpauth\nx.dup.com,ME,pw,,\ndup.com,me,,n,GEZDGNBVGY3TQOJQ\n";
    for (n, file, deleted) in [("in the vault", false, false), ("a file in the vault", true, false), ("deleted in the vault", false, true)] {
        (dup.file, dup.deleted) = (file, deleted);
        let mut code = dup.clone();
        (code.password, code.notes, code.secret) = (String::new(), "n".into(), Some("GEZDGNBVGY3TQOJQ".into()));
        let have = vec![dup.clone(), code];
        v.push(Case { name: format!("edge {n}"), data: data.into(), existing: have.clone(), later: vec![] });
        v.push(Case { name: format!("edge {n} later"), data: data.into(), existing: vec![], later: have });
    }
    v
}

/// Addresses that the core's rule (`sites::clean`, `without_www`, `key`) and the
/// one before it read differently, and those round them.
pub const RULE: &[&str] = &[
    // A scheme only before the first `/`, `?` or `#`.
    "bank.com/?next=https://evil.com", "bank.com?u=https://evil.com/x", "bank.com#x://evil.com", "/x://evil.com", "://bank.com", "a://b://c.com",
    "https://bank.com/x://y", "bank.com:x://evil.com",
    // A backslash is a slash to a browser.
    "evil.com\\@bank.com", "https://evil.com\\@bank.com/x", "a.com\\b", "me\\x@bank.com", "u@v@bank.com", "\\bank.com",
    // A port, and an IPv6 address.
    "a.com:80:90", "g::1:443", "[::1]:443", "[::1]:x", "[::1]x:443", "[::1", "2001:db8::1:443", "a.com:", "a.com:٣", ":80", ":", "::", "[]:80", "[::1]:80:90",
    // White space inside.
    "https:// bank.com /x", "me@ bank.com :443", "bank.com :443", "bank.com: 443", "bank .com", "https://\u{200B}bank.com\u{FEFF}/x", "\u{85}bank.com\u{A0}",
    // `www.` goes only when the site is the same without it.
    "www.gov.uk", "www.com", "www.bank.com", "www.co.uk", "www.www.co.uk", "www.www.bank.com", "www.www.www.bank.com", "WWW.Bank.Com", "www.okta.com", "www.acme.okta.com",
    "www.www.okta.com", "www.eu.auth0.com", "www.s3.amazonaws.com", "www.github.io", "www.me.github.io", "www.ck", "www.foo.ck", "www.www.ck", "www.kawasaki.jp",
    "www.city.kawasaki.jp", "www.a.kawasaki.jp", "www.1.2.3.4", "www.127.1", "www.0x7f.1", "www.a.1", "www.localhost", "www.a.localhost", "www.", "www..", "www..com",
    "www.www.", "www.-.-", "www.xn--p1ai", "www.a.xn--p1ai", "wwww.bank.com", "www.uk.com", "www.a.uk.com", "www.blogspot.com",
    // What is no host.
    "www.a_b.c", "www.www.a_b.c", "www.www.www.a_b.c", "www.a b.c", "a_b.c", "www.%41.com", "www.[::1]", "www.[1.2.3.4]", "www.::1.2.3.4", "www.::ffff:1.2.3.4", "www.www.::ffff:1.2.3.4",
    "www.bank..com", "www.münchen.de", "www.www.münchen.de", "www.ΟΔΟΣ.gr", "www.\u{301}a.b", "www.a.\u{A0}", "www.a.\u{200B}b", "www.\u{A0}a.b", "www. a.b", "www.\u{200B}1.2.3.4",
    // Dots at the end.
    "bank.com.", "bank.com..", "www.bank.com..", "www.gov.uk..", "www.com..", "www.a_b.c..", "1.2.3.4.", "1.2.3.4..", "010.0.0.1", "0x7f.1", "[::1].", "...", ".bank.com",
    "[0:0:0:0:0:0:0:1]", "::1", "0:0:0:0:0:0:0:1", "[::FFFF:1.2.3.4]", "256.1.1.1", "nas.01", "163",
];

/// The longest names there are, and a letter more, with and without `www.`.
fn long_hosts() -> Vec<String> {
    let of = |n: usize| {
        let mut s = "a.".repeat(n / 2 - 1) + "bb";
        while s.len() < n {
            s.insert(0, 'c');
        }
        s
    };
    (245..=258).flat_map(|n| [of(n), format!("www.{}", of(n)), format!("www.www.{}", of(n)), format!("www.{}..", of(n))]).collect()
}

/// Each of [`RULE`] as a URL, as a title and as a host the vault holds, beside
/// what it might be read as.
pub fn rules() -> Vec<Case> {
    let all: Vec<String> = RULE.iter().map(|s| s.to_string()).chain(long_hosts()).collect();
    let alike = ["bank.com", "evil.com", "gov.uk", "a_b.c", "www.a_b.c", "1.2.3.4", "okta.com", "acme.okta.com", "::1", "co.uk"];
    let mut v = vec![];
    for (i, s) in all.iter().enumerate() {
        let q = quote(s, true);
        let bare = s.trim_start_matches("www.");
        let data = format!("title,url,username,password\n,{q},me,pw\n{q},,you,pw\n,{},me,pw\n", quote(bare, true));
        let mut hosts = vec![s.clone(), bare.to_string(), format!("www.{s}"), format!("{s}.")];
        hosts.extend(alike.map(String::from));
        // With nothing in the vault, all three rows are new or repeated; then each host.
        v.push(Case { name: format!("rule {i}"), data: data.clone().into(), ..Case::default() });
        for (k, h) in hosts.iter().enumerate() {
            v.push(Case { name: format!("rule {i} vault {k}"), data: data.clone().into(), existing: vec![login(h, "me", "pw")], later: vec![login(h, "you", "pw")] });
        }
    }
    v
}

const NAMES: &[&str] = &[
    "bank.com", "gov.uk", "co.uk", "com", "okta.com", "auth0.com", "windows.net", "amazonaws.com", "github.io", "ck", "kawasaki.jp", "city.kawasaki.jp", "blogspot.com",
    "a_b.c", "%a.b", "1.2.3.4", "127.1", "0x7f.1", "a.1", "::1", "::ffff:1.2.3.4", "[::1]", "localhost", "münchen.de", "compute.amazonaws.com", "uk.com", "example", "",
];

/// A host near the edges of `without_www` and `site_of_login`.
fn near(r: &mut Rng) -> String {
    let mut s = String::new();
    for _ in 0..r.below(4) {
        s += r.pick(&["www.", "www.", "www.", "WWW.", "Www.", "a.", "eu.", "www", "wwww.", "", ".", " ", "\u{200B}", "\u{A0}"]);
    }
    s += r.pick(NAMES);
    s += r.pick(&["", "", "", "", ".", "..", " ", ". .", "\u{85}", "\u{200B}", ".\u{A0}", "_"]);
    s
}

/// `n` files whose addresses are hosts near those edges, dressed as addresses,
/// with a vault that holds the same hosts otherwise dressed.
pub fn hosts(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed ^ 0x40575);
    let r = &mut r;
    (0..n)
        .map(|i| {
            let some: Vec<String> = (0..1 + r.below(3)).map(|_| near(r)).collect();
            let mut data = String::from("title,url,username,password,notes\n");
            for _ in 0..1 + r.below(5) {
                let host = r.pick(&some).clone();
                let host = if r.chance(1, 3) { near(r) } else { host };
                let before = *r.pick(&["", "", "https://", "https://", "x://", "://", "me@", "https://me:pw@", "evil.com\\@", "a/?b=https://", "https:// ", "?x@"]);
                let after = *r.pick(&["", "", "/", ":443", ":", ":x", "/?next=https://evil.com", "?u=x@evil.com", "#a:1", "\\@evil.com", " :80", ":80:90", "\\x"]);
                let url = format!("{before}{host}{after}");
                let (title, url) = if r.chance(1, 5) { (url, String::new()) } else { (String::new(), url) };
                let (user, pw, note) = (*r.pick(&["me", "me", "ME", "you"]), *r.pick(&["pw", "pw", ""]), *r.pick(&["", "", " n"]));
                data += &format!("{},{},{user},{pw},{note}\n", quote(&title, true), quote(&url, true));
            }
            let mut vault = || -> Vec<Login> {
                (0..r.below(4))
                    .map(|_| {
                        let h = r.pick(&some).clone();
                        let h = match r.below(5) {
                            0 => format!("www.{h}"),
                            1 => h.trim_start_matches("www.").to_string(),
                            2 => format!("{h}."),
                            3 => h.to_uppercase(),
                            _ => h,
                        };
                        Login { notes: r.pick(&["", "n"]).to_string(), ..login(&h, r.pick(&["me", "you"]), r.pick(&["pw", "pw", ""])) }
                    })
                    .collect()
            };
            let (existing, later) = (vault(), vault());
            Case { name: format!("hosts {i}"), data: data.into(), existing, later }
        })
        .collect()
}

/// The rows of an app exchange: what no file gives, texts with their spaces.
pub fn exchange(r: &mut Rng) -> Vec<[String; 6]> {
    let mut rows: Vec<[String; 6]> = vec![];
    for _ in 0..r.below(7) {
        if !rows.is_empty() && r.chance(1, 4) {
            let again = r.pick(&rows).clone();
            rows.push(again);
            continue;
        }
        let mut row = ["title", "url", "username", "password", "notes", "otp"].map(|c| value(r, c));
        if r.chance(1, 3) {
            row[1] = near(r);
        }
        for t in &mut row {
            if r.chance(1, 5) {
                *t = format!("{}{t}{}", r.pick(ODD), r.pick(ODD));
            }
        }
        rows.push(row);
    }
    rows
}

/// The vectors' cases, the same every time.
pub fn cases() -> Vec<Case> {
    let mut v = witnesses();
    v.extend(edges());
    // One of the rule's in seven: all of them are compared, but not kept.
    v.extend(rules().into_iter().step_by(7));
    let mut r = Rng::new(0xC5F);
    for (name, header, all) in FORMATS {
        for eol in ["\n", "\r\n", "\r"] {
            for quoted in [*all, !*all] {
                for bom in [false, true] {
                    let rows = export(&mut r, header, 5);
                    let style = Style { all: quoted, eol, bom, last_eol: true };
                    v.push(Case {
                        name: format!("format {name} {eol:?}{}{}", if quoted { " quoted" } else { "" }, if bom { " bom" } else { "" }),
                        data: write(&rows, &style).into(),
                        existing: vault(&mut r, &rows),
                        later: vault(&mut r, &rows),
                    });
                }
            }
        }
    }
    v.extend(randoms(0x5EED, 450));
    v
}
