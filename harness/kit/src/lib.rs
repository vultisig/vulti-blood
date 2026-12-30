//! Shared pieces of every module's harness crate (see PORTING.md, "The
//! harness crate"). No dependencies.
//!
//! * [`Lib`]: a Blood library loaded at run time, its symbols, its traps.
//! * [`call_out`], [`write_out`], [`slice`]: the two ends of a seam call
//!   (`int32_t vb_m_op(<inputs>, uint8_t *out, size_t out_cap)`).
//! * [`Frame`], [`Reader`]: the seam's framing of structured data.
//! * [`Rng`]: the deterministic generator (splitmix64).
//! * [`Tally`]: what a comparison with the reference found.
//! * [`time`], [`fmt_ms`]: timings for a module's `baseline` binary.
//! * [`float_diff`]: how far two float results are apart.
//!
//! A module's Blood seam, typically:
//!
//! ```ignore
//! type OpFn = unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32;
//! let lib = vb_kit::Lib::load_or_skip("idscan")?;          // panics when not built
//! let op: OpFn = unsafe { lib.sym("vb_idscan_op") }.unwrap();
//! let out = lib.call(|out, cap| unsafe { op(a.as_ptr(), a.len(), n, out, cap) });
//! tally.case("op", i, want.as_deref(), out.bytes(), lib.take_trap().as_ref());
//! ```
//!
//! `Lib` is for one thread (its trap record is the thread's): a second
//! thread loads its own with `Lib::load`, which gives the same library.

pub mod speed;

use std::cell::{Cell, RefCell};
use std::collections::BTreeMap;
use std::ffi::{c_char, c_int, c_void, CStr, CString};
use std::path::{Path, PathBuf};
use std::time::Instant;

/// A seam function's result for "no result": invalid input, or the
/// operation's own "none".
pub const VB_NONE: i32 = -1;
/// A seam function's result for "`out` is too small"; nothing was written.
pub const VB_TOO_SMALL: i32 = -2;

/// The repo's root (the folder with `PORTING.md`).
pub fn repo_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .and_then(Path::parent)
        .expect("harness/kit is two folders below the root")
        .to_path_buf()
}

// ------------------------------------------------------------ the library

extern "C" {
    fn dlopen(path: *const c_char, mode: c_int) -> *mut c_void;
    fn dlsym(handle: *mut c_void, name: *const c_char) -> *mut c_void;
    fn dlerror() -> *const c_char;
}

const RTLD_NOW: c_int = 2;
#[cfg(any(target_os = "macos", target_os = "ios"))]
const RTLD_LOCAL: c_int = 4;
#[cfg(not(any(target_os = "macos", target_os = "ios")))]
const RTLD_LOCAL: c_int = 0;

#[cfg(target_os = "macos")]
const LIB_EXT: &str = "dylib";
#[cfg(not(target_os = "macos"))]
const LIB_EXT: &str = "so";

type CodeFn = unsafe extern "C" fn() -> i32;
type MsgFn = unsafe extern "C" fn() -> *const c_char;
type LeaveFn = unsafe extern "C" fn();

/// A call that trapped inside a Blood library.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Trap {
    /// `blood_last_trap_code()`, never 0.
    pub code: i32,
    /// `blood_last_trap_msg()`, empty when the library has none.
    pub msg: String,
}

impl std::fmt::Display for Trap {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        if self.msg.is_empty() {
            write!(f, "trap {}", self.code)
        } else {
            write!(f, "trap {} ({})", self.code, self.msg)
        }
    }
}

/// A module's Blood library (`target/blood/libvb_<module>.dylib`), loaded
/// with `dlopen`, not linked: a harness crate exports the same `vb_m_*`
/// symbols itself (the Rust reference), and a linked library's would
/// collide with them. `RTLD_LOCAL` keeps the library's symbols out of the
/// process's namespace; each is looked up in the library's own handle.
///
/// Traps. A Blood export that traps returns zero. After every call the
/// library's `blood_last_trap_code()` is read on the same thread
/// ([`Lib::call`] does it; after a raw call through a [`Lib::sym`]
/// pointer, read [`Lib::last_trap`] yourself). As Blood 0.0.22 behaves
/// (tests/lib.rs): the record is per thread, an export call clears it on
/// entry and sets it when it traps, and reading it does not clear it. So
/// it tells of the last call on this thread only, and a call that follows
/// a trapped one is not blamed for it.
///
/// The library is never unloaded: threads that entered its runtime leave
/// it when they end, which can be after this value is dropped.
pub struct Lib {
    module: String,
    path: PathBuf,
    handle: *mut c_void,
    trap_code: Option<CodeFn>,
    trap_msg: Option<MsgFn>,
    thread_enter: Option<CodeFn>,
    thread_leave: Option<LeaveFn>,
    /// The trap of the last [`Lib::call`] that had one, until taken.
    trap: RefCell<Option<Trap>>,
    traps: Cell<u64>,
}

/// Leaves a library's runtime when the thread that entered it ends.
struct Entered {
    handle: usize,
    leave: Option<LeaveFn>,
}

impl Drop for Entered {
    fn drop(&mut self) {
        if let Some(leave) = self.leave {
            // Never unloaded, so the pointer is still good here.
            unsafe { leave() }
        }
    }
}

thread_local! {
    /// The libraries whose runtime this thread has entered.
    static ENTERED: RefCell<Vec<Entered>> = const { RefCell::new(Vec::new()) };
}

fn last_dl_error() -> String {
    let e = unsafe { dlerror() };
    if e.is_null() {
        "no error text".into()
    } else {
        unsafe { CStr::from_ptr(e) }.to_string_lossy().into_owned()
    }
}

unsafe fn raw_sym(handle: *mut c_void, name: &str) -> Option<*mut c_void> {
    let c = CString::new(name).ok()?;
    let p = dlsym(handle, c.as_ptr());
    (!p.is_null()).then_some(p)
}

