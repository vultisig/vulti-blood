//! password_import.rs, a new login and a login's page. A plan is an object:
//! its calls are cases that follow one another (common.rs, `makes`).

use crate::common::*;
use crate::entries::{entry, some_text, TEXTS};
use crate::slice::{password, totp, HOSTS, NOW};
use vulti_ffi::*;

const ADDRESSES: [&str; 26] = [
    "https://bank.com/login", "http://bank.com:8080/", "bank.com", "https://www.bank.com", "https://me:pw@bank.com/a?b=c#d", "https://acme.okta.com/", "www.gov.uk",
    "https://bank.com/?next=https://evil.com", "evil.com\\@bank.com", "bank.com:80:90", "https:// bank.com /x", "bank.com..", "https://10.0.0.1/x", "http://[::1]:80/",
    "https://bücher.de/ä", "", " ", "android://abc@com.app/", "ftp://bank.com/", "https://bank.com/login?action=login&token=abc", "https://bank.com/s;jsessionid=1/x", "a.shop.foo.ck",
    "HTTPS://BANK.COM/Login", "https://0x7f.1/", "javascript:alert(1)", "https://a.com/%2e%2e/b",
];
const CODES: [&str; 14] = [
    "", "JBSWY3DPEHPK3PXP", "jbsw y3dp ehpk 3pxp", "123456", "otpauth://totp/Bank:me?secret=JBSWY3DPEHPK3PXP&issuer=Bank", "OTPAUTH://totp/x?secret=GEZDGNBVGY3TQOJQ&digits=8",
    "otpauth://hotp/x?secret=GEZDGNBVGY3TQOJQ&counter=1", "otpauth://totp/x?secret=GEZDGNBVGY3TQOJQ&encoder=steam", "not a code!", "JBSWY3DPEHPK3PXP\nGEZDGNBVGY3TQOJQ",
    "bad!\r\nGEZDGNBVGY3TQOJQ\r\n\r\n", "otpauth://", " \n ", "GEZDGNBVGY3TQOJQ====",
];
const HEADS: [&str; 8] = [
    "Title,URL,Username,Password,Notes,OTPAuth", "name,url,username,password,note", "url,username,password,httpRealm,formActionOrigin,guid,timeCreated,timeLastUsed,timePasswordChanged",
    "folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp", "Title,Url,Username,Password,OTPAuth,Favorite,Archived,Tags,Notes",
    "username,username2,username3,title,password,note,url,category,otpSecret", "Name,Url,MatchUrl,Login,Pwd,Note,Folder,RfFieldsV2", "one,two,three",
];

fn address(r: &mut Rng) -> String { match r.below(4) { 0 => r.pick(&HOSTS).into(), 1 => format!("https://{}/p{}", r.pick(&HOSTS), r.below(3)), _ => r.pick(&ADDRESSES).into() } }
fn maybe(r: &mut Rng, one_in: u64, s: String) -> String { if r.chance(one_in) { String::new() } else { s } }

fn row(r: &mut Rng) -> LoginImportRow {
    let (title, url, username, notes, otp) = (if r.chance(3) { address(r) } else { some_text(r) }, address(r), some_text(r), some_text(r), r.pick(&CODES).to_string());
    LoginImportRow {
        title: maybe(r, 4, title), url: maybe(r, 5, url), username: maybe(r, 6, username), password: if r.chance(5) { String::new() } else { format!("pw{}", r.below(4)) },
        notes: maybe(r, 2, notes), otp: maybe(r, 3, otp),
    }
}

fn again(l: &LoginImportRow) -> LoginImportRow {
    LoginImportRow { title: l.title.clone(), url: l.url.clone(), username: l.username.clone(), password: l.password.clone(), notes: l.notes.clone(), otp: l.otp.clone() }
}

/// Rows, some of them more than once.
fn rows(r: &mut Rng, most: u64) -> Vec<LoginImportRow> {
    let mut all: Vec<LoginImportRow> = Vec::new();
    for _ in 0..r.below(most) {
        let mut l = if !all.is_empty() && r.chance(4) { again(&all[r.below(all.len() as u64) as usize]) } else { row(r) };
        if r.chance(6) { l.username = l.username.to_uppercase(); }
        all.push(l);
    }
    all
}

