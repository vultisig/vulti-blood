//! The Blood library, called as an app would call it: read, ask the core,
//! plan, not_in (seam/password_import.h).

use crate::{rust, Answer, Case, Login, New, Ran};
use vb_kit::{Frame, Lib, Reader, Trap};
use vulti_core::{login_page::normalize_login_url, sites::{site_of_login, trim}, totp::parse_otpauth};

type In1 = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
type In2 = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;
type Plan = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *const u8, usize, u64, *const u8, usize, *mut u8, usize) -> i32;

pub struct Blood {
    pub lib: Lib,
    read: In1,
    ask: In1,
    plan: Plan,
    not_in: In2,
    // The site, its root and the username, where `plan` has its three frames.
    new_login: Plan,
}

type Totp = vulti_core::totp::Totp;

fn root(f: &mut Frame, host: &str) {
    match site_of_login(host) {
        Some(r) => f.u8(1).str(&r),
        None => f.u8(0),
    };
}

fn login(f: &mut Frame, host: &str, username: &str, password: &str, notes: &str, secret: &str) {
    f.str(host);
    root(f, host);
    f.str(username).str(password).str(notes);
    match Totp::from_secret(secret, "", "") {
        Ok(t) => f.str(&t.secret),
        Err(_) => f.str(secret),
    };
}

/// The vault's logins as LOGINS, without its files and deleted entries.
pub fn vault(l: &[Login]) -> Vec<u8> {
    let mut f = Frame::new();
    let live: Vec<_> = l.iter().filter(|l| !l.file && !l.deleted).collect();
    f.count(live.len() as u32);
    for l in live {
        login(&mut f, &l.host, &l.username, &l.password, &l.notes, l.secret.as_deref().unwrap_or(""));
    }
    f.into_vec()
}

/// The plan as the app holds it, and each entry's login page.
pub struct Planned {
    pub counts: (u32, u32, u32),
    pub no_passwords: bool,
    pub entries: Vec<New>,
    pub pages: Vec<Option<String>>,
    pub made: Vec<(String, u64, u64)>,
}

impl Blood {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load() -> Option<Blood> {
        let lib = Lib::load_or_skip("password_import")?;
        assert!(lib.reports_traps(), "the library does not report traps");
        // The types are seam/password_import.h's.
        unsafe {
            Some(Blood {
                read: lib.sym("vb_password_import_read").unwrap(),
                ask: lib.sym("vb_password_import_ask").unwrap(),
                plan: lib.sym("vb_password_import_plan").unwrap(),
                not_in: lib.sym("vb_password_import_not_in").unwrap(),
                new_login: lib.sym("vb_password_import_new_login").unwrap(),
                lib,
            })
        }
    }

    pub fn take_trap(&self) -> Option<Trap> {
        self.lib.take_trap()
    }

    // Each pointer handed over is of a live slice with its own length.
    pub fn read(&self, a: &[u8]) -> Option<Vec<u8>> {
        self.lib.call(|o, cap| unsafe { (self.read)(a.as_ptr(), a.len(), o, cap) }).into_bytes()
    }

    pub fn ask(&self, a: &[u8]) -> Option<Vec<u8>> {
        self.lib.call(|o, cap| unsafe { (self.ask)(a.as_ptr(), a.len(), o, cap) }).into_bytes()
    }

