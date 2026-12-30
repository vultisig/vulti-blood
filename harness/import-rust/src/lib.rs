//! The password importer four ways: the Kotlin and the Swift that the apps
//! have at APPS_COMMIT (`Apps`, unmodified: build-runners.sh), the core's
//! (`rust`), and the Blood port. The cases, their framing and the core's side are
//! those of harness/password_import.

use std::path::{Path, PathBuf};
use std::process::Command;
use vb_kit::{Frame, Reader};
use vb_password_import::{Answer, Case, Ran};
/// Its odd addresses, which that harness runs against the Blood port too.
pub use vb_password_import::odd as gen;

/// The core's own answer, as far as a runner gives one: without the ids and
/// dates, which each runner checks itself.
pub fn rust(c: &Case) -> Ran {
    Ran { made: vec![], ..vb_password_import::rust::file(c, 0) }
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
        let dir = here.parent().unwrap().parent().unwrap().join("target/import-runners").join(name);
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
                let jna = std::env::var("VB_JNA").unwrap_or_else(|_| format!("{}/bindings/kotlin-smoke/lib/jna-5.17.0.jar", std::env::var("VULTI_REPO").unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti").into())));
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
                made: vec![],
            })
            .collect()
    }
}

pub fn says(r: &Ran) -> String {
    format!("{:?} {:?}", Answer::read(&r.answer), r.pages).chars().take(700).collect()
}
