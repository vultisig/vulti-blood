//! The harness for `password_import` (seam/password_import.h). The reference is
//! vulti-core's own `password_import` at the pin (rust.rs); the Blood library
//! is called through its C seam (blood.rs). They are compared by [`Ran`]s.
//!
//! Before the core had an importer the references were the two apps' own source
//! files, run by a small program each (kotlin/, swift/, built by
//! build-runners.sh). They read a site by the older rule, so they are compared
//! no more: src/bin/apps.rs counts on what they part from the core.
//!
//! The cases file a runner reads, in the seam's framing: u32 count, then
//! for each case `data` as a byte string, the vault's logins, the vault's
//! logins later (for `notIn`). Logins: u32 count, then host, username,
//! password, notes, u8 1 and the code's secret or u8 0, u8 is a file, u8
//! deleted. What it writes: u32 count, then for each case the answer as a
//! byte string ([`Answer`]) and the new logins' login pages:
//! u32 count, each u8 0 or u8 1 and the address.

pub mod blood;
pub mod core_c;
pub mod gen;
pub mod odd;
pub mod rust;

use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::OnceLock;
use vb_kit::{Frame, Reader};

/// A login already in the vault.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Login {
    pub host: String,
    pub username: String,
    pub password: String,
    pub notes: String,
    pub secret: Option<String>,
    pub file: bool,
    pub deleted: bool,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Case {
    pub name: String,
    pub data: Vec<u8>,
    pub existing: Vec<Login>,
    pub later: Vec<Login>,
}

impl Case {
    pub fn frame(&self) -> Vec<u8> {
        let mut f = Frame::new();
        f.bytes(&self.data);
        for l in [&self.existing, &self.later] {
            f.count(l.len() as u32);
            for l in l {
                f.str(&l.host).str(&l.username).str(&l.password).str(&l.notes);
                match &l.secret {
                    Some(s) => f.u8(1).str(s),
                    None => f.u8(0),
                };
                f.u8(l.file as u8).u8(l.deleted as u8);
            }
        }
        f.into_vec()
    }

    pub fn read(name: &str, frame: &[u8]) -> Option<Case> {
        let mut r = Reader::new(frame);
        let data = r.bytes()?.to_vec();
        let mut lists = [vec![], vec![]];
        for l in &mut lists {
            for _ in 0..r.count()? {
                l.push(Login {
                    host: r.str()?.into(),
                    username: r.str()?.into(),
                    password: r.str()?.into(),
                    notes: r.str()?.into(),
                    secret: if r.u8()? == 1 { Some(r.str()?.into()) } else { None },
                    file: r.u8()? == 1,
                    deleted: r.u8()? == 1,
                });
            }
        }
        let [existing, later] = lists;
        r.finished().then(|| Case { name: name.into(), data, existing, later })
    }
}

/// A new login of a plan, without its id and dates (the runners check the
/// dates and the id's length themselves).
#[derive(Clone, Debug, PartialEq)]
pub struct New {
    pub host: String,
    pub username: String,
    pub password: String,
    pub notes: String,
    pub quick: bool,
    /// secret, issuer, account, digits, period, algorithm.
    pub totp: Option<(String, String, String, u32, u32, u32)>,
}

/// What an import comes to. As bytes: u8 1 for a plan, 2 `notText`, 3
/// `noColumns`, 4 `empty`, 5 `tooLarge`; for a plan then u32 duplicates,
/// unusable, repeated, u8 whether not one row has a password, the entries,
/// and what `notIn` keeps of them as u32 indexes.
#[derive(Clone, Debug, PartialEq)]
pub enum Answer {
    Refused(u8),
    Plan { duplicates: u32, unusable: u32, repeated: u32, no_passwords: bool, entries: Vec<New>, fresh: Vec<u32> },
}

