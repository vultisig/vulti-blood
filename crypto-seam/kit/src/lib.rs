//! What the harnesses of modules that call cryptography share, over vb-kit.
//!
//! A module's Blood library calls Rust through `target/crypto/
//! libvulti_crypto.dylib` (seam/crypto.h, built by crypto-seam/build.sh with
//! the test mode). A harness loads that same file, so a device key it makes
//! there is one the Blood library can use by its handle, and a seed it sets is
//! what the library draws from. The reference draws from the same stream
//! ([`draw`]), so both sides make the same bytes; with no seed both draw from
//! the system, and only opening tells whether they agree.
//!
//! * [`Case`]: an operation, its seed and its arguments; a line of a vectors file.
//! * [`Seam`]: who answers it: the reference called directly, through its C
//!   exports, or the Blood library.
//! * [`Module`]: a module's harness, and the tests every one runs.

use rand_core::{TryCryptoRng, TryRng};
use std::cell::RefCell;
use std::convert::Infallible;
use std::path::Path;
use std::sync::Mutex;
use vb_kit::{call_out, repo_root, Lib, Out, Rng, Tally, Trap};
use vulti_crypto::test_mode::Stream;

// ------------------------------------------------------------- randomness

/// What the reference draws from on this thread.
pub enum Draw {
    Seeded(Stream),
    System,
}

thread_local! {
    static DRAW: RefCell<Draw> = const { RefCell::new(Draw::System) };
    /// While `baseline` times: the functions already looked up, by whether they
    /// are Blood's, their module and their operation.
    static TIMED: RefCell<Option<Vec<(bool, String, String, usize)>>> = const { RefCell::new(None) };
}

/// The reference's source: this thread's stream if a case has set one, else
/// the system's.
pub fn draw() -> Source {
    Source
}

pub struct Source;

impl TryRng for Source {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        let mut b = [0; 4];
        self.try_fill_bytes(&mut b)?;
        Ok(u32::from_le_bytes(b))
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        let mut b = [0; 8];
        self.try_fill_bytes(&mut b)?;
        Ok(u64::from_le_bytes(b))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
        DRAW.with(|d| match &mut *d.borrow_mut() {
            Draw::Seeded(s) => s.try_fill_bytes(dst),
            Draw::System => {
                getrandom::fill(dst).expect("the system has random bytes");
                Ok(())
            }
        })
    }
}
impl TryCryptoRng for Source {}

fn seed_reference(seed: &[u8]) {
    DRAW.with(|d| *d.borrow_mut() = if seed.is_empty() { Draw::System } else { Draw::Seeded(Stream::new(seed)) });
}

// ------------------------------------------------------------------ cases

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Arg {
    /// A slice.
    B(Vec<u8>),
    /// A number, or a handle.
    N(u64),
    /// A device key, by its scalar: each side gets the handle of its own.
    Dev([u8; 32]),
    /// The handle of a key of these bytes, for one call: the Blood library only.
    Key([u8; 32]),
}

impl Arg {
    pub fn bytes(&self) -> &[u8] {
        match self {
            Arg::B(b) => b,
            _ => panic!("not a slice"),
        }
    }
    pub fn str(&self) -> Option<&str> {
        std::str::from_utf8(self.bytes()).ok()
    }
    pub fn number(&self) -> u64 {
        match self {
            Arg::N(n) => *n,
            _ => panic!("not a number"),
        }
    }
    /// The scalar of a device key: the reference's own table for a handle.
    pub fn device(&self) -> [u8; 32] {
        match self {
            Arg::Dev(b) => *b,
            Arg::N(h) => REF_DEVICES.lock().unwrap()[*h as usize],
            _ => panic!("not a device key"),
        }
    }
}

/// The device keys the reference's C exports know, by their handle.
static REF_DEVICES: Mutex<Vec<[u8; 32]>> = Mutex::new(Vec::new());

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: String,
    /// What both sides draw their random bytes from; empty for the system.
    pub seed: Vec<u8>,
    pub args: Vec<Arg>,
}