impl Lib {
    /// Where module `m`'s library is looked for: the environment variable
    /// `VB_BLOOD_LIB_M` (the module's name in upper case), else
    /// `target/blood/libvb_m.dylib` at the repo root (`.so` off macOS).
    pub fn path(module: &str) -> PathBuf {
        let var = format!("VB_BLOOD_LIB_{}", module.to_uppercase());
        match std::env::var_os(&var) {
            Some(p) if !p.is_empty() => PathBuf::from(p),
            _ => repo_root()
                .join("target/blood")
                .join(format!("libvb_{module}.{LIB_EXT}")),
        }
    }

    /// Whether the library file is there at all.
    pub fn built(module: &str) -> bool {
        Self::path(module).is_file()
    }

    /// Loads module `m`'s library from [`Lib::path`].
    pub fn load(module: &str) -> Result<Lib, String> {
        Self::load_from(module, &Self::path(module))
    }

    /// Loads a library from a path of the caller's.
    pub fn load_from(module: &str, path: &Path) -> Result<Lib, String> {
        if !path.is_file() {
            return Err(format!("{}: no such file", path.display()));
        }
        let c = CString::new(path.to_string_lossy().as_bytes())
            .map_err(|_| format!("{}: a NUL in the path", path.display()))?;
        let handle = unsafe { dlopen(c.as_ptr(), RTLD_NOW | RTLD_LOCAL) };
        if handle.is_null() {
            return Err(format!("{}: {}", path.display(), last_dl_error()));
        }
        unsafe {
            Ok(Lib {
                module: module.to_string(),
                path: path.to_path_buf(),
                handle,
                trap_code: raw_sym(handle, "blood_last_trap_code")
                    .map(|p| std::mem::transmute::<*mut c_void, CodeFn>(p)),
                trap_msg: raw_sym(handle, "blood_last_trap_msg")
                    .map(|p| std::mem::transmute::<*mut c_void, MsgFn>(p)),
                thread_enter: raw_sym(handle, "blood_thread_enter")
                    .map(|p| std::mem::transmute::<*mut c_void, CodeFn>(p)),
                thread_leave: raw_sym(handle, "blood_thread_leave")
                    .map(|p| std::mem::transmute::<*mut c_void, LeaveFn>(p)),
                trap: RefCell::new(None),
                traps: Cell::new(0),
            })
        }
    }

    /// The library. Not built, or built and not to be loaded, is a panic on
    /// every platform: a harness that did not run the Blood side has checked
    /// nothing, and must not pass. (It used to give `None` unless
    /// `VB_REQUIRE_BLOOD=1`, and looked for another file name than the build
    /// script wrote off macOS, so whole runs passed with nothing checked. It
    /// is never `None` now; the `Option` and the name are kept for the many
    /// callers.)
    pub fn load_or_skip(module: &str) -> Option<Lib> {
        let path = Self::path(module);
        assert!(
            path.is_file(),
            "Blood library for {module} not built ({}): run scripts/build-blood.sh {module}",
            path.display()
        );
        Some(Self::load_from(module, &path).unwrap_or_else(|e| panic!("Blood library for {module}: {e}")))
    }

    pub fn module(&self) -> &str {
        &self.module
    }

    pub fn lib_path(&self) -> &Path {
        &self.path
    }

    /// The symbol `name` in this library (and only this library), as a
    /// function pointer of the caller's type:
    /// `let f: unsafe extern "C" fn(u64) -> i32 = unsafe { lib.sym("vb_m_op") }?;`
    ///
    /// # Safety
    /// `T` must be the `extern "C"` function pointer type the symbol
    /// really has. `T` must be pointer-sized (checked).
    pub unsafe fn sym<T: Copy>(&self, name: &str) -> Result<T, String> {
        assert_eq!(
            std::mem::size_of::<T>(),
            std::mem::size_of::<*mut c_void>(),
            "Lib::sym: T must be a function pointer type"
        );
        let p = raw_sym(self.handle, name)
            .ok_or_else(|| format!("{}: no symbol {name}", self.path.display()))?;
        Ok(std::mem::transmute_copy::<*mut c_void, T>(&p))
    }

    /// The symbol's address, to check it is the library's own and not the
    /// harness crate's export under the same name
    /// (`lib.addr("vb_m_op") != Some(vb_m_op as usize)`).
    pub fn addr(&self, name: &str) -> Option<usize> {
        unsafe { raw_sym(self.handle, name) }.map(|p| p as usize)
    }

    /// Whether the library says when a call trapped. Without it a trap
    /// cannot be told from a result.
    pub fn reports_traps(&self) -> bool {
        self.trap_code.is_some()
    }

    /// Enters the library's runtime on this thread, once; it is left when
    /// the thread ends. [`Lib::call`] does this itself: call it only
    /// before a raw call through a [`Lib::sym`] pointer. A library with no
    /// `blood_thread_enter` needs nothing. (Blood 0.0.22's generated
    /// header says a foreign thread "registers its exit hook" with it;
    /// calls also work on a thread that never entered.)
    pub fn enter_thread(&self) {
        let Some(enter) = self.thread_enter else {
            return;
        };
        let key = self.handle as usize;
        ENTERED.with(|e| {
            let mut e = e.borrow_mut();
            if e.iter().any(|x| x.handle == key) {
                return;
            }
            let r = unsafe { enter() };
            assert!(r == 0, "blood_thread_enter() returned {r}");
            e.push(Entered {
                handle: key,
                leave: self.thread_leave,
            });
        });
    }

    /// The library's trap record on this thread right now: the trap of
    /// the last export call on this thread, `None` when it did not trap.
    /// Reading does not clear it. For raw calls through a [`Lib::sym`]
    /// pointer; [`Lib::call`] reads it itself.
    pub fn last_trap(&self) -> Option<Trap> {
        let code = unsafe { (self.trap_code?)() };
        if code == 0 {
            return None;
        }
        let msg = self
            .trap_msg
            .map(|f| unsafe { f() })
            .filter(|p| !p.is_null())
            .map(|p| unsafe { CStr::from_ptr(p) }.to_string_lossy().into_owned())
            .unwrap_or_default();
        Some(Trap { code, msg })
    }