    fn five(&self, f: Plan, [a, b, c]: [&[u8]; 3], now: u64, random: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|o, cap| unsafe { f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), now, random.as_ptr(), random.len(), o, cap) })
            .into_bytes()
    }

    pub fn plan(&self, a: &[u8], b: &[u8], c: &[u8], now: u64, random: &[u8]) -> Option<Vec<u8>> {
        self.five(self.plan, [a, b, c], now, random)
    }

    pub fn new_login(&self, site: &[u8], root: &[u8], username: &[u8], now: u64, random: &[u8]) -> Option<Vec<u8>> {
        self.five(self.new_login, [site, root, username], now, random)
    }

    pub fn not_in(&self, a: &[u8], b: &[u8]) -> Option<Vec<u8>> {
        self.lib.call(|o, cap| unsafe { (self.not_in)(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, cap) }).into_bytes()
    }

    /// `plan_file`: `Err` the refusal's tag. `None`: a trap or a refused frame,
    /// never right here.
    pub fn import(&self, data: &[u8], existing: &[u8], seed: usize) -> Option<Result<Planned, u8>> {
        let read = self.read(data)?;
        if read[0] != 1 {
            return Some(Err(read[0]));
        }
        let (tag, p) = self.import_rows(&read[1..], existing, seed)?;
        Some(if tag == 1 { Ok(p) } else { Err(tag) })
    }

    /// `plan_rows`, and the tag that is a file's refusal.
    pub fn import_rows(&self, rows: &[u8], existing: &[u8], seed: usize) -> Option<(u8, Planned)> {
        let asked = self.ask(rows)?;

        // The core's side. Titles and usernames are in ROWS.
        let (mut q, mut r, mut a) = (Reader::new(&asked), Reader::new(rows), Frame::new());
        let n = q.count()?;
        assert_eq!(r.count()?, n);
        a.count(n);
        let mut totps: Vec<Vec<Option<Totp>>> = Vec::with_capacity(n as usize);
        for _ in 0..n {
            let title = r.str()?;
            let _url = r.str()?;
            let username = r.str()?;
            let _ = (r.str()?, r.str()?, r.str()?);
            root(&mut a, q.str()?);
            let lines = q.count()?;
            a.count(lines);
            let mut of_row = vec![];
            for _ in 0..lines {
                let uri = q.u8()? == 1;
                let line = q.str()?;
                let t = if uri { parse_otpauth(line).ok() } else { Totp::from_secret(line, trim(title), username).ok() };
                match &t {
                    Some(t) => a.u8(1).str(&t.secret),
                    None => a.u8(0),
                };
                of_row.push(t);
            }
            totps.push(of_row);
        }
        assert!(q.finished() && r.finished());

        let random = rust::random_for(seed, n as usize);
        let plan = self.plan(rows, a.as_slice(), existing, rust::now_of(seed), &random)?;
        let mut r = Reader::new(&plan);
        let tag = r.u8()?;
        let counts = (r.u32()?, r.u32()?, r.u32()?);
        let no_passwords = r.u8()? == 1;
        let (mut entries, mut pages, mut made) = (vec![], vec![], vec![]);
        for _ in 0..r.count()? {
            let row = r.u32()? as usize;
            let (host, username, password, notes) = (r.str()?, r.str()?, r.str()?, r.str()?);
            let quick = r.u8()? == 1;
            let code = r.u32()?;
            let totp = (code != u32::MAX).then(|| totps[row][code as usize].clone().expect("a code that read"));
            pages.push(normalize_login_url(r.str()?, host));
            entries.push(New {
                host: host.into(),
                username: username.into(),
                password: password.into(),
                notes: notes.into(),
                quick,
                totp: totp.as_ref().map(rust::totp),
            });
            made.push((r.str()?.to_owned(), r.u64()?, r.u64()?));
        }
        assert!(r.finished());
        Some((tag, Planned { counts, no_passwords, entries, pages, made }))
    }

    /// A case's answer as the reference gives it.
    pub fn run(&self, c: &Case, seed: usize) -> Option<Ran> {
        match self.import(&c.data, &vault(&c.existing), seed)? {
            Err(tag) => Some(Ran { answer: Answer::Refused(tag).bytes(), ..Ran::default() }),
            Ok(p) => self.answer(p, &c.later),
        }
    }

    /// The same of an exchange's rows. What the Rust says of a file only, that
    /// no row has a password, is no answer here.
    pub fn run_rows(&self, rows: &[[String; 6]], existing: &[Login], later: &[Login], seed: usize) -> Option<Ran> {
        let mut f = Frame::new();
        f.count(rows.len() as u32);
        rows.iter().flatten().for_each(|t| {
            f.str(t);
        });
        let (_, p) = self.import_rows(f.as_slice(), &vault(existing), seed)?;
        self.answer(Planned { no_passwords: false, ..p }, later)
    }

    /// With what `not_in` keeps.
    fn answer(&self, p: Planned, later: &[Login]) -> Option<Ran> {
        let mut f = Frame::new();
        f.count(p.entries.len() as u32);
        for e in &p.entries {
            login(&mut f, &e.host, &e.username, &e.password, &e.notes, e.totp.as_ref().map_or("", |t| &t.0));
        }
        let kept = self.not_in(&vault(later), f.as_slice())?;
        let mut r = Reader::new(&kept);
        let fresh = (0..r.count()?).map(|_| r.u32()).collect::<Option<_>>()?;
        assert!(r.finished());
        let (duplicates, unusable, repeated) = p.counts;
        let a = Answer::Plan { duplicates, unusable, repeated, no_passwords: p.no_passwords, entries: p.entries, fresh };
        Some(Ran { answer: a.bytes(), pages: p.pages, made: p.made })
    }

    /// `new_login`, its site cleaned by `ask`.
    pub fn new(&self, site: &str, username: &str, page: &str, seed: usize) -> Option<(String, String, String, u64, u64, Option<String>)> {
        let mut f = Frame::new();
        f.count(1).str("").str(site).str("").str("").str("").str("");
        let asked = self.ask(f.as_slice())?;
        let mut its = Frame::new();
        let mut r = Reader::new(&asked);
        r.count()?;
        root(&mut its, r.str()?);
        let made = self.new_login(site.as_bytes(), its.as_slice(), username.as_bytes(), rust::now_of(seed), &rust::random_for(seed, 1))?;
        let mut r = Reader::new(&made);
        let (id, host, username) = (r.str()?.to_owned(), r.str()?.to_owned(), r.str()?.to_owned());
        let (added, changed) = (r.u64()?, r.u64()?);
        assert!(r.finished());
        let page = normalize_login_url(page, &host);
        Some((id, host, username, added, changed, page))
    }
}