impl Case {
    pub fn new(op: &str, args: Vec<Arg>) -> Case {
        Case { op: op.into(), seed: Vec::new(), args }
    }

    pub fn seeded(op: &str, seed: &[u8], args: Vec<Arg>) -> Case {
        Case { op: op.into(), seed: seed.to_vec(), args }
    }

    /// `op`, the seed, each argument, the answer (`-` for none), with tabs.
    /// Everything in it is made up.
    pub fn line(&self, out: Option<&[u8]>) -> String {
        let mut s = format!("{}\t{}", self.op, ::hex::encode(&self.seed));
        for a in &self.args {
            s += &match a {
                Arg::B(b) => format!("\tb{}", ::hex::encode(b)),
                Arg::N(n) => format!("\tn{n}"),
                Arg::Dev(d) => format!("\td{}", ::hex::encode(d)),
                Arg::Key(_) => panic!("not in a vectors file"),
            };
        }
        s + "\t" + &out.map_or("-".into(), ::hex::encode)
    }

    pub fn from_line(line: &str) -> Option<(Case, Option<Vec<u8>>)> {
        let f: Vec<&str> = line.split('\t').collect();
        let [op, seed, args @ .., out] = f.as_slice() else { return None };
        let args = args
            .iter()
            .map(|a| {
                Some(match a.split_at_checked(1)? {
                    ("b", x) => Arg::B(::hex::decode(x).ok()?),
                    ("n", x) => Arg::N(x.parse().ok()?),
                    ("d", x) => Arg::Dev(::hex::decode(x).ok()?.try_into().ok()?),
                    _ => return None,
                })
            })
            .collect::<Option<_>>()?;
        let out = if *out == "-" { None } else { Some(::hex::decode(out).ok()?) };
        Some((Case { op: op.to_string(), seed: ::hex::decode(seed).ok()?, args }, out))
    }
}

// ------------------------------------------------------- the loaded library

type Words = unsafe extern "C" fn(u64, u64, u64, u64, u64, u64, u64, u64, u64, u64, u64, u64) -> i64;

/// A call of a C function whose parameters are all pointers and 64-bit
/// numbers. In the C calling conventions of arm64 and x86-64 what a caller
/// passes beyond a function's own parameters is not looked at.
///
/// # Safety
/// `f` must be such a function, `w` its arguments.
pub unsafe fn call_words(f: usize, w: &[u64]) -> i64 {
    let mut a = [0u64; 12];
    a[..w.len()].copy_from_slice(w);
    let f: Words = std::mem::transmute(f);
    f(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11])
}

/// The library the Blood libraries call, as they have it loaded.
pub struct Crypto {
    lib: Lib,
    devices: RefCell<Vec<([u8; 32], u64)>>,
}

impl Crypto {
    pub fn path() -> std::path::PathBuf {
        repo_root().join(if cfg!(target_os = "macos") { "target/crypto/libvulti_crypto.dylib" } else { "target/crypto/libvulti_crypto.so" })
    }

    pub fn load() -> Crypto {
        let lib = Lib::load_from("crypto", &Self::path()).unwrap_or_else(|e| panic!("{e}: run crypto-seam/build.sh"));
        Crypto { lib, devices: RefCell::new(Vec::new()) }
    }

    /// `vc_<op>`; an i64, by its header.
    pub fn call(&self, op: &str, w: &[u64]) -> i64 {
        let f = self.lib.addr(op).unwrap_or_else(|| panic!("no {op}"));
        unsafe { call_words(f, w) }
    }

    pub fn seed(&self, seed: &[u8]) {
        assert_eq!(self.call("vc_test_seed", &[seed.as_ptr() as u64, seed.len() as u64]), 0);
    }

