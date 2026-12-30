//! One site rule beside the ones it replaces: `vulti_core::sites` against the
//! Kotlin engine's functions, the Swift `Sites`, and a browser's URL parser.
//!
//! The Kotlin and Swift are the sources the apps ship, cut out of the commit
//! in `APPS_COMMIT` and not edited (`build-runners.sh`). Every runner reads
//! one file of texts and writes one of answers:
//!
//! * texts: for each, a `u32` (little-endian) length and its UTF-8;
//! * answers: for each text the [`FIELDS`] in order, each a length and UTF-8,
//!   with length `NONE` for "no answer" and `NOT_HERE` for a function this
//!   app does not have. Node's file has one field, the host.

pub mod core_c;
pub mod gen;

use std::path::{Path, PathBuf};
use std::process::Command;
use vulti_core::sites;

pub const NONE: u32 = u32::MAX;
pub const NOT_HERE: u32 = u32::MAX - 1;

/// What is compared: the Kotlin function, the Swift one, the core's.
pub const FIELDS: [&str; 15] = [
    "clean", "typed_host", "lookup", "to_store", "to_store of typed_host", "normalize_host",
    "shown", "name", "key", "query", "from_text", "full_site", "trim", "lower", "fold",
];

/// An answer: `Err` for a function that app does not have.
pub type Answer = Result<Option<String>, ()>;

/// The core's answers. `full_site` stays in the apps.
pub fn rust(t: &str) -> [Answer; 15] {
    let l = sites::labels(t);
    let typed = sites::typed_host(t);
    [
        Ok(Some(sites::clean(t))),
        Ok(typed.clone()),
        Ok(sites::lookup(t)),
        Ok(Some(sites::to_store(t))),
        Ok(typed.map(|h| sites::without_www(&h).to_owned())),
        Ok(sites::normalize_host(t).ok()),
        Ok(Some(l.shown)),
        Ok(Some(l.name)),
        Ok(Some(l.key)),
        Ok(sites::query(t)),
        Ok(sites::from_text(t).map(str::to_owned)),
        Err(()),
        Ok(Some(sites::trim(t).to_owned())),
        Ok(Some(sites::lower(t))),
        Ok(Some(sites::fold(t))),
    ]
}

pub fn write_texts(path: &Path, texts: &[String]) {
    let mut out = Vec::new();
    for t in texts {
        out.extend_from_slice(&(t.len() as u32).to_le_bytes());
        out.extend_from_slice(t.as_bytes());
    }
    std::fs::write(path, out).unwrap();
}

/// A runner's file, `per` fields a text.
pub fn read_answers(path: &Path, per: usize) -> Vec<Vec<Answer>> {
    let b = std::fs::read(path).unwrap();
    let mut at = 0;
    let mut out = Vec::new();
    while at < b.len() {
        let mut row = Vec::with_capacity(per);
        for _ in 0..per {
            let n = u32::from_le_bytes(b[at..at + 4].try_into().unwrap());
            at += 4;
            row.push(match n {
                NONE => Ok(None),
                NOT_HERE => Err(()),
                n => {
                    let s = std::str::from_utf8(&b[at..at + n as usize]).unwrap();
                    at += n as usize;
                    Ok(Some(s.to_owned()))
                }
            });
        }
        out.push(row);
    }
    out
}

/// The runners, built once into `target/sites-runners`.
pub struct Runners {
    dir: PathBuf,
}

impl Runners {
    pub fn new(released: bool) -> Runners {
        let root = vb_kit::repo_root();
        let name = if released { "sites-released" } else { "sites-runners" };
        let dir = root.join("target").join(name);
        std::fs::create_dir_all(&dir).unwrap();
        // Beside the running program: target/release, or deps/ under it.
        let exe = std::env::current_exe().unwrap();
        let cdylib = exe
            .ancestors()
            .map(|d| d.join("libvb_sites.dylib"))
            .find(|p| p.is_file())
            .expect("libvb_sites.dylib: cargo build --release -p vb-sites");
        if !dir.join("swift").is_file() || !dir.join("kotlin.jar").is_file() {
            let mut c = Command::new(root.join("harness/sites/build-runners.sh"));
            c.arg(&dir).arg(cdylib);
            if released {
                c.arg("released");
            }
            assert!(c.status().unwrap().success(), "build-runners.sh");
        }
        Runners { dir }
    }

    fn run(&self, mut c: Command, texts: &Path, answers: &Path) {
        c.arg(texts).arg(answers);
        c.env("VB_SITES_CORE", self.dir.join("core.dylib"));
        if self.dir.ends_with("sites-released") {
            c.env("VB_SITES_RELEASED", "1");
        }
        assert!(c.status().unwrap().success(), "{c:?}");
    }

    /// Kotlin's, Swift's and Node's answers, `per` fields a text.
    pub fn ask(&self, texts: &[String], per: usize) -> [Vec<Vec<Answer>>; 3] {
        let f = |n: &str| self.dir.join(n);
        write_texts(&f("texts"), texts);
        let clone = std::env::var("VULTI_CLONE")
            .or_else(|_| std::env::var("VULTI_REPO")).unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti").into());
        let jna = std::env::var("VB_SITES_JNA")
            .unwrap_or_else(|_| format!("{clone}/bindings/kotlin-smoke/lib/jna-5.17.0.jar"));
        let mut kotlin = Command::new("java");
        kotlin.args(["-Xmx4g", "-cp"]);
        kotlin.arg(format!("{}:{jna}", f("kotlin.jar").display()));
        kotlin.arg(if self.dir.ends_with("sites-released") { "ReleasedKt" } else { "MainKt" });
        self.run(kotlin, &f("texts"), &f("kotlin.out"));
        self.run(Command::new(f("swift")), &f("texts"), &f("swift.out"));
        let mut node = Command::new("node");
        node.arg("--max-old-space-size=4096").arg(vb_kit::repo_root().join("harness/sites/node/main.mjs"));
        self.run(node, &f("texts"), &f("node.out"));
        let k = read_answers(&f("kotlin.out"), per);
        let s = read_answers(&f("swift.out"), per);
        let n = read_answers(&f("node.out"), 1);
        assert!(k.len() == texts.len() && s.len() == texts.len() && n.len() == texts.len());
        [k, s, n]
    }
}

/// The 130,096 odd addresses of `tools/site-readers`, one a line.
pub fn odd_addresses() -> Vec<String> {
    let f = vb_kit::repo_root().join("tools/site-readers/in.txt");
    std::fs::read_to_string(f).unwrap().lines().map(str::to_owned).collect()
}