/// A vault that has some of these rows, as an earlier import left them, and others.
fn vault(r: &mut Rng, rows: &[LoginImportRow]) -> Vec<Entry> {
    let mut all: Vec<Entry> = (0..r.below(3)).map(|_| entry(r)).collect();
    if !rows.is_empty() && r.chance(2) {
        let some: Vec<_> = (0..1 + r.below(3)).map(|_| again(&rows[r.below(rows.len() as u64) as usize])).collect();
        all.extend(plan_import_rows(Wiped(some), Wiped(vec![]), NOW - 9).to_save(Wiped(vec![])).ok().unwrap().0);
        // These draws are the case program's own.
        GIVEN.lock().unwrap().1.clear();
        if r.chance(5) { if let Some(e) = all.last_mut() { e.deleted = true; } }
    }
    all
}

fn csv(r: &mut Rng, rows: &[LoginImportRow]) -> Vec<u8> {
    let head = *r.pick_of(&HEADS);
    let end = *r.pick_of(&["\n", "\r\n", "\r"]);
    let mut out = String::new();
    if r.chance(9) { out.push('\u{feff}'); }
    let keeper = r.chance(8);
    if !keeper { out += head; out += end; }
    let cell = |r: &mut Rng, s: &str| if r.chance(3) || s.contains([',', '"', '\n', '\r']) { format!("\"{}\"", s.replace('"', "\"\"")) } else { s.into() };
    for l in rows {
        let cells: Vec<String> = if keeper { [&some_text(r), &l.title, &l.username, &l.password, &l.url, &l.notes, &some_text(r)].iter().map(|s| cell(r, s)).collect() } else {
            head.split(',').map(|h| {
                let h = h.to_lowercase();
                let s = if h.contains("url") || h.contains("uri") { &l.url } else if h.contains("user") || h == "login" { &l.username } else if h.contains("pass") || h == "pwd" { &l.password }
                    else if h.contains("note") { &l.notes } else if h.contains("otp") { &l.otp } else if h == "title" || h == "name" { &l.title } else { "" };
                cell(r, s)
            }).collect()
        };
        out += &cells.join(",");
        out += end;
    }
    let mut b = out.into_bytes();
    if r.chance(30) && !b.is_empty() { let at = r.below(b.len() as u64) as usize; b[at] = r.next() as u8; }
    b
}

fn made(r: Result<std::sync::Arc<LoginImport>, LoginImportError>, at: u8) -> (Answer, Option<std::sync::Arc<LoginImport>>) {
    use LoginImportError::*;
    match r {
        Ok(p) => (makes(at), Some(p)),
        Err(e) => (Some(vec![match e { NotText => 1, NoColumns => 2, Empty => 3, TooLarge => 4 }]), None),
    }
}

/// Every call of the plan in place `at`, in an order of its own.
fn use_of(r: &mut Rng, at: u8, p: &LoginImport, rows: &[LoginImportRow]) {
    let h = [object(at)];
    let counts = |p: &LoginImport| { let c = p.counts(); Some(F::default().u32(c.new).u32(c.duplicates).u32(c.repeated).u32(c.unusable).bit(c.no_passwords).0) };
    let listed = |p: &LoginImport, most: u32| {
        let l = p.listed(most);
        case("login_import_listed", &[], &[h[0], most as u64], Some(l.iter().fold(F::default().u32(l.len() as u32), |f, l| f.s(&l.host).s(&l.username)).0));
    };
    case("login_import_counts", &[], &h, counts(p));
    listed(p, u32::MAX);
    listed(p, r.below(4) as u32);
    for round in 0..2 {
        let there = vault(r, rows);
        let frame = F::default().entries(&there).0;
        case("login_import_to_save", &[&frame], &h, or_error(p.to_save(Wiped(there)), |f, v| f.entries(&v.0)));
        if round == 0 && r.chance(2) {
            p.wipe();
            case("login_import_wipe", &[], &h, Some(vec![1]));
            case("login_import_counts", &[], &h, counts(p));
            listed(p, 9);
        }
    }
}

fn all_closed(at: u8) {
    let h = [object(at)];
    closed("login_import_counts", &[], &h);
    closed("login_import_listed", &[], &[h[0], 5]);
    closed("login_import_to_save", &[&F::default().u32(0).0], &h);
    closed("login_import_wipe", &[], &h);
}

fn rows_frame(all: &[LoginImportRow]) -> Vec<u8> {
    all.iter().fold(F::default().u32(all.len() as u32), |f, l| f.s(&l.title).s(&l.url).s(&l.username).s(&l.password).s(&l.notes).s(&l.otp)).0
}