    /// The trap of the last [`Lib::call`] that trapped, once: `None`
    /// when no call has trapped since the last take.
    pub fn take_trap(&self) -> Option<Trap> {
        self.trap.borrow_mut().take()
    }

    /// Calls through [`Lib::call`] that trapped since the library was
    /// loaded.
    pub fn traps(&self) -> u64 {
        self.traps.get()
    }

    /// One seam call into this library: enters the runtime on this thread
    /// if it has not, runs `f` with the output buffer as [`call_out`]
    /// does, and reads the trap record after every attempt. A call that
    /// trapped is [`Out::Trapped0`] whatever it returned, and its trap is
    /// kept for [`Lib::take_trap`].
    pub fn call(&self, mut f: impl FnMut(*mut u8, usize) -> i32) -> Out {
        self.enter_thread();
        let mut trapped = false;
        let out = call_out(|p, cap| {
            if trapped {
                return 0;
            }
            let n = f(p, cap);
            if let Some(t) = self.last_trap() {
                self.traps.set(self.traps.get() + 1);
                *self.trap.borrow_mut() = Some(t);
                trapped = true;
                return 0;
            }
            n
        });
        if trapped {
            Out::Trapped0
        } else {
            out
        }
    }
}

// ------------------------------------------------------------ wipe checks

/// Builds a module's memory check, a C program that loads the Blood library
/// itself and looks through its own memory (`harness/kit/wipe/vb_scan.h` is
/// on its include path). Gives the program and the library's path, which
/// honours `VB_BLOOD_LIB_M` as [`Lib::path`] does. Never `None`
/// ([`Lib::load_or_skip`]). `args` are the compiler's further arguments: more
/// sources, a library to link.
pub fn wipe_program(module: &str, source: &Path, args: &[&std::ffi::OsStr], out: &Path) -> Option<(PathBuf, PathBuf)> {
    let lib = Lib::load_or_skip(module)?.lib_path().to_path_buf();
    let program = out.join(format!("wipe-{module}"));
    let status = std::process::Command::new("cc")
        .args(["-Wall", "-O1"])
        // vb_scan.h's Linux side needs what glibc keeps behind it.
        .args(if cfg!(target_os = "linux") { &["-D_GNU_SOURCE"][..] } else { &[] })
        .arg("-I")
        .arg(repo_root().join("harness/kit/wipe"))
        .arg("-o")
        .arg(&program)
        .arg(source)
        .args(args)
        .args(if cfg!(target_os = "linux") { &["-ldl", "-lpthread", "-lm"][..] } else { &[] })
        .status()
        .expect("cc runs");
    assert!(status.success(), "{} does not build", source.display());
    Some((program, lib))
}

/// One call that reads a secret out of JSON, for [`escaped_leaks`].
pub struct EscapedCall<'a> {
    /// The function's symbol, `vb_m_op`.
    pub symbol: &'a str,
    /// What it takes: one of `harness/kit/wipe/escaped.c`'s `shape`s.
    pub shape: &'a str,
    /// The JSON; each `@` stands for the secret.
    pub json: &'a str,
    /// Whether every escape must give a result, so that it is sure the JSON
    /// was read. (A code with a line break in it has none.)
    pub answers: bool,
}

/// The escapes `harness/kit/wipe/escaped.c` writes a secret with: each kind
/// JSON has, a surrogate pair, every letter as `\uXXXX`, and a quote after each
/// (so that what is written again is longer than it was).
pub const ESCAPES: [&str; 14] = [
    "newline", "tab", "return", "backspace", "formfeed", "quote", "backslash", "slash", "letter", "two_bytes",
    "three_bytes", "pair", "every", "between",
];

/// Whether module `m`'s Blood library leaves a secret in memory that is
/// written with an escape in the JSON it reads: each call with each of
/// [`ESCAPES`], the secret short enough to lie in a `str` itself (16 letters
/// and the escape, under 24 bytes) and long (60 letters). Gives a line for
/// each that is left off the stack; never `None` ([`Lib::load_or_skip`]).
/// Panics when a call traps, gives no result where it `answers`, or when a copy left on purpose is not
/// found (for each escape and length, so that a clean result means something).
pub fn escaped_leaks(module: &str, calls: &[EscapedCall], out: &Path) -> Option<Vec<String>> {
    let (program, lib) = wipe_program(module, &repo_root().join("harness/kit/wipe/escaped.c"), &[], out)?;
    let run = |c: &EscapedCall, escape: &str, letters: &str, what: &str| -> [i64; 3] {
        let ran = std::process::Command::new(&program)
            .arg(&lib)
            .args([c.symbol, c.shape, c.json, escape, letters, what])
            .output()
            .expect("the check runs");
        assert!(ran.status.success(), "{} {escape}: {:?}", c.symbol, ran.status);
        let line = String::from_utf8(ran.stdout).expect("numbers");
        let n: Vec<i64> = line.split_whitespace().map(|w| w.parse().expect("a number")).collect();
        n.try_into().expect("three numbers")
    };
    let mut left = Vec::new();
    let mut on_stack = 0;
    for escape in ESCAPES {
        for letters in ["16", "60"] {
            let [_, found, _] = run(&calls[0], escape, letters, "control");
            assert!(found >= 1, "{escape}, {letters} letters: a planted copy is not found, so the check proves nothing");
            for c in calls {
                let [result, heap, stack] = run(c, escape, letters, "call");
                assert!(result > 0 || !c.answers && result != 0, "{} {}: {escape}, {letters} letters: result {result}", c.symbol, c.json);
                on_stack += (stack > 0) as usize;
                if heap > 0 {
                    left.push(format!("{}, {escape}, {letters} letters: {heap} places", c.symbol));
                }
            }
        }
    }
    println!(
        "escaped secrets, {module}: {} calls, {} left something off the stack, {on_stack} on it; every planted copy was found",
        calls.len() * ESCAPES.len() * 2,
        left.len()
    );
    Some(left)
}

