//! The Blood library behind the seam: [`BloodSeam`] loads it at run time
//! and calls the header's symbols (seam/usage.h) in it.
//!
//! It is loaded with `dlopen`, not linked: this crate exports the same
//! `vb_usage_*` symbols itself (the Rust reference, `seam_c`), and a
//! linked library's would collide with them. `RTLD_LOCAL` keeps the
//! library's symbols out of the process's namespace, and each one is
//! looked up in the library's own handle.
//!
//! Traps. A Blood export that traps (an overflow, an index out of range)
//! returns zero, which for this seam is a valid empty result. So after
//! every call the library's `blood_last_trap_code()` is read on the same
//! thread, and a call that trapped gives no result and is recorded
//! ([`BloodSeam::take_trap`]): the tests count it as a mismatch whatever
//! the bytes say.
//!
//! The runtime's own entries, as the Blood 0.0.22 compiler emits them
//! (their LLVM signatures, read from the compiler):
//! `i32 blood_thread_enter()`, `void blood_thread_leave()`,
//! `i32 blood_last_trap_code()`, `ptr blood_last_trap_msg()`. All four are
//! optional here: a library without them is called without them.

use crate::seam_c::{VB_NONE, VB_TOO_SMALL};
use crate::usage::Usage;
use std::cell::{Cell, RefCell};
use std::ffi::{c_char, c_int, c_void, CStr, CString};
use std::path::{Path, PathBuf};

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
const LIB_NAME: &str = "libvb_usage.dylib";
#[cfg(not(target_os = "macos"))]
const LIB_NAME: &str = "libvb_usage.so";

type AddFn = unsafe extern "C" fn(*const u8, usize, *const u8, usize, u64, *mut u8, usize) -> i32;
type EntryFn = AddFn;
type SummaryFn = unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32;
type CodeFn = unsafe extern "C" fn() -> i32;
type MsgFn = unsafe extern "C" fn() -> *const c_char;
type LeaveFn = unsafe extern "C" fn();

/// A call that trapped inside the Blood library.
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

/// The seam in a loaded Blood library.
pub struct BloodSeam {
    path: PathBuf,
    add: AddFn,
    entry: EntryFn,
    summary: SummaryFn,
    trap_code: Option<CodeFn>,
    trap_msg: Option<MsgFn>,
    thread_enter: Option<CodeFn>,
    thread_leave: Option<LeaveFn>,
    /// The trap of the last call that had one, until taken.
    trap: RefCell<Option<Trap>>,
    traps: Cell<u64>,
}

/// The output buffer's first size; it doubles on `VB_TOO_SMALL`.
const FIRST_CAP: usize = 64 * 1024;
/// Past this a library that keeps asking for more is wrong.
const MAX_CAP: usize = 1 << 30;

/// Leaves the Blood runtime when the thread that entered it ends.
struct Entered(LeaveFn);

impl Drop for Entered {
    fn drop(&mut self) {
        // The library is never unloaded (see `load_from`), so the pointer
        // is still good here.
        unsafe { (self.0)() }
    }
}

thread_local! {
    /// As `seam_c`'s: kept between calls at the size it grew to, so a
    /// large result costs its retries once and not in every timing.
    static OUT: RefCell<Vec<u8>> = RefCell::new(vec![0u8; FIRST_CAP]);
    /// Set once this thread has entered the Blood runtime.
    static ENTERED: RefCell<Option<Entered>> = const { RefCell::new(None) };
}

fn last_dl_error() -> String {
    let e = unsafe { dlerror() };
    if e.is_null() {
        "no error text".into()
    } else {
        unsafe { CStr::from_ptr(e) }.to_string_lossy().into_owned()
    }
}

unsafe fn sym(handle: *mut c_void, name: &str) -> Option<*mut c_void> {
    let c = CString::new(name).ok()?;
    let p = dlsym(handle, c.as_ptr());
    (!p.is_null()).then_some(p)
}

impl BloodSeam {
    /// Where the library is looked for: `VB_BLOOD_LIB`, else
    /// `target/blood/libvb_usage.dylib` at the repo root.
    pub fn path() -> PathBuf {
        match std::env::var_os("VB_BLOOD_LIB") {
            Some(p) if !p.is_empty() => PathBuf::from(p),
            _ => Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("../target/blood")
                .join(LIB_NAME),
        }
    }