    /// The handle of a device key, one for each scalar, kept.
    pub fn device(&self, scalar: &[u8; 32]) -> u64 {
        if let Some((_, h)) = self.devices.borrow().iter().find(|(s, _)| s == scalar) {
            return *h;
        }
        let h = self.call("vc_test_device", &[scalar.as_ptr() as u64, 32]);
        assert!(h > 0, "no device key: {h}");
        self.devices.borrow_mut().push((*scalar, h as u64));
        h as u64
    }

    pub fn key(&self, bytes: &[u8; 32]) -> u64 {
        let h = self.call("vc_test_secret", &[0, bytes.as_ptr() as u64, 32]);
        assert!(h > 0, "no key: {h}");
        h as u64
    }

    pub fn release(&self, h: u64) -> i64 {
        self.call("vc_release", &[h])
    }
}

impl Drop for Crypto {
    fn drop(&mut self) {
        for (_, h) in self.devices.take() {
            self.release(h);
        }
    }
}

// ------------------------------------------------------------------ seams

pub type Reference = fn(&str, &[Arg]) -> Option<Vec<u8>>;

/// Who answers a call.
#[allow(clippy::large_enum_variant)] // One or two exist at a time.
pub enum Seam {
    /// vulti-core, called directly.
    Direct(Reference),
    /// The same through the C functions this harness exports.
    RefC(&'static [(&'static str, usize)]),
    Blood { lib: Lib, crypto: Crypto },
}

impl Seam {
    pub fn blood(module: &str) -> Option<Seam> {
        let lib = Lib::load_or_skip(module)?;
        assert!(lib.reports_traps(), "the library does not report traps");
        Some(Seam::Blood { lib, crypto: Crypto::load() })
    }

    fn mark(&self) -> u64 {
        match self {
            Seam::Blood { crypto, .. } => crypto.call("vc_mark", &[]) as u64,
            _ => 0,
        }
    }

    pub fn seed(&self, seed: &[u8]) {
        match self {
            Seam::Blood { crypto, .. } => crypto.seed(seed),
            _ => seed_reference(seed),
        }
    }

    /// `vb_<module>_<op>` with these arguments. `keeps`: how many handles the
    /// call gives its caller; the Blood library may leave no other behind.
    pub fn call(&self, module: &str, op: &str, args: &[Arg], keeps: i64) -> Option<Vec<u8>> {
        let mut w = Vec::new();
        let mut keys = Vec::new();
        for a in args {
            match (a, self) {
                (Arg::Key(k), Seam::Blood { crypto, .. }) => {
                    keys.push(crypto.key(k));
                    w.extend(keys.last());
                }
                (Arg::Key(_), Seam::Direct(_)) => {}
                (Arg::Key(_), _) => panic!("the reference has no such handle"),
                (Arg::B(b), _) => w.extend([b.as_ptr() as u64, b.len() as u64]),
                (Arg::N(n), _) => w.push(*n),
                (Arg::Dev(d), Seam::Blood { crypto, .. }) => w.push(crypto.device(d)),
                (Arg::Dev(d), _) => {
                    let mut all = REF_DEVICES.lock().unwrap();
                    let at = all.iter().position(|x| x == d).unwrap_or_else(|| {
                        all.push(*d);
                        all.len() - 1
                    });
                    w.push(at as u64);
                }
            }
        }
        let run = |f: usize, w: &[u64], out: *mut u8, cap: usize| {
            let all = [w, &[out as u64, cap as u64]].concat();
            unsafe { call_words(f, &all) as i32 }
        };
        if TIMED.with_borrow(|t| t.is_some()) {
            return self.call_timed(module, op, &w, keys);
        }
        let name = format!("vb_{module}_{op}");
        let out = match self {
            Seam::Direct(f) => return f(op, args),
            Seam::RefC(all) => {
                let f = all.iter().find(|(n, _)| *n == name).unwrap_or_else(|| panic!("no {name}")).1;
                call_out(|o, cap| run(f, &w, o, cap))
            }
            Seam::Blood { lib, crypto } => {
                let f = lib.addr(&name).unwrap_or_else(|| panic!("no {name}"));
                let mark = crypto.call("vc_mark", &[]) as u64;
                let out = lib.call(|o, cap| run(f, &w, o, cap));
                // What this thread made since, so tests can run together.
                let given = matches!(&out, Out::Bytes(b) if b[0] == 0) as i64 * keeps;
                if given == 0 && !out.is_trap() {
                    assert_eq!(crypto.call("vc_release_since", &[mark]), 0, "{name} kept a handle");
                }
                if out.is_trap() {
                    crypto.call("vc_release_since", &[mark]);
                }
                keys.into_iter().for_each(|k| assert_eq!(crypto.release(k), 0));
                out
            }
        };
        out.into_bytes()
    }