/// Builds `source`, a library to put under a check with [`preload`], as
/// `out/libwatch-<module>`.
pub fn watch_library(module: &str, source: &Path, out: &Path) -> PathBuf {
    let watch = out.join(format!("libwatch-{module}.{LIB_EXT}"));
    let mut cc = std::process::Command::new("cc");
    cc.args(["-Wall", "-O1"]);
    if cfg!(target_os = "macos") {
        cc.arg("-dynamiclib");
    } else {
        // Its own name in full, so that a program linked with it finds it.
        cc.args(["-shared", "-fPIC", "-D_GNU_SOURCE"]).arg(format!("-Wl,-soname,{}", watch.display()));
    }
    assert!(cc.arg("-o").arg(&watch).arg(source).status().expect("cc runs").success(), "{} does not build", source.display());
    watch
}

/// The variable that puts a library under a program before its own.
pub const PRELOAD: &str = if cfg!(target_os = "macos") { "DYLD_INSERT_LIBRARIES" } else { "LD_PRELOAD" };

/// The process's own memory, for a check written in Rust.
pub mod memory {
    use std::ops::Range;

    #[cfg(target_os = "macos")]
    mod os {
        use std::ffi::{c_int, c_void};
        extern "C" {
            static mach_task_self_: u32;
            fn mach_vm_region(task: u32, at: *mut u64, size: *mut u64, flavor: c_int, info: *mut i32, count: *mut u32, name: *mut u32) -> c_int;
            fn mach_vm_read_overwrite(task: u32, at: u64, size: u64, to: u64, read: *mut u64) -> c_int;
            fn pthread_self() -> *mut c_void;
            fn pthread_get_stackaddr_np(thread: *mut c_void) -> *mut c_void;
            fn pthread_get_stacksize_np(thread: *mut c_void) -> usize;
        }
        pub fn writable() -> Vec<std::ops::Range<u64>> {
            let (mut at, mut all) = (0u64, Vec::new());
            loop {
                let (mut size, mut info, mut count, mut name) = (0u64, [0i32; 9], 9u32, 0u32);
                // VM_REGION_BASIC_INFO_64: the protection first.
                if unsafe { mach_vm_region(mach_task_self_, &mut at, &mut size, 9, info.as_mut_ptr(), &mut count, &mut name) } != 0 {
                    return all;
                }
                if info[0] & 3 == 3 {
                    all.push(at..at + size);
                }
                at += size;
            }
        }
        pub fn read(at: u64, to: &mut [u8]) -> Option<usize> {
            let mut got = 0;
            let r = unsafe { mach_vm_read_overwrite(mach_task_self_, at, to.len() as u64, to.as_mut_ptr() as u64, &mut got) };
            (r == 0).then_some(got as usize)
        }
        pub fn stack() -> std::ops::Range<u64> {
            let (top, size) = unsafe { (pthread_get_stackaddr_np(pthread_self()) as u64, pthread_get_stacksize_np(pthread_self()) as u64) };
            top - size..top
        }
    }

    #[cfg(target_os = "linux")]
    mod os {
        use std::ffi::{c_int, c_void};
        #[repr(C)]
        struct Part {
            at: *mut c_void,
            len: usize,
        }
        #[repr(C, align(8))]
        struct Attr([u8; 64]); // pthread_attr_t: 56 bytes on x86-64, 64 on arm64
        extern "C" {
            fn getpid() -> c_int;
            fn process_vm_readv(pid: c_int, to: *const Part, tos: u64, from: *const Part, froms: u64, flags: u64) -> isize;
            fn pthread_self() -> *mut c_void;
            fn pthread_getattr_np(thread: *mut c_void, a: *mut Attr) -> c_int;
            fn pthread_attr_getstack(a: *const Attr, at: *mut *mut c_void, size: *mut usize) -> c_int;
            fn pthread_attr_destroy(a: *mut Attr) -> c_int;
        }
        pub fn writable() -> Vec<std::ops::Range<u64>> {
            let maps = std::fs::read_to_string("/proc/self/maps").expect("the process's own map");
            maps.lines()
                .filter_map(|l| {
                    let (range, rest) = l.split_once(' ')?;
                    let (from, to) = range.split_once('-')?;
                    let hex = |s| u64::from_str_radix(s, 16).expect("an address");
                    rest.starts_with("rw").then(|| hex(from)..hex(to))
                })
                .collect()
        }
        pub fn read(at: u64, to: &mut [u8]) -> Option<usize> {
            let (mine, its) = (Part { at: to.as_mut_ptr().cast(), len: to.len() }, Part { at: at as *mut c_void, len: to.len() });
            usize::try_from(unsafe { process_vm_readv(getpid(), &mine, 1, &its, 1, 0) }).ok()
        }
        pub fn stack() -> std::ops::Range<u64> {
            let (mut a, mut at, mut size) = (Attr([0; 64]), std::ptr::null_mut(), 0);
            unsafe {
                assert_eq!(pthread_getattr_np(pthread_self(), &mut a), 0);
                assert_eq!(pthread_attr_getstack(&a, &mut at, &mut size), 0);
                pthread_attr_destroy(&mut a);
            }
            at as u64..at as u64 + size as u64
        }
    }

    /// Every range the process can read and write.
    pub fn writable() -> Vec<Range<u64>> {
        os::writable()
    }

    /// What is at `at`, into `to`: how many bytes; `None` where it cannot be
    /// read (a range that went since).
    pub fn read(at: u64, to: &mut [u8]) -> Option<usize> {
        os::read(at, to)
    }