impl Answer {
    pub fn bytes(&self) -> Vec<u8> {
        let mut f = Frame::new();
        match self {
            Answer::Refused(tag) => {
                f.u8(*tag);
            }
            Answer::Plan { duplicates, unusable, repeated, no_passwords, entries, fresh } => {
                f.u8(1).u32(*duplicates).u32(*unusable).u32(*repeated).u8(*no_passwords as u8).count(entries.len() as u32);
                for e in entries {
                    f.str(&e.host).str(&e.username).str(&e.password).str(&e.notes).u8(e.quick as u8);
                    match &e.totp {
                        Some(t) => f.u8(1).str(&t.0).str(&t.1).str(&t.2).u32(t.3).u32(t.4).u32(t.5),
                        None => f.u8(0),
                    };
                }
                f.count(fresh.len() as u32);
                for i in fresh {
                    f.u32(*i);
                }
            }
        }
        f.into_vec()
    }

    pub fn read(b: &[u8]) -> Option<Answer> {
        let mut r = Reader::new(b);
        let tag = r.u8()?;
        if tag != 1 {
            return r.finished().then_some(Answer::Refused(tag));
        }
        let (duplicates, unusable, repeated, no_passwords) = (r.u32()?, r.u32()?, r.u32()?, r.u8()? == 1);
        let mut entries = vec![];
        for _ in 0..r.count()? {
            entries.push(New {
                host: r.str()?.into(),
                username: r.str()?.into(),
                password: r.str()?.into(),
                notes: r.str()?.into(),
                quick: r.u8()? == 1,
                totp: match r.u8()? {
                    0 => None,
                    _ => Some((r.str()?.into(), r.str()?.into(), r.str()?.into(), r.u32()?, r.u32()?, r.u32()?)),
                },
            });
        }
        let fresh = (0..r.count()?).map(|_| r.u32()).collect::<Option<_>>()?;
        r.finished().then_some(Answer::Plan { duplicates, unusable, repeated, no_passwords, entries, fresh })
    }