    /// `call` while a clock runs: nothing on one side that the other has not,
    /// but for the look at the trap. The handles are looked at once a run.
    fn call_timed(&self, module: &str, op: &str, w: &[u64], keys: Vec<u64>) -> Option<Vec<u8>> {
        let blood = matches!(self, Seam::Blood { .. });
        let f = TIMED.with_borrow_mut(|t| {
            let t = t.as_mut().unwrap();
            if let Some(x) = t.iter().find(|x| x.0 == blood && x.2 == op && x.1 == module) {
                return x.3;
            }
            let name = format!("vb_{module}_{op}");
            let f = match self {
                Seam::Direct(_) => panic!("timed through its C exports"),
                Seam::RefC(all) => all.iter().find(|(n, _)| *n == name).map(|x| x.1),
                Seam::Blood { lib, .. } => lib.addr(&name),
            }
            .unwrap_or_else(|| panic!("no {name}"));
            t.push((blood, module.to_owned(), op.to_owned(), f));
            f
        });
        let mut a = [0u64; 12];
        a[..w.len()].copy_from_slice(w);
        let run = |out: *mut u8, cap: usize| {
            (a[w.len()], a[w.len() + 1]) = (out as u64, cap as u64);
            unsafe { call_words(f, &a) as i32 }
        };
        let out = match self {
            Seam::Blood { lib, crypto } => {
                let out = lib.call(run);
                keys.into_iter().for_each(|k| assert_eq!(crypto.release(k), 0));
                out
            }
            _ => call_out(run),
        };
        out.into_bytes()
    }

    pub fn take_trap(&self) -> Option<Trap> {
        match self {
            Seam::Blood { lib, .. } => lib.take_trap(),
            _ => None,
        }
    }
}

/// One of the reference's C exports: `export!(reference, vb_m_op = "op"; b
/// text text_len, n at,);`, a slice (`b`) or a number or handle (`n`) each.
#[macro_export]
macro_rules! export {
    (@ $f:path, $name:ident, $op:literal, [$($p:tt)*], [$($a:tt)*];) => {
        #[unsafe(no_mangle)]
        #[allow(clippy::missing_safety_doc)] // The module's header says it for all.
        pub unsafe extern "C" fn $name($($p)* out: *mut u8, out_cap: usize) -> i32 {
            vb_kit::write_out($f($op, &[$($a)*]).as_deref(), out, out_cap)
        }
    };
    (@ $f:path, $name:ident, $op:literal, [$($p:tt)*], [$($a:tt)*]; n $x:ident, $($rest:tt)*) => {
        $crate::export!(@ $f, $name, $op, [$($p)* $x: u64,], [$($a)* $crate::Arg::N($x),]; $($rest)*);
    };
    (@ $f:path, $name:ident, $op:literal, [$($p:tt)*], [$($a:tt)*]; b $x:ident $l:ident, $($rest:tt)*) => {
        $crate::export!(@ $f, $name, $op, [$($p)* $x: *const u8, $l: usize,], [$($a)* match vb_kit::slice($x, $l) {
            Some(s) => $crate::Arg::B(s.to_vec()),
            None => return vb_kit::VB_NONE,
        },]; $($rest)*);
    };
    ($f:path, $name:ident = $op:literal; $($rest:tt)*) => {
        $crate::export!(@ $f, $name, $op, [], []; $($rest)*);
    };
}