    /// This thread's stack.
    pub fn stack() -> Range<u64> {
        os::stack()
    }

    /// Zeros that the compiler may not leave out.
    pub fn wipe(b: &mut [u8]) {
        for x in b {
            unsafe { std::ptr::write_volatile(x, 0) }
        }
    }
}

// ------------------------------------------------------------ a seam call

/// What a seam call gave.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Out {
    /// The bytes written (at least one).
    Bytes(Vec<u8>),
    /// `VB_NONE`: no result. (Also any other negative result, or a length
    /// past the buffer: both are the callee's bug; debug builds assert.)
    None,
    /// The call returned 0, which the seam rules keep for a trap (a Blood
    /// export returns 0 when it traps), or [`Lib::call`] saw a trap.
    Trapped0,
}

impl Out {
    /// The result's bytes, `None` for no result or a trap.
    pub fn bytes(&self) -> Option<&[u8]> {
        match self {
            Out::Bytes(b) => Some(b),
            _ => None,
        }
    }

    pub fn into_bytes(self) -> Option<Vec<u8>> {
        match self {
            Out::Bytes(b) => Some(b),
            _ => None,
        }
    }

    pub fn is_trap(&self) -> bool {
        matches!(self, Out::Trapped0)
    }
}

/// The output buffer's first size; it doubles on `VB_TOO_SMALL`.
const FIRST_CAP: usize = 64 * 1024;
/// Past this a callee that keeps asking for more is wrong.
const MAX_CAP: usize = 1 << 30;

thread_local! {
    /// Kept between calls at the size it grew to: a result past the first
    /// size costs its retries once, not in every call (a retry runs the
    /// whole operation again, which would spoil the timings).
    static OUT: RefCell<Vec<u8>> = RefCell::new(vec![0u8; FIRST_CAP]);
}

/// Runs one seam call: `f(out, out_cap)` is the call, with this thread's
/// reused output buffer; on `VB_TOO_SMALL` the buffer doubles (to 1 GiB at
/// most) and `f` runs again. Use it for the Rust reference's C exports,
/// and [`Lib::call`] (which adds the trap check) for a Blood library.
///
/// `f` must not itself call `call_out` (one buffer per thread).
pub fn call_out(mut f: impl FnMut(*mut u8, usize) -> i32) -> Out {
    OUT.with(|out| {
        let mut buf = out.borrow_mut();
        loop {
            let cap = buf.len();
            let n = f(buf.as_mut_ptr(), cap);
            if n > 0 {
                if n as usize > cap {
                    debug_assert!(false, "seam wrote {n} bytes into {cap}");
                    return Out::None;
                }
                return Out::Bytes(buf[..n as usize].to_vec());
            }
            if n == 0 {
                return Out::Trapped0;
            }
            if n != VB_TOO_SMALL || cap >= MAX_CAP {
                debug_assert!(n == VB_NONE || n == VB_TOO_SMALL, "seam returned {n}");
                return Out::None;
            }
            buf.resize(cap * 2, 0);
        }
    })
}

/// The Rust reference's end of a seam call: `result` into the caller's
/// buffer. Returns the bytes written, `VB_NONE` for `None`, or
/// `VB_TOO_SMALL` (nothing written). An exact fit succeeds.
///
/// A result is never empty (the seam keeps 0 for a trap): give an output
/// that could be a leading tag byte. Debug builds assert it.
///
/// # Safety
/// `out` must be valid for `cap` bytes of writing, or `cap` must be 0.
pub unsafe fn write_out(result: Option<&[u8]>, out: *mut u8, cap: usize) -> i32 {
    let Some(r) = result else {
        return VB_NONE;
    };
    debug_assert!(!r.is_empty(), "a seam result is never 0 bytes");
    if r.len() > cap || r.len() > i32::MAX as usize || (out.is_null() && !r.is_empty()) {
        return VB_TOO_SMALL;
    }
    std::ptr::copy_nonoverlapping(r.as_ptr(), out, r.len());
    r.len() as i32
}

/// An input slice of a seam call, for the Rust reference's C exports: a
/// null pointer with length 0 is the empty slice; a null pointer with any
/// other length is `None` (the export then returns `VB_NONE`; Blood's
/// entry wrapper traps on it, so callers must not pass it).
///
/// # Safety
/// A non-null `p` must be valid for `len` bytes of reading for `'a`.
pub unsafe fn slice<'a>(p: *const u8, len: usize) -> Option<&'a [u8]> {
    if p.is_null() {
        return (len == 0).then_some(&[]);
    }
    Some(std::slice::from_raw_parts(p, len))
}

// ---------------------------------------------------------------- framing

/// Writes the seam's framing (PORTING.md, "The seam"): integers
/// little-endian fixed width, floats as their bits, a byte string as a
/// `u32` length then the bytes, a list as a `u32` count then the items.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Frame(pub Vec<u8>);

impl Frame {
    pub fn new() -> Frame {
        Frame(Vec::new())
    }

    pub fn u8(&mut self, v: u8) -> &mut Frame {
        self.0.push(v);
        self
    }

    pub fn u32(&mut self, v: u32) -> &mut Frame {
        self.0.extend_from_slice(&v.to_le_bytes());
        self
    }

    pub fn u64(&mut self, v: u64) -> &mut Frame {
        self.0.extend_from_slice(&v.to_le_bytes());
        self
    }

    pub fn f32(&mut self, v: f32) -> &mut Frame {
        self.u32(v.to_bits())
    }

    pub fn f64(&mut self, v: f64) -> &mut Frame {
        self.u64(v.to_bits())
    }

    /// A byte string: `u32` length, then the bytes.
    pub fn bytes(&mut self, v: &[u8]) -> &mut Frame {
        self.u32(u32::try_from(v.len()).expect("a framed byte string is under 4 GiB"));
        self.0.extend_from_slice(v);
        self
    }

