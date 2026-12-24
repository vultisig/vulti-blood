//! The apps' own code, run as programs: `build-refs.sh` compiles the
//! unmodified Kotlin and Swift with the real core and the small mains in
//! `kotlin/` and `swift/`. A runner reads a file of cases and writes a file
//! of answers in the seam's own frames.

use crate::model::*;
use std::path::PathBuf;
use std::process::Command;
use std::rc::Rc;
use vb_kit::{Frame, Reader, Timing};

fn dir() -> PathBuf {
    vb_kit::repo_root().join("target/m-list_model/refs")
}

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Ref {
    Kotlin,
    Swift,
}

pub const REFS: [Ref; 2] = [Ref::Kotlin, Ref::Swift];

impl Ref {
    pub fn built(self) -> bool {
        dir().join(if self == Ref::Kotlin { "runner.jar" } else { "runner-swift" }).is_file()
    }

    fn command(self, locale: &str) -> Command {
        let d = dir();
        match self {
            Ref::Kotlin => {
                let java = std::env::var("VB_JAVA").unwrap_or_else(|_| "/opt/homebrew/opt/openjdk/bin/java".into());
                let jna = std::fs::read_to_string(d.join("jna-path")).expect("build-refs.sh wrote it");
                let mut c = Command::new(java);
                let (lang, country) = locale.split_once('_').unwrap();
                c.arg(format!("-Duser.language={lang}")).arg(format!("-Duser.country={country}"));
                c.arg(format!("-Djna.library.path={}", d.display()));
                c.args(["--enable-native-access=ALL-UNNAMED", "-Xss16m", "-cp"]);
                // The app's words in other languages (i18n/), read from where they are; English needs none.
                let w = std::env::var("VULTI_WORKTREE").unwrap_or_else(|_| "/Users/dev/Dev/Vulti/worktrees/usage-overflow".into());
                c.arg(format!("{}:{}:{}:{w}/i18n", d.join("runner.jar").display(), d.join("engine.jar").display(), jna.trim()));
                c.arg("RunnerKt");
                c
            }
            Ref::Swift => {
                let mut c = Command::new(d.join("runner-swift"));
                c.args(["-AppleLocale", locale, "-AppleLanguages"]).arg(format!("({})", &locale[..2]));
                c
            }
        }
    }

    fn start(self, cases: &[Case], locale: &str, more: &[String]) -> Vec<Vec<u8>> {
        let mut f = Frame::new();
        f.count(cases.len() as u32);
        let mut last = usize::MAX;
        for c in cases {
            f.u8(c.ask.op()).u8((c.vault_no != last) as u8);
            if c.vault_no != last {
                f.bytes(&runner_vault(&c.vault));
                last = c.vault_no;
            }
            f.bytes(&c.ask.frame());
        }
        let tag = format!("{:?}-{}-{:?}", self, std::process::id(), std::thread::current().id()).replace(['(', ')'], "");
        let (i, o) = (dir().join(format!("{tag}.in")), dir().join(format!("{tag}.out")));
        std::fs::write(&i, &f.0).unwrap();
        // The paths come first: Swift's Foundation reads "-name value" pairs anywhere.
        let mut c = self.command(locale);
        c.env("VB_IN", &i).env("VB_OUT", &o).env("VB_TIME", more.join(" "));
        let st = c.status().unwrap_or_else(|e| panic!("{self:?} runner: {e}"));
        assert!(st.success(), "{self:?} runner failed: {st}");
        let b = std::fs::read(&o).unwrap();
        let _ = (std::fs::remove_file(i), std::fs::remove_file(o));
        let mut r = Reader::new(&b);
        let out: Vec<Vec<u8>> = (0..cases.len()).map(|_| r.bytes().expect("an answer a case").to_vec()).collect();
        assert!(r.finished());
        out
    }

    /// The answers' frames, in order, in English.
    pub fn run(self, cases: &[Case]) -> Vec<Vec<u8>> {
        self.start(cases, "en_US", &[])
    }

    pub fn run_in(self, cases: &[Case], locale: &str) -> Vec<Vec<u8>> {
        self.start(cases, locale, &[])
    }

    /// Times each case inside the runner, the list's functions only.
    pub fn time(self, cases: &[Case], warm: usize, runs: usize) -> Vec<Timing> {
        self.start(cases, "en_US", &[warm.to_string(), runs.to_string()])
            .iter()
            .map(|b| {
                let mut r = Reader::new(b);
                Timing { median_ns: r.u64().unwrap(), fastest_ns: r.u64().unwrap() }
            })
            .collect()
    }
}

pub fn one(vault: Vec<Entry>, ask: Ask) -> Case {
    Case { vault_no: 0, vault: Rc::new(vault), ask }
}