    /// Whether the library file is there at all (built or not).
    pub fn built() -> bool {
        Self::path().is_file()
    }

    pub fn load() -> Result<BloodSeam, String> {
        Self::load_from(&Self::path())
    }

    pub fn load_from(path: &Path) -> Result<BloodSeam, String> {
        if !path.is_file() {
            return Err(format!("{}: no such file", path.display()));
        }
        let c = CString::new(path.to_string_lossy().as_bytes())
            .map_err(|_| format!("{}: a NUL in the path", path.display()))?;
        // Never closed: threads that entered the runtime leave it when
        // they end, which can be after this value is dropped.
        let handle = unsafe { dlopen(c.as_ptr(), RTLD_NOW | RTLD_LOCAL) };
        if handle.is_null() {
            return Err(format!("{}: {}", path.display(), last_dl_error()));
        }
        let need = |name: &str| unsafe {
            sym(handle, name).ok_or_else(|| format!("{}: no symbol {name}", path.display()))
        };
        let (add, entry, summary) = (
            need("vb_usage_add")?,
            need("vb_usage_entry")?,
            need("vb_usage_summary")?,
        );
        // The library's own, not this crate's export under the same name.
        if add == crate::seam_c::vb_usage_add as *mut c_void {
            return Err(format!(
                "{}: vb_usage_add resolved to the Rust reference, not the library",
                path.display()
            ));
        }
        unsafe {
            Ok(BloodSeam {
                path: path.to_path_buf(),
                add: std::mem::transmute::<*mut c_void, AddFn>(add),
                entry: std::mem::transmute::<*mut c_void, EntryFn>(entry),
                summary: std::mem::transmute::<*mut c_void, SummaryFn>(summary),
                trap_code: sym(handle, "blood_last_trap_code")
                    .map(|p| std::mem::transmute::<*mut c_void, CodeFn>(p)),
                trap_msg: sym(handle, "blood_last_trap_msg")
                    .map(|p| std::mem::transmute::<*mut c_void, MsgFn>(p)),
                thread_enter: sym(handle, "blood_thread_enter")
                    .map(|p| std::mem::transmute::<*mut c_void, CodeFn>(p)),
                thread_leave: sym(handle, "blood_thread_leave")
                    .map(|p| std::mem::transmute::<*mut c_void, LeaveFn>(p)),
                trap: RefCell::new(None),
                traps: Cell::new(0),
            })
        }
    }

    /// The library, or `None` when it is not built: then this prints
    /// "Blood library not built: skipped", or panics when
    /// `VB_REQUIRE_BLOOD=1`. A library that is there and does not load is
    /// always a panic.
    pub fn load_or_skip() -> Option<BloodSeam> {
        let path = Self::path();
        if !path.is_file() {
            if std::env::var("VB_REQUIRE_BLOOD").as_deref() == Ok("1") {
                panic!(
                    "Blood library not built ({}), and VB_REQUIRE_BLOOD=1",
                    path.display()
                );
            }
            println!("Blood library not built: skipped ({})", path.display());
            return None;
        }
        Some(Self::load_from(&path).unwrap_or_else(|e| panic!("Blood library: {e}")))
    }

    pub fn lib_path(&self) -> &Path {
        &self.path
    }

    /// Whether the library says when a call trapped. Without it a trap
    /// cannot be told from an empty result.
    pub fn reports_traps(&self) -> bool {
        self.trap_code.is_some()
    }

    /// The trap of the last call that had one, once.
    pub fn take_trap(&self) -> Option<Trap> {
        self.trap.borrow_mut().take()
    }

    /// Calls that trapped since the library was loaded.
    pub fn traps(&self) -> u64 {
        self.traps.get()
    }

    /// Enters the Blood runtime on this thread, once; it is left when the
    /// thread ends. A library with no `blood_thread_enter` needs nothing.
    fn enter(&self) {
        let Some(enter) = self.thread_enter else {
            return;
        };
        ENTERED.with(|e| {
            let mut e = e.borrow_mut();
            if e.is_some() {
                return;
            }
            let r = unsafe { enter() };
            assert!(r == 0, "blood_thread_enter() returned {r}");
            // Without a leave there is nothing to undo; the mark alone
            // stops a second enter.
            extern "C" fn nothing() {}
            *e = Some(Entered(self.thread_leave.unwrap_or(nothing)));
        });
    }