    /// Text: its UTF-8 as a byte string.
    pub fn str(&mut self, v: &str) -> &mut Frame {
        self.bytes(v.as_bytes())
    }

    /// A list's count; its items follow.
    pub fn count(&mut self, n: u32) -> &mut Frame {
        self.u32(n)
    }

    /// Bytes as they are, with no length (a fixed-size field).
    pub fn raw(&mut self, v: &[u8]) -> &mut Frame {
        self.0.extend_from_slice(v);
        self
    }

    pub fn as_slice(&self) -> &[u8] {
        &self.0
    }

    pub fn into_vec(self) -> Vec<u8> {
        self.0
    }
}

/// Reads what [`Frame`] wrote. Every read is `None` past the end and then
/// leaves the position where it was.
#[derive(Clone, Copy, Debug)]
pub struct Reader<'a> {
    src: &'a [u8],
    at: usize,
}

impl<'a> Reader<'a> {
    pub fn new(src: &'a [u8]) -> Reader<'a> {
        Reader { src, at: 0 }
    }

    /// The next `n` bytes, as they are.
    pub fn raw(&mut self, n: usize) -> Option<&'a [u8]> {
        let end = self.at.checked_add(n)?;
        let s = self.src.get(self.at..end)?;
        self.at = end;
        Some(s)
    }

    pub fn u8(&mut self) -> Option<u8> {
        Some(self.raw(1)?[0])
    }

    pub fn u32(&mut self) -> Option<u32> {
        Some(u32::from_le_bytes(self.raw(4)?.try_into().ok()?))
    }

    pub fn u64(&mut self) -> Option<u64> {
        Some(u64::from_le_bytes(self.raw(8)?.try_into().ok()?))
    }

    pub fn f32(&mut self) -> Option<f32> {
        self.u32().map(f32::from_bits)
    }

    pub fn f64(&mut self) -> Option<f64> {
        self.u64().map(f64::from_bits)
    }

    /// A byte string: `u32` length, then the bytes.
    pub fn bytes(&mut self) -> Option<&'a [u8]> {
        let save = self.at;
        let n = self.u32()? as usize;
        let r = self.raw(n);
        if r.is_none() {
            self.at = save;
        }
        r
    }

    /// Text; `None` (position unchanged) when it is not UTF-8.
    pub fn str(&mut self) -> Option<&'a str> {
        let save = self.at;
        let r = self.bytes().and_then(|b| std::str::from_utf8(b).ok());
        if r.is_none() {
            self.at = save;
        }
        r
    }

    /// A list's count.
    pub fn count(&mut self) -> Option<u32> {
        self.u32()
    }

    pub fn pos(&self) -> usize {
        self.at
    }

    pub fn remaining(&self) -> usize {
        self.src.len() - self.at
    }

    /// Whether everything was read: trailing bytes are malformed input.
    pub fn finished(&self) -> bool {
        self.at == self.src.len()
    }
}

// -------------------------------------------------------------- generator

/// splitmix64: the same values on every run and every machine, so a
/// vectors file is stable. (The algorithm of `harness/usage/src/gen.rs`.)
#[derive(Clone, Debug)]
pub struct Rng(pub u64);

impl Rng {
    pub fn new(seed: u64) -> Rng {
        Rng(seed)
    }

    pub fn next_u64(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }

    /// 0..n (0 for n = 0).
    pub fn below(&mut self, n: u64) -> u64 {
        if n == 0 {
            0
        } else {
            self.next_u64() % n
        }
    }

    /// lo..hi, `hi` not included (`lo` when the range is empty).
    pub fn range(&mut self, lo: u64, hi: u64) -> u64 {
        lo + self.below(hi.saturating_sub(lo))
    }

    /// True `num` times in `den`.
    pub fn chance(&mut self, num: u64, den: u64) -> bool {
        self.below(den) < num
    }

    /// 0.0 up to, not including, 1.0 (24 random bits).
    pub fn f32_unit(&mut self) -> f32 {
        (self.next_u64() >> 40) as f32 / (1u64 << 24) as f32
    }

    /// `n` random bytes.
    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = Vec::with_capacity(n + 8);
        while v.len() < n {
            v.extend_from_slice(&self.next_u64().to_le_bytes());
        }
        v.truncate(n);
        v
    }

    /// One of `items` (which must not be empty).
    pub fn pick<'a, T>(&mut self, items: &'a [T]) -> &'a T {
        &items[self.below(items.len() as u64) as usize]
    }

    /// `len` characters of printable ASCII.
    pub fn ascii(&mut self, len: usize) -> String {
        (0..len)
            .map(|_| (0x20 + self.below(0x5F) as u8) as char)
            .collect()
    }

    /// `len` characters of mixed text: ASCII mostly, with two-, three- and
    /// four-byte characters, a combining mark and the odd control
    /// character among them.
    pub fn text(&mut self, len: usize) -> String {
        const WIDE: [char; 16] = [
            'é', 'ß', 'Ж', 'ø', '\u{0301}', '中', '日', '€', '\u{200D}', 'あ', '한', '\u{FEFF}',
            '😀', '🔑', '𝄞', '\u{10FFFF}',
        ];
        const CONTROL: [char; 6] = ['\n', '\t', '\r', '\0', '\u{1F}', '\u{7F}'];
        (0..len)
            .map(|_| match self.below(16) {
                0..=10 => (0x20 + self.below(0x5F) as u8) as char,
                11 => *self.pick(&CONTROL),
                _ => *self.pick(&WIDE),
            })
            .collect()
    }

    /// Damages `v` once: flips a bit, drops a byte, inserts a byte,
    /// truncates, or (on an empty input) adds a byte.
    pub fn damage(&mut self, v: &mut Vec<u8>) {
        if v.is_empty() {
            v.push(self.next_u64() as u8);
            return;
        }
        let at = self.below(v.len() as u64) as usize;
        match self.below(4) {
            0 => v[at] ^= 1 << self.below(8),
            1 => {
                v.remove(at);
            }
            2 => v.insert(at, self.next_u64() as u8),
            _ => v.truncate(at),
        }
    }
}