/// The table of a harness's exports, for [`Seam::RefC`].
#[macro_export]
macro_rules! table {
    ($($name:ident),* $(,)?) => {
        pub fn exports() -> &'static [(&'static str, usize)] {
            static ALL: std::sync::OnceLock<Vec<(&'static str, usize)>> = std::sync::OnceLock::new();
            ALL.get_or_init(|| vec![$((stringify!($name), $name as *const () as usize)),*])
        }
    };
}

/// The `hex` crate the reference uses, for a harness that has it not.
pub fn hex(b: &[u8]) -> String {
    ::hex::encode(b)
}

// ------------------------------------------------------------ small calls

/// What takes less than a call from here does: `vbb_<module>(what, text, times)`
/// of a benchmark library (crypto-seam/bench-small.sh), which goes round the
/// operation inside and gives a number made of all its answers, beside the same
/// loop in Rust. The two numbers have to be the same.
#[allow(clippy::type_complexity)]
pub fn small(module: &str, cases: &[(&str, u64, Vec<u8>, &dyn Fn(&[u8]) -> u64)]) {
    let path = std::env::var("VB_SMALL_LIB").expect("run by crypto-seam/bench-small.sh");
    let _crypto = Crypto::load();
    let lib = Lib::load_from(module, Path::new(&path)).unwrap_or_else(|e| panic!("{e}"));
    let f = lib.addr(&format!("vbb_{module}")).expect("the loop");
    println!("nanoseconds a call, median (fastest) of 61 runs, the two in turn\n");
    println!("| case | Rust | Blood | ratio of medians (of fastest) |\n|---|---|---|---|");
    for (name, what, input, rust) in cases {
        let blood = |n: u64| unsafe { call_words(f, &[*what, input.as_ptr() as u64, input.len() as u64, n]) as u64 };
        let input = std::hint::black_box(&input[..]);
        let reference = |n: u64| (0..n).fold(0u64, |s, _| s.wrapping_add(rust(std::hint::black_box(input))));
        assert_eq!(blood(3), reference(3), "{name}: a different answer");
        let clock = |f: &dyn Fn(u64) -> u64, n: u64| {
            let t = std::time::Instant::now();
            std::hint::black_box(f(n));
            t.elapsed().as_nanos() as f64 / n as f64
        };
        let n = (1e6 / clock(&reference, 2000)).clamp(20.0, 1e6) as u64;
        let mut t: Vec<(f64, f64)> = (0..61).map(|_| (clock(&reference, n), clock(&blood, n))).collect();
        t.sort_by(|a, b| a.0.total_cmp(&b.0));
        let (rm, rf) = (t[30].0, t[0].0);
        t.sort_by(|a, b| a.1.total_cmp(&b.1));
        let (bm, bf) = (t[30].1, t[0].1);
        println!("| {name} | {rm:.0} ({rf:.0}) | {bm:.0} ({bf:.0}) | {:.2} ({:.2}) |", bm / rm, bf / rf);
    }
    assert!(lib.last_trap().is_none(), "a trap");
}

// ---------------------------------------------------------------- modules

pub struct Module {
    pub name: &'static str,
    pub reference: Reference,
    pub exports: fn() -> &'static [(&'static str, usize)],
    /// A case answered by a seam: one call, or several that belong together.
    pub run: fn(&Seam, &Case) -> Option<Vec<u8>>,
    /// The cases of the vectors file.
    pub cases: fn() -> Vec<Case>,
    pub random: fn(&mut Rng) -> Case,
}

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().expect(name))
}