fn login(site: &str, username: &str, pw: &str, notes: &str, quick: bool, code: Option<Totp>, page: &str, now: u64) {
    let c = match &code { Some(t) => F::default().u8(1).totp(t), None => F::default().u8(0) }.0;
    let e = new_login(site.into(), username.into(), pw.into(), notes.into(), quick, code, page.into(), now).0;
    case("new_login", &[site.as_bytes(), username.as_bytes(), pw.as_bytes(), notes.as_bytes(), &c, page.as_bytes()], &[quick as u64, now], Some(F::default().entry(&e).0));
}

pub fn cases(r: &mut Rng, scale: u64) {
    case("max_password_import", &[], &[], Some(max_password_import().to_le_bytes().to_vec()));
    let page = |a: &str, s: &str| case("normalize_login_url", &[a.as_bytes(), s.as_bytes()], &[], normalize_login_url(a.into(), s.into()).map(|u| F::default().s(&u).0));
    let open = |h: &str, u: Option<&str>| {
        let f = match u { Some(u) => F::default().u8(1).s(u), None => F::default().u8(0) }.0;
        case("open_site_url", &[h.as_bytes(), &f], &[], open_site_url(h.into(), u.map(Into::into)).map(|u| F::default().s(&u).0));
    };
    for a in ADDRESSES.iter().chain(&HOSTS).chain(&TEXTS) {
        for s in ["bank.com", "", "www.bank.com."] { page(a, s); }
        open(a, None);
        open("bank.com", Some(a));
        login(a, "me", "pw", "", true, None, a, NOW);
    }
    // Files that are refused, each way, and one at the limit.
    let huge = vec![b'x'; max_password_import() as usize + 1];
    for (i, f) in [&b""[..], b"\n\n", b"\xff\xfe", b"one,two\n1,2\n", b"url,password\n", b"url,password\n,\n", &huge].into_iter().enumerate() {
        let (a, p) = made(plan_password_import(Wiped(f.to_vec()), Wiped(vec![]), NOW), 0);
        assert!(p.is_none(), "file {i} was read");
        case("plan_password_import", &[f, &F::default().u32(0).0], &[NOW], a);
    }
    // More than one at once: each keeps its own.
    let mut open_ones: Vec<Option<(std::sync::Arc<LoginImport>, Vec<LoginImportRow>)>> = (0..16).map(|_| None).collect();
    all_closed(200);
    for n in 0..5_000 * scale {
        let now = if r.chance(20) { r.next() } else { NOW + n };
        let at = r.below(16) as usize;
        if open_ones[at].take().is_some() { ends(at as u8); if r.chance(3) { all_closed(at as u8); } }
        let most = if r.chance(50) { 200 } else { 9 };
        let mine = rows(r, most);
        let there = vault(r, &mine);
        let frame = F::default().entries(&there).0;
        let p = if r.chance(3) {
            let f = rows_frame(&mine);
            let p = plan_import_rows(Wiped(mine.iter().map(again).collect()), Wiped(there), now);
            case("plan_import_rows", &[&f, &frame], &[now], makes(at as u8));
            Some(p)
        } else {
            let f = csv(r, &mine);
            let (a, p) = made(plan_password_import(Wiped(f.clone()), Wiped(there), now), at as u8);
            case("plan_password_import", &[&f, &frame], &[now], a);
            p
        };
        if let Some(p) = p { use_of(r, at as u8, &p, &mine); open_ones[at] = Some((p, mine)); }
        // And one of the others, now that this one is there too.
        let other = r.below(16) as usize;
        if let Some((p, rows)) = &open_ones[other] { use_of(r, other as u8, p, rows); }

        let mine = rows(r, 9);
        let (a, b) = (vault(r, &mine), vault(r, &mine));
        let (fa, fb) = (F::default().entries(&a).0, F::default().entries(&b).0);
        let kept = import_not_in(Wiped(a), Wiped(b));
        case("import_not_in", &[&fa, &fb], &[], Some(kept.iter().fold(F::default().u32(kept.len() as u32), |f, i| f.u32(*i)).0));
        for _ in 0..3 {
            let (site, user, pw, notes, code) = (address(r), some_text(r), password(r), some_text(r), r.chance(2).then(|| totp(r)));
            let a = address(r);
            login(&site, &user, &pw, &notes, r.chance(2), code, &a, now);
            page(&a, &site);
            let u = if r.chance(3) { None } else { Some(address(r)) };
            open(&site, u.as_deref());
        }
    }
    for at in 0..16 { if open_ones[at].is_some() { ends(at as u8); all_closed(at as u8); } }
}
