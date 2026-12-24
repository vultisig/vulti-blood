//! The password importer four ways: the Kotlin and the Swift that the apps
//! have at APPS_COMMIT (`Apps`, unmodified: build-runners.sh), the core's
//! (`rust`), and the Blood port. The cases and their framing are those of
//! harness-password_import.

use std::path::{Path, PathBuf};
use std::process::Command;
use vb_kit::{Frame, Reader};
use vb_password_import::{Answer, Case, Login, New, Ran};
use vulti_core::password_import::{not_in, plan_file, ImportError};
use vulti_core::rng::OsRng;
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::Entry;
use zeroize::Zeroizing;

pub mod gen;

/// The date the runners add logins at.
const NOW: u64 = 1000;

fn entry(l: &Login) -> Entry {
    let code = |s: &String| Totp {
        secret: s.clone(),
        ..Totp::from_secret("GEZDGNBV", "", "").unwrap()
    };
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

/// The core's own answer.
pub fn rust(c: &Case) -> Ran {
    let existing: Vec<Entry> = c.existing.iter().map(entry).collect();
    let plan = match plan_file(Zeroizing::new(c.data.clone()), &existing, NOW, &mut OsRng) {
        Ok(p) => p,
        Err(e) => {
            let code = match e {
                ImportError::NotText => 2,
                ImportError::NoColumns => 3,
                ImportError::Empty => 4,
                ImportError::TooLarge => 5,
            };
            return Ran { answer: Answer::Refused(code).bytes(), pages: vec![] };
        }
    };
    let later: Vec<Entry> = c.later.iter().map(entry).collect();
    let fresh = not_in(&later, plan.entries.iter().map(|e| &**e));
    let new = |e: &Zeroizing<Entry>| {
        assert!((e.created_at, e.updated_at, e.id.len()) == (NOW, NOW, 32));
        New {
            host: e.host.clone(),
            username: e.username.clone(),
            password: e.password.clone(),
            notes: e.notes.clone(),
            quick: e.quick,
            totp: e.totp.as_ref().map(|t| {
                let a = match t.algorithm {
                    Algorithm::Sha1 => 0,
                    Algorithm::Sha256 => 1,
                    Algorithm::Sha512 => 2,
                };
                (t.secret.clone(), t.issuer.clone(), t.account.clone(), t.digits.into(), t.period, a)
            }),
        }
    };
    let answer = Answer::Plan {
        duplicates: plan.duplicates as u32,
        unusable: plan.unusable as u32,
        repeated: plan.repeated as u32,
        no_passwords: plan.no_passwords,
        entries: plan.entries.iter().map(new).collect(),
        fresh: fresh.into_iter().map(|i| i as u32).collect(),
    };
    Ran { answer: answer.bytes(), pages: plan.entries.iter().map(|e| e.login_url.clone()).collect() }
}

/// The runners of one commit of the apps.
pub struct Apps(PathBuf);

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum App {
    Kotlin,
    Swift,
}

impl Apps {
    /// In target/import-runners/`name`, built when they are not there.
    pub fn of(name: &str, commit: &str) -> Apps {
        let here = Path::new(env!("CARGO_MANIFEST_DIR"));
        let dir = here.parent().unwrap().join("target/import-runners").join(name);
        let built = dir.join("BUILT");
        if std::fs::read_to_string(&built).ok().as_deref() != Some(commit) {
            println!("building the runners of {commit}: some minutes");
            let s = Command::new(here.join("build-runners.sh")).arg(&dir).arg(commit).status().unwrap();
            assert!(s.success(), "build-runners.sh");
            std::fs::write(&built, commit).unwrap();
        }
        Apps(dir)
    }

    /// With `VULTI_RUST` on or off.
    pub fn command(&self, app: App, on: bool) -> Command {
        let m = if on { "on" } else { "off" };
        match app {
            App::Swift => Command::new(self.0.join(format!("swift-{m}"))),
            App::Kotlin => {
                let jna = std::env::var("VB_JNA").unwrap_or("/Users/dev/Dev/Vulti/vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar".into());
                // 17 is the runtime the desktop app ships.
                let mut c = Command::new("/opt/homebrew/opt/openjdk@17/bin/java");
                c.arg(format!("-Djna.library.path={}", self.0.display()));
                c.args(["-Dvulti.test=1", &format!("-Dvulti.rust={m}"), "-Xmx8g", "-cp"]);
                c.arg(format!("{}:{jna}", self.0.join("kotlin.jar").display())).arg("MainKt");
                c
            }
        }
    }

    pub fn run(&self, app: App, on: bool, cases: &[Case]) -> Vec<Ran> {
        let mut f = Frame::new();
        f.count(cases.len() as u32);
        for c in cases {
            f.raw(&c.frame());
        }
        let tag = format!("{app:?}-{on}-{}-{:?}", std::process::id(), std::thread::current().id());
        let (i, o) = (self.0.join(format!("{tag}.in")), self.0.join(format!("{tag}.out")));
        std::fs::write(&i, f.as_slice()).unwrap();
        let s = self.command(app, on).arg("run").arg(&i).arg(&o).status().unwrap();
        assert!(s.success(), "the {app:?} runner failed");
        let out = std::fs::read(&o).unwrap();
        let _ = (std::fs::remove_file(&i), std::fs::remove_file(&o));
        let mut r = Reader::new(&out);
        assert_eq!(r.count(), Some(cases.len() as u32));
        cases
            .iter()
            .map(|_| Ran {
                answer: r.bytes().unwrap().to_vec(),
                pages: (0..r.count().unwrap()).map(|_| (r.u8().unwrap() == 1).then(|| r.str().unwrap().to_owned())).collect(),
            })
            .collect()
    }
}

pub fn says(r: &Ran) -> String {
    format!("{:?} {:?}", Answer::read(&r.answer), r.pages).chars().take(700).collect()
}