impl Module {
    pub fn answer(&self, seam: &Seam, c: &Case) -> Option<Vec<u8>> {
        seam.seed(&c.seed);
        let out = (self.run)(seam, c);
        seam.seed(&[]);
        out
    }

    pub fn direct(&self) -> Seam {
        Seam::Direct(self.reference)
    }

    pub fn ref_c(&self) -> Seam {
        Seam::RefC((self.exports)())
    }

    pub fn blood(&self) -> Option<Seam> {
        Seam::blood(self.name)
    }

    fn file(&self) -> std::path::PathBuf {
        repo_root().join("vectors").join(format!("{}.tsv", self.name))
    }

    /// The `vectors` binary: the reference's answers.
    pub fn write_vectors(&self) {
        let mut count = std::collections::BTreeMap::<String, [usize; 2]>::new();
        let mut text = String::new();
        for c in (self.cases)() {
            let out = self.answer(&self.direct(), &c);
            let n = count.entry(c.op.clone()).or_default();
            n[0] += 1;
            // An answer of one byte that is not 0 is an error's.
            n[1] += out.as_ref().is_none_or(|o| o.len() == 1 && o[0] != 0) as usize;
            text += &(c.line(out.as_deref()) + "\n");
        }
        std::fs::write(self.file(), &text).expect("written");
        println!("{}: {} cases, {} bytes", self.file().display(), text.lines().count(), text.len());
        for (op, [n, bad]) in count {
            println!("  {op}: {n}, {bad} refused");
        }
    }

    /// The vectors file is the generator's, and all three give its answers.
    pub fn check_vectors(&self) {
        let text = std::fs::read_to_string(self.file()).unwrap();
        let all: Vec<_> = text.lines().map(|l| Case::from_line(l).expect("a vectors line")).collect();
        let now = (self.cases)();
        assert!(all.iter().map(|c| &c.0).eq(now.iter()), "{} is stale: run the vectors binary", self.file().display());
        let mut seams = vec![("Rust, called directly", self.direct()), ("Rust, through its C exports", self.ref_c())];
        seams.extend(self.blood().map(|b| ("Blood", b)));
        for (who, seam) in &seams {
            let mut t = Tally::new();
            for (i, (c, want)) in all.iter().enumerate() {
                let got = self.answer(seam, c);
                t.case(&c.op, i, want.as_deref(), got.as_deref(), seam.take_trap().as_ref());
            }
            println!("vectors, {}, {who}: {} cases\n{}", self.name, t.cases(), t.report());
            t.assert_clean();
        }
    }