// ------------------------------------------------------------------ tally

/// What a comparison of an implementation with the reference found: the
/// counts per operation and the first three mismatches of each. Results can
/// hold secrets: a mismatch is told by lengths, hashes and the first byte
/// that differs, and by the bytes themselves only with `VB_SHOW_BYTES=1`.
#[derive(Default)]
pub struct Tally {
    /// op -> (cases, mismatches, of which traps).
    pub ops: BTreeMap<String, (usize, usize, usize)>,
    /// op -> its first three mismatches, as text.
    pub first: BTreeMap<String, Vec<String>>,
}

/// The first byte at which two results differ (a result against none
/// differs at 0).
fn differs_at(want: Option<&[u8]>, got: Option<&[u8]>) -> usize {
    match (want, got) {
        (Some(a), Some(b)) => a
            .iter()
            .zip(b)
            .position(|(x, y)| x != y)
            .unwrap_or(a.len().min(b.len())),
        _ => 0,
    }
}

/// Whether `VB_SHOW_BYTES=1` asks for the bytes of a mismatch.
fn show_bytes() -> bool {
    std::env::var("VB_SHOW_BYTES").as_deref() == Ok("1")
}

/// FNV-1a, 64 bits: enough to say whether two results are the same ones.
fn fnv1a(b: &[u8]) -> u64 {
    b.iter().fold(0xCBF2_9CE4_8422_2325, |h, &x| (h ^ u64::from(x)).wrapping_mul(0x100_0000_01B3))
}

/// One side of a mismatch. A result can hold a secret, so by default only
/// its length and a hash; with `show`, 80 bytes of it from `at` as well:
/// as text when they are UTF-8, else hex.
fn side(s: Option<&[u8]>, at: usize, show: bool) -> String {
    let Some(b) = s else {
        return "<no result>".into();
    };
    let brief = format!("{} bytes in all, hash {:016x}", b.len(), fnv1a(b));
    if !show {
        return brief;
    }
    let from = at.min(b.len());
    let to = (from + 80).min(b.len());
    let w = &b[from..to];
    let shown = match std::str::from_utf8(w) {
        Ok(t) if !t.chars().any(|c| c.is_control() && c != '\n' && c != '\t') => format!("{t:?}"),
        _ => w.iter().map(|x| format!("{x:02x}")).collect::<String>(),
    };
    format!("{shown} ({brief})")
}

impl Tally {
    pub fn new() -> Tally {
        Tally::default()
    }

    /// One case of operation `op`: the reference's result, the other
    /// implementation's, and the trap if the call trapped. A trap is a
    /// mismatch whatever the bytes say.
    pub fn case(
        &mut self,
        op: &str,
        case_no: usize,
        want: Option<&[u8]>,
        got: Option<&[u8]>,
        trap: Option<&Trap>,
    ) {
        let e = self.ops.entry(op.to_string()).or_default();
        e.0 += 1;
        if want == got && trap.is_none() {
            return;
        }
        e.1 += 1;
        e.2 += trap.is_some() as usize;
        let first = self.first.entry(op.to_string()).or_default();
        if first.len() < 3 {
            let at = differs_at(want, got);
            let what = match trap {
                Some(t) => format!("trapped: {t}"),
                None => format!("differs at byte {at}"),
            };
            let show = show_bytes();
            first.push(format!(
                "case {case_no} ({op}): {what}\n    reference: {}\n    got:       {}",
                side(want, at, show),
                side(got, at, show)
            ));
        }
    }

    pub fn mismatches(&self) -> usize {
        self.ops.values().map(|e| e.1).sum()
    }

    pub fn cases(&self) -> usize {
        self.ops.values().map(|e| e.0).sum()
    }

    /// The counts per operation, then the first mismatches.
    pub fn report(&self) -> String {
        let mut s = String::new();
        for (op, (n, bad, traps)) in &self.ops {
            s.push_str(&format!("  {op}: {n} cases, {bad} mismatches"));
            if *traps > 0 {
                s.push_str(&format!(" ({traps} of them traps)"));
            }
            s.push('\n');
        }
        for d in self.first.values().flatten() {
            s.push_str("  ");
            s.push_str(d);
            s.push('\n');
        }
        s
    }

    /// Panics with the report when anything mismatched.
    pub fn assert_clean(&self) {
        assert!(
            self.mismatches() == 0,
            "{} of {} cases differ:\n{}",
            self.mismatches(),
            self.cases(),
            self.report()
        );
    }
}

// ----------------------------------------------------------------- timing

/// The median and the fastest of some runs, in nanoseconds.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Timing {
    pub median_ns: u64,
    pub fastest_ns: u64,
}

/// Runs `f` `warmup` times unmeasured, then `runs` times (at least one)
/// measured.
pub fn time(warmup: usize, runs: usize, mut f: impl FnMut()) -> Timing {
    for _ in 0..warmup {
        f();
    }
    let mut ns: Vec<u64> = (0..runs.max(1))
        .map(|_| {
            let t = Instant::now();
            f();
            t.elapsed().as_nanos() as u64
        })
        .collect();
    ns.sort_unstable();
    Timing {
        median_ns: ns[ns.len() / 2],
        fastest_ns: ns[0],
    }
}

/// Nanoseconds as milliseconds, three decimals: `2.154 ms`.
pub fn fmt_ms(ns: u64) -> String {
    format!("{:.3} ms", ns as f64 / 1e6)
}

/// Whether this is a debug build of the caller's binary's dependencies
/// (timings from one mean nothing: a `baseline` warns).
pub fn debug_build() -> bool {
    cfg!(debug_assertions)
}

// ----------------------------------------------------------------- floats