    /// The first thing two answers differ in, for sorting differences.
    pub fn aspect(&self, other: &Answer) -> &'static str {
        match (self, other) {
            (a, b) if a == b => "same",
            (
                Answer::Plan { duplicates: d, unusable: u, repeated: r, no_passwords: n, entries: e, .. },
                Answer::Plan { duplicates: d2, unusable: u2, repeated: r2, no_passwords: n2, entries: e2, .. },
            ) => {
                if (d, u, r, e.len()) != (d2, u2, r2, e2.len()) {
                    return "counts";
                }
                if n != n2 {
                    return "no passwords";
                }
                for (a, b) in e.iter().zip(e2) {
                    for (same, what) in [
                        (a.password == b.password, "password"),
                        (a.host == b.host, "host"),
                        (a.username == b.username, "username"),
                        (a.totp == b.totp, "one-time code"),
                        (a.notes == b.notes, "notes"),
                        (a.quick == b.quick, "quick"),
                    ] {
                        if !same {
                            return what;
                        }
                    }
                }
                "notIn"
            }
            _ => "whether it is refused",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reference {
    /// PasswordImport.kt as it is.
    Kotlin,
    /// PasswordImport.swift as it is.
    Swift,
}

/// One case's answer, the login pages, and what else a new login gets.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Ran {
    pub answer: Vec<u8>,
    pub pages: Vec<Option<String>>,
    /// Each new login's id, date added and date changed. Empty of an app's
    /// runner, which checks its own.
    pub made: Vec<(String, u64, u64)>,
}

const JNA: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar");

const CORE: &str = if cfg!(target_os = "macos") { "libvb_password_import.dylib" } else { "libvb_password_import.so" };
/// The same beside the runners.
const ITS_CORE: &str = if cfg!(target_os = "macos") { "core.dylib" } else { "core.so" };
/// What build-runners.sh makes here: Swift's needs a Mac.
const MADE: &[&str] = if cfg!(target_os = "macos") { &["kotlin.jar", "swift", ITS_CORE] } else { &["kotlin.jar", ITS_CORE] };

/// The folder cargo builds this profile into, from where this program is.
fn profile() -> PathBuf {
    let exe = std::env::current_exe().unwrap();
    let is = |d: &&Path| d.join(".cargo-lock").is_file() || d.join(".cargo-build-lock").is_file();
    exe.ancestors().skip(1).find(is).unwrap_or_else(|| panic!("{} is not in a folder cargo builds into: run it with cargo", exe.display())).into()
}

/// The newest of this crate's own cdylib. `cargo run --bin` and `cargo test`
/// build it, but only `cargo build` puts it at the top of the folder.
fn built_core(profile: &Path) -> Option<PathBuf> {
    let list = |d: PathBuf| std::fs::read_dir(d).into_iter().flatten().flatten().map(|e| e.path());
    let outs = list(profile.join("build").join(env!("CARGO_PKG_NAME"))).map(|d| d.join("out").join(CORE));
    [profile.join(CORE), profile.join("deps").join(CORE)]
        .into_iter()
        .chain(outs)
        .filter_map(|f| Some((std::fs::metadata(&f).ok()?.modified().ok()?, f)))
        .max()
        .map(|x| x.1)
}

/// The same, built when it is nowhere.
fn core(profile: &Path) -> PathBuf {
    if let Some(f) = built_core(profile) {
        return f;
    }
    let mut c = Command::new(std::env::var_os("CARGO").unwrap_or("cargo".into()));
    c.args(["build", "--offline", "--locked", "--lib", "-p", env!("CARGO_PKG_NAME"), "--profile"]);
    c.arg(if profile.ends_with("debug") { "dev".as_ref() } else { profile.file_name().unwrap() });
    c.arg("--target-dir").arg(profile.parent().unwrap()).current_dir(env!("CARGO_MANIFEST_DIR"));
    println!("{CORE} is not built yet: {c:?}");
    let ok = c.status().is_ok_and(|s| s.success());
    built_core(profile).filter(|_| ok).unwrap_or_else(|| panic!("no {CORE} under {}: run `cargo build -p {}` first", profile.display(), env!("CARGO_PKG_NAME")))
}

/// The folder of the built runners. Builds them when a source is newer.
pub fn runners() -> &'static Path {
    static DIR: OnceLock<PathBuf> = OnceLock::new();
    DIR.get_or_init(|| {
        let here = Path::new(env!("CARGO_MANIFEST_DIR"));
        let profile = profile();
        let dir = profile.join("password_import-runners");
        let made = |f: &str| std::fs::metadata(dir.join(f)).and_then(|m| m.modified()).ok();
        let oldest = MADE.iter().map(|f| made(f)).min().flatten();
        let newest = ["APPS_COMMIT", "build-runners.sh", "kotlin/ffi.kt", "kotlin/Main.kt", "swift/main.swift", "swift/Standins.swift", "src/core_c.rs"]
            .iter()
            .map(|f| std::fs::metadata(here.join(f)).unwrap().modified().unwrap())
            .max();
        if oldest < newest {
            println!("building the apps' runners (build-runners.sh), about half a minute");
            let s = Command::new(here.join("build-runners.sh")).arg(&dir).arg(core(&profile)).status().unwrap();
            assert!(s.success(), "build-runners.sh failed: it needs kotlinc, swiftc and Vulti's clone");
        }
        dir
    })
}

impl Reference {
    /// Whether its runner is there: the Swift one is built on a Mac only.
    pub fn built(self) -> bool {
        runners().join(match self { Reference::Swift => "swift", Reference::Kotlin => "kotlin.jar" }).exists()
    }

    fn command(self) -> Command {
        let dir = runners();
        let mut c = match self {
            Reference::Swift => Command::new(dir.join("swift")),
            Reference::Kotlin => {
                // 17 is the runtime the desktop app ships (its jvmToolchain).
                let java = std::env::var("VB_PI_JAVA").unwrap_or("/opt/homebrew/opt/openjdk@17/bin/java".into());
                let jna = std::env::var("VB_PI_JNA").unwrap_or(JNA.into());
                let mut c = Command::new(java);
                c.arg("-Xss8m").arg("-cp").arg(format!("{}:{jna}", dir.join("kotlin.jar").display())).arg("MainKt");
                c
            }
        };
        c.env("VB_PI_CORE", dir.join(ITS_CORE));
        c
    }