    /// VB_DIFF_CASES (5,000) random cases from VB_DIFF_SEED (1), all seeded.
    pub fn check_random(&self) {
        let Some(blood) = self.blood() else { return };
        let (n, seed) = (env("VB_DIFF_CASES", 5000), env("VB_DIFF_SEED", 1));
        let mut r = Rng::new(seed);
        let mut t = Tally::new();
        let mut refused = 0;
        let rust = self.direct();
        for i in 0..n as usize {
            let c = (self.random)(&mut r);
            assert!(!c.seed.is_empty(), "a case that cannot be repeated");
            let want = self.answer(&rust, &c);
            refused += want.as_ref().is_none_or(|o| o.len() == 1 && o[0] != 0) as usize;
            let got = self.answer(&blood, &c);
            t.case(&c.op, i, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
        }
        println!("differential, {}, seed {seed}: {n} cases ({refused} refused)\n{}", self.name, t.report());
        t.assert_clean();
    }

    /// Too little room is said so at every size below the answer's, writes
    /// nothing and keeps no handle; the exact size is enough. `most`: ops
    /// that ask for room for the longest answer there can be.
    pub fn check_room(&self, cases: &[Case], most: &[&str]) {
        let Some(Seam::Blood { lib, crypto }) = self.blood() else { return };
        lib.enter_thread();
        for c in cases {
            let want = self.answer(&self.blood().unwrap(), c).unwrap();
            let f = lib.addr(&format!("vb_{}_{}", self.name, c.op)).unwrap();
            let mut w = Vec::new();
            for a in &c.args {
                match a {
                    Arg::B(b) => w.extend([b.as_ptr() as u64, b.len() as u64]),
                    Arg::N(n) => w.push(*n),
                    Arg::Dev(d) => w.push(crypto.device(d)),
                    Arg::Key(k) => w.push(crypto.key(k)),
                }
            }
            let mut out = vec![0xAAu8; want.len()];
            let mut at = |cap: usize| {
                crypto.seed(&c.seed);
                let mark = crypto.call("vc_mark", &[]) as u64;
                let r = unsafe { call_words(f, &[&w[..], &[out.as_mut_ptr() as u64, cap as u64]].concat()) as i32 };
                assert!(lib.last_trap().is_none(), "{}: trapped with room for {cap}", c.op);
                crypto.seed(&[]);
                assert_eq!(crypto.call("vc_release_since", &[mark]), 0, "{}", c.op);
                (r, out.clone())
            };
            let step = (want.len() / 40).max(1);
            for cap in (0..want.len()).step_by(step).chain([want.len() - 1]) {
                let (r, out) = at(cap);
                assert_eq!(r, vb_kit::VB_TOO_SMALL, "{}: {cap} of {}", c.op, want.len());
                assert!(out.iter().all(|&b| b == 0xAA), "{}: written to", c.op);
            }
            if !most.contains(&c.op.as_str()) {
                let (r, out) = at(want.len());
                assert_eq!((r as usize, out), (want.len(), want), "{}", c.op);
            }
        }
    }

    /// Timings through the C seam, for the `baseline` binary. Both sides are
    /// called alike, but a call has some 0.1 us of the harness's own around it:
    /// what is shorter than that is timed by a loop inside a library of its own
    /// ([`small`]).
    pub fn baseline(&self, cases: &[(&str, usize, Case)]) {
        const RUNS: usize = 60;
        if vb_kit::debug_build() {
            println!("a debug build: these timings mean nothing");
        }
        let (rust, blood) = (self.ref_c(), self.blood());
        println!("microseconds a call, median (fastest) of {RUNS} runs\n");
        println!("| case | calls a run | Rust | Blood | ratio of medians (of fastest) |\n|---|---|---|---|---|");
        for (name, calls, c) in cases {
            // Twice: the reference draws its random bytes before it finds too
            // little room, so the call that makes the buffer grow answers with
            // later ones. The buffer then stays as large for both.
            let seeded = Case { seed: vec![1], ..c.clone() };
            self.answer(&rust, &seeded);
            let want = self.answer(&rust, &seeded);
            if let Some(b) = &blood {
                assert!(want.is_some() && self.answer(b, &seeded) == want, "{name}: a different answer");
            }
            let clock = |s: &Seam| {
                let t = std::time::Instant::now();
                for _ in 0..*calls {
                    std::hint::black_box((self.run)(s, c));
                }
                t.elapsed().as_nanos() as f64 / *calls as f64 / 1000.0
            };
            TIMED.set(Some(Vec::new()));
            let mark = blood.as_ref().map(|b| b.mark());
            // In turn, so that a machine that changes its speed does so for both.
            let mut t: [Vec<f64>; 2] = Default::default();
            for i in 0..5 + RUNS {
                let r = clock(&rust);
                let b = blood.as_ref().map_or(f64::NAN, clock);
                if i >= 5 {
                    t[0].push(r);
                    t[1].push(b);
                }
            }
            TIMED.set(None);
            if let (Some(Seam::Blood { crypto, .. }), Some(m)) = (&blood, mark) {
                assert_eq!(crypto.call("vc_release_since", &[m]), 0, "{name} kept a handle");
            }
            t.iter_mut().for_each(|v| v.sort_by(f64::total_cmp));
            let [(rm, rf), (bm, bf)] = [0, 1].map(|i| (t[i][RUNS / 2], t[i][0]));
            if blood.is_none() {
                println!("| {name} | {calls} | {rm:.2} ({rf:.2}) | not built | |");
            } else {
                println!("| {name} | {calls} | {rm:.2} ({rf:.2}) | {bm:.2} ({bf:.2}) | {:.2} ({:.2}) |", bm / rm, bf / rf);
            }
        }
    }

    /// Whether a call of the Blood library leaves a secret in the process's
    /// memory, Rust's side of the seam included: `wipe.c`, a program of its
    /// own for each. A secret is a name and its bytes, or where in the output
    /// it stands (`Secret::Out`). Gives what is left off the stack.
    pub fn leaks(&self, out: &Path, what: &str, c: &Case, secrets: &[(&str, Secret)]) -> Vec<String> {
        let source = repo_root().join("crypto-seam/kit/wipe.c");
        let dir = out.join(format!("{}-{what}", self.name));
        std::fs::create_dir_all(&dir).unwrap();
        let Some((program, lib)) = vb_kit::wipe_program(self.name, &source, &[], &dir) else { return Vec::new() };
        let masked = |b: &[u8]| ::hex::encode(b.iter().map(|x| x ^ 0x55).collect::<Vec<_>>());
        let run = |mode: &str| {
            let mut p = std::process::Command::new(&program);
            p.arg(&lib).arg(Crypto::path()).arg(format!("vb_{}_{}", self.name, c.op)).arg(mode).arg(::hex::encode(&c.seed));
            for a in &c.args {
                p.arg(match a {
                    Arg::B(b) => format!("b{}", masked(b)),
                    Arg::N(n) => format!("n{n}"),
                    Arg::Dev(d) => format!("d{}", masked(d)),
                    Arg::Key(k) => format!("t{}", masked(k)),
                });
            }
            p.arg("--");
            for (name, s) in secrets {
                p.arg(name).arg(match s {
                    Secret::Known(b) => format!("k{}", masked(b)),
                    Secret::Out(at, n) => format!("o{at}:{n}"),
                    Secret::HexOut(at, n) => format!("h{at}:{n}"),
                });
            }
            let ran = p.output().unwrap();
            assert!(ran.status.success(), "{what}: {:?}", ran.status);
            let text = String::from_utf8(ran.stdout).unwrap();
            let words: Vec<String> = text.split_whitespace().map(str::to_owned).collect();
            let result: i64 = words[0].parse().unwrap();
            let found: Vec<(String, i64, i64)> =
                words[1..].chunks(3).map(|w| (w[0].clone(), w[1].parse().unwrap(), w[2].parse().unwrap())).collect();
            (result, found)
        };
        let (_, planted) = run("control");
        assert!(planted.iter().all(|(_, heap, _)| *heap >= 1), "{what}: a planted copy is not found: {planted:?}");
        let (result, found) = run("call");
        let want = self.answer(&self.blood().unwrap(), c).map_or(-1, |o| o.len() as i64);
        assert_eq!(result, want, "{what}: another result");
        assert_eq!(found.len(), secrets.len());
        println!("wipe, {}, {what}: result {result}; secret, places off the stack, on it: {found:?}", self.name);
        found.into_iter().filter(|(_, heap, _)| *heap > 0).map(|(name, heap, _)| format!("{what}, {name}: {heap} places")).collect()
    }
}

pub enum Secret {
    Known(Vec<u8>),
    /// From the output, this many bytes at this place.
    Out(usize, usize),
    /// The bytes that hex digits in the output stand for.
    HexOut(usize, usize),
}

/// A text of letters no other thing in memory has.
pub fn secret(n: usize, seed: u64) -> String {
    let mut r = Rng::new(seed ^ 0x5EC2E7);
    (0..n).map(|_| *r.pick(b"ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789") as char).collect()
}