    /// The trap of the call just made on this thread, if it trapped.
    fn trapped(&self) -> Option<Trap> {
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

    fn call(&self, f: impl Fn(*mut u8, usize) -> i32) -> Option<Vec<u8>> {
        self.enter();
        OUT.with(|out| {
            let mut buf = out.borrow_mut();
            loop {
                let cap = buf.len();
                let n = f(buf.as_mut_ptr(), cap);
                if let Some(t) = self.trapped() {
                    self.traps.set(self.traps.get() + 1);
                    *self.trap.borrow_mut() = Some(t);
                    return None;
                }
                if n >= 0 {
                    // A length past the buffer is the library's bug; do
                    // not read what it did not write.
                    let n = (n as usize).min(cap);
                    return Some(buf[..n].to_vec());
                }
                if n != VB_TOO_SMALL || cap >= MAX_CAP {
                    debug_assert!(n == VB_NONE || n == VB_TOO_SMALL, "seam returned {n}");
                    return None;
                }
                buf.resize(cap * 2, 0);
            }
        })
    }
}

impl Usage for BloodSeam {
    fn add(&self, prev: &[u8], own: &[u8], now: u64) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.add)(prev.as_ptr(), prev.len(), own.as_ptr(), own.len(), now, out, cap)
        })
    }

    fn entry(&self, records: &[u8], id: &[u8], now: u64) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.entry)(records.as_ptr(), records.len(), id.as_ptr(), id.len(), now, out, cap)
        })
    }

    fn summary(&self, records: &[u8], now: u64) -> Option<Vec<u8>> {
        self.call(|out, cap| unsafe {
            (self.summary)(records.as_ptr(), records.len(), now, out, cap)
        })
    }
}

/// What a comparison of the Blood library with the reference found: the
/// mismatches per operation and the first few of them in full.
#[derive(Default)]
pub struct Tally {
    /// op -> (cases, mismatches, of which traps).
    pub ops: std::collections::BTreeMap<String, (usize, usize, usize)>,
    /// The first three mismatches, as text.
    pub first: Vec<String>,
}

/// The first byte at which two results differ (`None` against text
/// differs at 0).
fn differs_at(want: &Option<Vec<u8>>, got: &Option<Vec<u8>>) -> usize {
    match (want, got) {
        (Some(a), Some(b)) => a
            .iter()
            .zip(b.iter())
            .position(|(x, y)| x != y)
            .unwrap_or(a.len().min(b.len())),
        _ => 0,
    }
}

/// 80 bytes of a result from `at`, or what stands for no result.
fn window(s: &Option<Vec<u8>>, at: usize) -> String {
    match s {
        None => "<no result>".into(),
        Some(s) => {
            let b = &s[..];
            let from = at.min(b.len());
            let to = (from + 80).min(b.len());
            // Text where it is text (notes), hex where it is a frame.
            let part = &b[from..to];
            let shown = match std::str::from_utf8(part) {
                Ok(t) if !t.chars().any(|c| c.is_control()) => format!("{t:?}"),
                _ => part.iter().map(|x| format!("{x:02x}")).collect::<String>(),
            };
            format!("{shown} ({} bytes in all)", b.len())
        }
    }
}

impl Tally {
    /// One case: the reference's result, the library's, and the library's
    /// trap if the call trapped. A trap is a mismatch whatever the bytes.
    pub fn case(
        &mut self,
        label: &str,
        op: &str,
        want: &Option<Vec<u8>>,
        got: &Option<Vec<u8>>,
        trap: Option<Trap>,
    ) {
        let e = self.ops.entry(op.to_string()).or_default();
        e.0 += 1;
        if want == got && trap.is_none() {
            return;
        }
        e.1 += 1;
        e.2 += trap.is_some() as usize;
        if self.first.len() < 3 {
            let at = differs_at(want, got);
            let what = match &trap {
                Some(t) => format!("the library trapped: {t}"),
                None => format!("differs at byte {at}"),
            };
            self.first.push(format!(
                "{label} ({op}): {what}\n    reference: {}\n    Blood:     {}",
                window(want, at),
                window(got, at)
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
        for d in &self.first {
            s.push_str("  ");
            s.push_str(d);
            s.push('\n');
        }
        s
    }
}