    pub fn run(self, cases: &[Case]) -> Vec<Ran> {
        let mut f = Frame::new();
        f.count(cases.len() as u32);
        for c in cases {
            f.raw(&c.frame());
        }
        let tag = format!("{:?}-{}-{:?}", self, std::process::id(), std::thread::current().id());
        let (i, o) = (runners().join(format!("{tag}.in")), runners().join(format!("{tag}.out")));
        std::fs::write(&i, f.as_slice()).unwrap();
        let s = self.command().arg("run").arg(&i).arg(&o).status().unwrap();
        assert!(s.success(), "the {self:?} runner failed");
        let out = std::fs::read(&o).unwrap();
        let _ = (std::fs::remove_file(&i), std::fs::remove_file(&o));
        let mut r = Reader::new(&out);
        assert_eq!(r.count(), Some(cases.len() as u32));
        let ran = cases
            .iter()
            .map(|_| Ran {
                answer: r.bytes().unwrap().to_vec(),
                pages: (0..r.count().unwrap())
                    .map(|_| (r.u8().unwrap() == 1).then(|| r.str().unwrap().to_owned()))
                    .collect(),
                made: vec![],
            })
            .collect();
        assert!(r.finished());
        ran
    }

    /// Median and fastest nanoseconds of the import function on one case,
    /// then of making 5,000 new ids, which it does and Blood does not.
    pub fn bench(self, case: &Case, warm: usize, runs: usize) -> [u64; 4] {
        let i = runners().join(format!("bench-{:?}-{}.in", self, std::process::id()));
        let mut f = Frame::new();
        f.count(1).raw(&case.frame());
        std::fs::write(&i, f.as_slice()).unwrap();
        let out = self.command().arg("bench").arg(&i).arg(warm.to_string()).arg(runs.to_string()).output().unwrap();
        let _ = std::fs::remove_file(&i);
        assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
        let text = String::from_utf8(out.stdout).unwrap();
        let n: Vec<u64> = text.split_whitespace().map(|x| x.parse().unwrap()).collect();
        [n[0], n[1], n[2], n[3]]
    }
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|b| format!("{b:02x}")).collect()
}

fn unhex(s: &str) -> Vec<u8> {
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).expect("hex")).collect()
}

/// vectors/password_import.tsv (src/bin/vectors.rs says the format).
pub fn to_lines(cases: &[Case], ran: &[Ran]) -> String {
    let mut t = String::new();
    for (c, r) in cases.iter().zip(ran) {
        assert!(!c.name.contains(['\t', '\n']));
        let pages: Vec<String> = r.pages.iter().map(|p| p.as_ref().map_or("-".into(), |p| hex(p.as_bytes()))).collect();
        let made: Vec<String> = r.made.iter().map(|(id, a, b)| format!("{id}:{a}:{b}")).collect();
        t += &[c.name.clone(), hex(&c.frame()), hex(&r.answer), pages.join(","), made.join(",")].join("\t");
        t.push('\n');
    }
    t
}

/// The kept cases and the reference's answers; a case's place is its seed.
pub fn vectors() -> Vec<(Case, Ran)> {
    let text = std::fs::read_to_string(vb_kit::repo_root().join("vectors/password_import.tsv")).unwrap();
    text.lines()
        .map(|l| {
            let f: Vec<&str> = l.split('\t').collect();
            let some = |s: &'static str, t: &str| t.split(s).filter(|_| !t.is_empty()).map(String::from).collect::<Vec<_>>();
            let page = |p: &String| (p != "-").then(|| String::from_utf8(unhex(p)).unwrap());
            let made = |m: &String| {
                let m = some(":", m);
                (m[0].clone(), m[1].parse().unwrap(), m[2].parse().unwrap())
            };
            let ran = Ran { answer: unhex(f[2]), pages: some(",", f[3]).iter().map(page).collect(), made: some(",", f[4]).iter().map(made).collect() };
            (Case::read(f[0], &unhex(f[1])).expect("a case"), ran)
        })
        .collect()
}
