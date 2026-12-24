//! The harness for `password_import` (seam/password_import.h). Two
//! references, each the app's own source file run by a small program
//! (kotlin/, swift/, built by build-runners.sh), and the Blood library
//! through its C seam (blood.rs). They are compared by [`Answer`]s.
//!
//! The cases file a runner reads, in the seam's framing: u32 count, then
//! for each case `data` as a byte string, the vault's logins, the vault's
//! logins later (for `notIn`). Logins: u32 count, then host, username,
//! password, notes, u8 1 and the code's secret or u8 0, u8 is a file, u8
//! deleted. What it writes: u32 count, then for each case the answer as a
//! byte string ([`Answer`]) and the login pages (Swift; none for Kotlin):
//! u32 count, each u8 0 or u8 1 and the address.

pub mod blood;
pub mod core_c;
pub mod gen;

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
/// unusable, repeated, the entries, and what `notIn` keeps of them as u32
/// indexes.
#[derive(Clone, Debug, PartialEq)]
pub enum Answer {
    Refused(u8),
    Plan { duplicates: u32, unusable: u32, repeated: u32, entries: Vec<New>, fresh: Vec<u32> },
}

impl Answer {
    pub fn bytes(&self) -> Vec<u8> {
        let mut f = Frame::new();
        match self {
            Answer::Refused(tag) => {
                f.u8(*tag);
            }
            Answer::Plan { duplicates, unusable, repeated, entries, fresh } => {
                f.u8(1).u32(*duplicates).u32(*unusable).u32(*repeated).count(entries.len() as u32);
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
        let (duplicates, unusable, repeated) = (r.u32()?, r.u32()?, r.u32()?);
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
        r.finished().then_some(Answer::Plan { duplicates, unusable, repeated, entries, fresh })
    }

    /// The first thing two answers differ in, for sorting differences.
    pub fn aspect(&self, other: &Answer) -> &'static str {
        match (self, other) {
            (a, b) if a == b => "same",
            (Answer::Plan { duplicates: d, unusable: u, repeated: r, entries: e, .. }, Answer::Plan { duplicates: d2, unusable: u2, repeated: r2, entries: e2, .. }) => {
                if (d, u, r, e.len()) != (d2, u2, r2, e2.len()) {
                    return "counts";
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
    /// PasswordImport.kt with the documentation's answer for Keeper
    /// passwords: one line changed (build-runners.sh). The chosen
    /// reference (blood/password_import/DIFFERENCES.md).
    Documented,
    /// PasswordImport.swift as it is.
    Swift,
}

/// One case's answer, and the login pages (Swift).
#[derive(Clone, Debug, PartialEq)]
pub struct Ran {
    pub answer: Vec<u8>,
    pub pages: Vec<Option<String>>,
}

const JNA: &str = "/Users/dev/Dev/Vulti/vulti-new/bindings/kotlin-smoke/lib/jna-5.17.0.jar";

/// The folder of the built runners. Builds them when a source is newer.
pub fn runners() -> &'static Path {
    static DIR: OnceLock<PathBuf> = OnceLock::new();
    DIR.get_or_init(|| {
        let here = Path::new(env!("CARGO_MANIFEST_DIR"));
        // Beside this program or in a folder above it; `cargo test` alone
        // leaves it in the `out` of a build folder beside the test's own.
        const CORE: &str = "libvb_password_import.dylib";
        let exe = std::env::current_exe().unwrap();
        let (profile, core) = exe
            .ancestors()
            .skip(1)
            .flat_map(|d| {
                let outs = std::fs::read_dir(d).into_iter().flatten().flatten().map(|e| e.path().join("out").join(CORE));
                [d.join(CORE), d.join("deps").join(CORE)].into_iter().chain(outs).map(move |f| (d, f))
            })
            .find(|(_, f)| f.is_file())
            .expect("the crate's cdylib: cargo build first");
        let dir = profile.join("password_import-runners");
        let made = |f: &str| std::fs::metadata(dir.join(f)).and_then(|m| m.modified()).ok();
        let oldest = ["kotlin.jar", "documented.jar", "swift", "core.dylib"].iter().map(|f| made(f)).min().flatten();
        let newest = ["build-runners.sh", "kotlin/ffi.kt", "kotlin/Main.kt", "swift/main.swift", "swift/Standins.swift", "src/core_c.rs"]
            .iter()
            .map(|f| std::fs::metadata(here.join(f)).unwrap().modified().unwrap())
            .max();
        if oldest < newest {
            let s = Command::new(here.join("build-runners.sh")).arg(&dir).arg(core).status().unwrap();
            assert!(s.success(), "build-runners.sh failed");
        }
        dir
    })
}

impl Reference {
    fn command(self) -> Command {
        let dir = runners();
        let mut c = match self {
            Reference::Swift => Command::new(dir.join("swift")),
            _ => {
                // 17 is the runtime the desktop app ships (its jvmToolchain).
                let java = std::env::var("VB_PI_JAVA").unwrap_or("/opt/homebrew/opt/openjdk@17/bin/java".into());
                let jar = if self == Reference::Kotlin { "kotlin.jar" } else { "documented.jar" };
                let jna = std::env::var("VB_PI_JNA").unwrap_or(JNA.into());
                let mut c = Command::new(java);
                c.arg("-Xss8m").arg("-cp").arg(format!("{}:{jna}", dir.join(jar).display())).arg("MainKt");
                c
            }
        };
        c.env("VB_PI_CORE", dir.join("core.dylib"));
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
pub fn to_lines(cases: &[Case], k: &[Ran], d: &[Ran], s: &[Ran]) -> String {
    let mut t = String::new();
    for (i, c) in cases.iter().enumerate() {
        let or_same = |r: &Ran| if r.answer == k[i].answer { "=".into() } else { hex(&r.answer) };
        let pages: Vec<String> = s[i].pages.iter().map(|p| p.as_ref().map_or("-".into(), |p| hex(p.as_bytes()))).collect();
        assert!(!c.name.contains(['\t', '\n']));
        t += &[c.name.clone(), hex(&c.frame()), hex(&k[i].answer), or_same(&d[i]), or_same(&s[i]), pages.join(",")].join("\t");
        t.push('\n');
    }
    t
}

pub struct Vector {
    pub case: Case,
    pub kotlin: Vec<u8>,
    pub documented: Vec<u8>,
    pub swift: Vec<u8>,
    pub pages: Vec<Option<String>>,
}

pub fn vectors() -> Vec<Vector> {
    let text = std::fs::read_to_string(vb_kit::repo_root().join("vectors/password_import.tsv")).unwrap();
    text.lines()
        .map(|l| {
            let f: Vec<&str> = l.split('\t').collect();
            let kotlin = unhex(f[2]);
            let or_same = |s: &str| if s == "=" { kotlin.clone() } else { unhex(s) };
            let page = |p: &str| (p != "-").then(|| String::from_utf8(unhex(p)).unwrap());
            Vector {
                case: Case::read(f[0], &unhex(f[1])).expect("a case"),
                documented: or_same(f[3]),
                swift: or_same(f[4]),
                pages: if f[5].is_empty() { vec![] } else { f[5].split(',').map(page).collect() },
                kotlin,
            }
        })
        .collect()
}
