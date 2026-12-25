//! The Blood library, called as an app would call it: read, ask the core,
//! plan, not_in (seam/password_import.h).

use crate::{core_c, Answer, Case, Login, New};
use vb_kit::{Frame, Lib, Reader, Trap};

type In1 = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
type In2 = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;
type In3 = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *const u8, usize, *mut u8, usize) -> i32;

pub struct Blood {
    pub lib: Lib,
    read: In1,
    ask: In1,
    plan: In3,
    not_in: In2,
}

type Totp = vulti_core::totp::Totp;

fn root(f: &mut Frame, host: &str) {
    match core_c::normalize_host(host).filter(|_| !host.is_empty()) {
        Some(r) => f.u8(1).str(&r),
        None => f.u8(0),
    };
}

fn login(f: &mut Frame, host: &str, username: &str, password: &str, notes: &str, secret: &str) {
    f.str(host);
    root(f, host);
    f.str(username).str(password).str(notes).str(secret);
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

    pub fn plan(&self, a: &[u8], b: &[u8], c: &[u8]) -> Option<Vec<u8>> {
        self.lib
            .call(|o, cap| unsafe { (self.plan)(a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), o, cap) })
            .into_bytes()
    }

    pub fn not_in(&self, a: &[u8], b: &[u8]) -> Option<Vec<u8>> {
        self.lib.call(|o, cap| unsafe { (self.not_in)(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, cap) }).into_bytes()
    }

    /// The app's `plan(data, existing)`: `Err` the refusal's tag. `None`: a
    /// trap or a refused frame, never right here.
    pub fn import(&self, data: &[u8], existing: &[u8]) -> Option<Result<Planned, u8>> {
        let read = self.read(data)?;
        if read[0] != 1 {
            return Some(Err(read[0]));
        }
        let rows = &read[1..];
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
                let t = if uri { core_c::parse_otpauth(line) } else { core_c::totp_from_secret(line, title, username) };
                match &t {
                    Some(t) => a.u8(1).str(&t.secret),
                    None => a.u8(0),
                };
                of_row.push(t);
            }
            totps.push(of_row);
        }
        assert!(q.finished() && r.finished());

        let plan = self.plan(rows, a.as_slice(), existing)?;
        let mut r = Reader::new(&plan);
        let tag = r.u8()?;
        let counts = (r.u32()?, r.u32()?, r.u32()?);
        let no_passwords = r.u8()? == 1;
        let (mut entries, mut pages) = (vec![], vec![]);
        for _ in 0..r.count()? {
            let row = r.u32()? as usize;
            let (host, username, password, notes) = (r.str()?, r.str()?, r.str()?, r.str()?);
            let quick = r.u8()? == 1;
            let code = r.u32()?;
            let totp = (code != u32::MAX).then(|| totps[row][code as usize].clone().expect("a code that read"));
            pages.push(core_c::normalize_login_url(r.str()?, host));
            entries.push(New {
                host: host.into(),
                username: username.into(),
                password: password.into(),
                notes: notes.into(),
                quick,
                totp: totp.map(|t| {
                    let f = core_c::totp_frame(&t);
                    let mut r = Reader::new(&f);
                    let s = |r: &mut Reader| r.str().unwrap().to_owned();
                    (s(&mut r), s(&mut r), s(&mut r), r.u32().unwrap(), r.u32().unwrap(), r.u32().unwrap())
                }),
            });
        }
        assert!(r.finished());
        Some(if tag == 1 { Ok(Planned { counts, no_passwords, entries, pages }) } else { Err(tag) })
    }

    /// A case's answer as the reference runners give it, and the pages.
    pub fn run(&self, c: &Case) -> Option<(Answer, Vec<Option<String>>)> {
        let p = match self.import(&c.data, &vault(&c.existing))? {
            Err(tag) => return Some((Answer::Refused(tag), vec![])),
            Ok(p) => p,
        };
        let mut f = Frame::new();
        f.count(p.entries.len() as u32);
        for e in &p.entries {
            login(&mut f, &e.host, &e.username, &e.password, &e.notes, e.totp.as_ref().map_or("", |t| &t.0));
        }
        let kept = self.not_in(&vault(&c.later), f.as_slice())?;
        let mut r = Reader::new(&kept);
        let fresh = (0..r.count()?).map(|_| r.u32()).collect::<Option<_>>()?;
        assert!(r.finished());
        let (duplicates, unusable, repeated) = p.counts;
        Some((Answer::Plan { duplicates, unusable, repeated, no_passwords: p.no_passwords, entries: p.entries, fresh }, p.pages))
    }
}
