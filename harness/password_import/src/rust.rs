//! The reference: vulti-core's own `password_import`, at the pin (Cargo.toml).

use crate::{Answer, Case, Login, New, Ran};
use rand_core::{Infallible, TryCryptoRng, TryRng};
use vulti_core::password_import::{new_login, not_in, plan_file, plan_rows, ImportError, NewLogin, Plan, Row};
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::Entry;
use zeroize::Zeroizing;

/// The random bytes the ids are made of, one after another: the same that the
/// port gets as an input. It gives no more than there are.
pub struct Given<'a>(pub &'a [u8]);

impl TryRng for Given<'_> {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        unreachable!("the import draws bytes only")
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        unreachable!("the import draws bytes only")
    }
    fn try_fill_bytes(&mut self, out: &mut [u8]) -> Result<(), Infallible> {
        let (now, rest) = self.0.split_at(out.len());
        out.copy_from_slice(now);
        self.0 = rest;
        Ok(())
    }
}

impl TryCryptoRng for Given<'_> {}

/// The random bytes of a case, enough for `rows` logins.
pub fn random_for(seed: usize, rows: usize) -> Vec<u8> {
    let mut r = vb_kit::Rng::new(seed as u64 ^ 0x1D5);
    (0..2 * rows).flat_map(|_| r.next_u64().to_le_bytes()).collect()
}

pub fn entry(l: &Login) -> Entry {
    let code = |s: &String| Totp { secret: s.clone(), ..Totp::from_secret("GEZDGNBV", "", "").unwrap() };
    Entry {
        host: l.host.clone(),
        username: l.username.clone(),
        password: l.password.clone(),
        notes: l.notes.clone(),
        totp: l.secret.as_ref().map(code),
        file: l.file.then(Default::default),
        deleted: l.deleted,
        ..Entry::default()
    }
}

/// The date added of every login a case plans.
pub fn now_of(seed: usize) -> u64 {
    // Now and then a date that takes all eight bytes.
    if seed.is_multiple_of(7) { u64::MAX - seed as u64 } else { 1_700_000_000 + seed as u64 }
}

pub fn totp(t: &Totp) -> (String, String, String, u32, u32, u32) {
    let a = match t.algorithm {
        Algorithm::Sha1 => 0,
        Algorithm::Sha256 => 1,
        Algorithm::Sha512 => 2,
    };
    (t.secret.clone(), t.issuer.clone(), t.account.clone(), t.digits.into(), t.period, a)
}

fn answer(plan: Plan, now: u64, later: &[Login]) -> Ran {
    let later: Vec<Entry> = later.iter().map(entry).collect();
    let fresh = not_in(&later, plan.entries.iter().map(|e| &**e));
    let new = |e: &Zeroizing<Entry>| {
        // All an import sets, and nothing else.
        let made = Entry {
            id: e.id.clone(),
            host: e.host.clone(),
            username: e.username.clone(),
            password: e.password.clone(),
            notes: e.notes.clone(),
            quick: e.quick,
            created_at: now,
            updated_at: now,
            totp: e.totp.clone(),
            login_url: e.login_url.clone(),
            ..Entry::default()
        };
        assert!(made == **e, "an import sets a field that is not compared");
        New {
            host: e.host.clone(),
            username: e.username.clone(),
            password: e.password.clone(),
            notes: e.notes.clone(),
            quick: e.quick,
            totp: e.totp.as_ref().map(totp),
        }
    };
    let a = Answer::Plan {
        duplicates: plan.duplicates as u32,
        unusable: plan.unusable as u32,
        repeated: plan.repeated as u32,
        no_passwords: plan.no_passwords,
        entries: plan.entries.iter().map(new).collect(),
        fresh: fresh.into_iter().map(|i| i as u32).collect(),
    };
    Ran {
        answer: a.bytes(),
        pages: plan.entries.iter().map(|e| e.login_url.clone()).collect(),
        made: plan.entries.iter().map(|e| (e.id.clone(), e.created_at, e.updated_at)).collect(),
    }
}

/// `plan_file` and `not_in`. `seed` gives the random bytes and the date.
pub fn file(c: &Case, seed: usize) -> Ran {
    let existing: Vec<Entry> = c.existing.iter().map(entry).collect();
    // At most a login for each line end and one more.
    let rows = 1 + c.data.iter().filter(|b| matches!(b, b'\r' | b'\n')).count();
    let random = random_for(seed, rows);
    match plan_file(Zeroizing::new(c.data.clone()), &existing, now_of(seed), &mut Given(&random)) {
        Ok(p) => answer(p, now_of(seed), &c.later),
        Err(e) => {
            let code = match e {
                ImportError::NotText => 2,
                ImportError::NoColumns => 3,
                ImportError::Empty => 4,
                ImportError::TooLarge => 5,
            };
            Ran { answer: Answer::Refused(code).bytes(), pages: vec![], made: vec![] }
        }
    }
}

/// `plan_rows` and `not_in`: the rows of an app exchange, as they are.
pub fn rows(rows: &[[String; 6]], existing: &[Login], later: &[Login], seed: usize) -> Ran {
    let existing: Vec<Entry> = existing.iter().map(entry).collect();
    let random = random_for(seed, rows.len());
    let each = rows.iter().map(|r| {
        let [title, url, username, password, notes, otp] = r.each_ref().map(String::as_str);
        Row { title, url, username, password, notes, otp }
    });
    answer(plan_rows(each, &existing, now_of(seed), &mut Given(&random)), now_of(seed), later)
}

/// `new_login`: id, host, username, both dates and the login page.
pub fn new(site: &str, username: &str, page: &str, seed: usize) -> (String, String, String, u64, u64, Option<String>) {
    let random = random_for(seed, 1);
    let l = NewLogin { site, username, login_page: page, ..NewLogin::default() };
    let e = new_login(l, now_of(seed), &mut Given(&random));
    (e.id.clone(), e.host.clone(), e.username.clone(), e.created_at, e.updated_at, e.login_url.clone())
}