/// How far two float results are apart.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FloatDiff {
    /// Values whose bits differ (values one side lacks count too).
    pub differing: usize,
    /// The largest difference in units in the last place; `u32::MAX` when
    /// a NaN stands against a number, or the lengths differ.
    pub max_ulp: u32,
    /// The largest absolute difference (infinite for a NaN against a
    /// number).
    pub max_abs: f32,
    /// The first index that differs.
    pub first_index: Option<usize>,
}

impl FloatDiff {
    /// Bit for bit the same.
    pub fn same(&self) -> bool {
        self.differing == 0
    }
}

/// A float's place on the number line as an integer: neighbouring floats
/// are 1 apart, and -0.0 and +0.0 are the same place.
fn ordinal(x: f32) -> i64 {
    let b = x.to_bits();
    let mag = (b & 0x7FFF_FFFF) as i64;
    if b >> 31 == 1 {
        -mag
    } else {
        mag
    }
}

/// Compares two float results bit for bit and measures what differs.
/// -0.0 against +0.0 counts as differing, 0 units apart.
pub fn float_diff(a: &[f32], b: &[f32]) -> FloatDiff {
    let mut d = FloatDiff {
        differing: 0,
        max_ulp: 0,
        max_abs: 0.0,
        first_index: None,
    };
    for (i, (x, y)) in a.iter().zip(b).enumerate() {
        if x.to_bits() == y.to_bits() {
            continue;
        }
        d.differing += 1;
        d.first_index.get_or_insert(i);
        if x.is_nan() || y.is_nan() {
            if x.is_nan() != y.is_nan() {
                d.max_ulp = u32::MAX;
                d.max_abs = f32::INFINITY;
            }
            continue;
        }
        let ulp = (ordinal(*x) - ordinal(*y)).unsigned_abs().min(u32::MAX as u64) as u32;
        d.max_ulp = d.max_ulp.max(ulp);
        let abs = (x - y).abs();
        if abs > d.max_abs {
            d.max_abs = abs;
        }
    }
    if a.len() != b.len() {
        let short = a.len().min(b.len());
        d.differing += a.len().max(b.len()) - short;
        d.first_index.get_or_insert(short);
        d.max_ulp = u32::MAX;
    }
    d
}

/// A seam result of framed `f32`s (their bits, little-endian) as floats;
/// `None` when the length is not a multiple of four.
pub fn f32s_of(bytes: &[u8]) -> Option<Vec<f32>> {
    if bytes.len() % 4 != 0 {
        return None;
    }
    Some(
        bytes
            .chunks_exact(4)
            .map(|c| f32::from_bits(u32::from_le_bytes([c[0], c[1], c[2], c[3]])))
            .collect(),
    )
}

/// On x86-64, `got` with the NaNs of `want` where both hold a NaN in the same
/// `f32` and its bits differ, and how many those were; elsewhere `got` as it
/// is and 0, so the Mac's comparison stays one of every bit. Rust promises
/// neither the sign nor the payload of a NaN that arithmetic makes, and on
/// x86-64 they differ between two builds of one expression: the machine's own
/// NaN is negative there (a constant's is not), and of two NaNs the first
/// operand's is kept, whichever the compiler put first. Any other difference
/// stays in the bytes for the caller to find.
pub fn with_nans_of(want: Option<&[u8]>, got: Option<&[u8]>) -> (Option<Vec<u8>>, usize) {
    let mut out = got.map(<[u8]>::to_vec);
    let mut n = 0;
    if let (true, Some(want), Some(out)) = (cfg!(target_arch = "x86_64"), want, &mut out) {
        if want.len() == out.len() && want.len() % 4 == 0 {
            for (w, o) in want.chunks_exact(4).zip(out.chunks_exact_mut(4)) {
                let nan = |b: &[u8]| f32::from_le_bytes([b[0], b[1], b[2], b[3]]).is_nan();
                if w != &*o && nan(w) && nan(o) {
                    o.copy_from_slice(w);
                    n += 1;
                }
            }
        }
    }
    (out, n)
}

/// Bytes that are no UTF-8, or look it, into one JSON text of `doc`: that of
/// a new member no reader knows (three times in four), as its value or a name
/// inside it, or any text there is. serde_json reads the first kind from bytes
/// (`from_slice`: a text it passes over is not looked at) and neither from a
/// `&str`.
pub fn ill_formed(r: &mut Rng, doc: &mut Vec<u8>) {
    const BAD: [&[u8]; 14] = [
        b"\xff", b"\x80", b"\xc0\x80", b"\xe2\x82", b"\xed\xa0\x80", b"\xf4\x90\x80\x80", b"\xf0\x9f\x98", b"\xef\xe4\xb8\xad",
        // With escapes about it, a half of a pair among them.
        b"\\n\xff\\u0041", b"\\ud800\xfe", b"\xc3\\\"",
        // No text at all, for any reader.
        b"\xff\\x", b"\xff\n", b"\xff\\u12",
    ];
    let bad = BAD[if r.chance(1, 8) { 11 + r.below(3) } else { r.below(11) } as usize];
    let opens = |at: &usize| doc[*at] == b'{' && doc.get(at + 1) == Some(&b'"');
    let at: Vec<usize> = (0..doc.len()).filter(opens).collect();
    if !at.is_empty() && r.chance(3, 4) {
        let (head, tail): (&[u8], &[u8]) = match r.below(4) {
            0 => (b"\"zz\":[1,{\"", b"\":null}],"),
            1 => (b"\"zz\":{\"a\":[\"", b"\"]},"),
            _ => (b"\"zz\":\"", b"\","),
        };
        let i = at[r.below(at.len() as u64) as usize] + 1;
        doc.splice(i..i, [head, bad, tail].concat());
        return;
    }
    let quotes: Vec<usize> = (0..doc.len()).filter(|i| doc[*i] == b'"').collect();
    if !quotes.is_empty() {
        let i = quotes[r.below(quotes.len() as u64) as usize] + 1;
        doc.splice(i..i, bad.iter().copied());
    }
}
